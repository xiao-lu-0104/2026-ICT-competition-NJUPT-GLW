`timescale 1ns/1ps
//External-clock I2S interface for PCM1808 + PCM5102A.
//48 kHz stereo, 32 BCLKs/slot, 24 valid ADC bits. Process the left channel
//as signed Q15 and duplicate each output sample to both DAC channels.
module i2s_audio_io #(
  parameter integer P_FIFO_ABITS = 4
)(
  input wire reset_n,
  input wire data_clk,
  input wire audio_bclk,
  input wire audio_lrck,
  input wire adc_din,
  output reg dac_dout,
  output wire [15:0] rx_data,
  output wire rx_valid,
  input wire rx_ready,
  input wire [15:0] tx_data,
  input wire tx_valid,
  output wire tx_ready,
  //Counters belong to audio_bclk. Freeze/handshake before a host reads them.
  output reg [31:0] audio_rx_overruns,
  output reg [31:0] audio_tx_underruns
);
  (* ASYNC_REG = "TRUE" *) reg data_reset_s1, data_reset_s2;
  (* ASYNC_REG = "TRUE" *) reg audio_reset_s1, audio_reset_s2;
  (* ASYNC_REG = "TRUE" *) reg audio_ready_s1, audio_ready_s2;
  (* ASYNC_REG = "TRUE" *) reg data_ready_s1, data_ready_s2;
  always @(posedge data_clk or negedge reset_n) begin
    if (!reset_n) begin
      data_reset_s1 <= 0; data_reset_s2 <= 0;
      audio_ready_s1 <= 0; audio_ready_s2 <= 0;
    end else begin
      data_reset_s1 <= 1; data_reset_s2 <= data_reset_s1;
      audio_ready_s1 <= audio_reset_s2; audio_ready_s2 <= audio_ready_s1;
    end
  end
  always @(posedge audio_bclk or negedge reset_n) begin
    if (!reset_n) begin
      audio_reset_s1 <= 0; audio_reset_s2 <= 0;
      data_ready_s1 <= 0; data_ready_s2 <= 0;
    end else begin
      audio_reset_s1 <= 1; audio_reset_s2 <= audio_reset_s1;
      data_ready_s1 <= data_reset_s2; data_ready_s2 <= data_ready_s1;
    end
  end
  wire data_enabled = data_reset_s2 && audio_ready_s2;
  wire audio_enabled = audio_reset_s2 && data_ready_s2;

  reg clock_seen, word_active, previous_lrck;
  reg [5:0] bit_index;
  reg [23:0] input_shift;
  reg [15:0] output_sample;
  wire channel_change = clock_seen && (audio_lrck != previous_lrck);
  wire left_start = audio_enabled && channel_change && !audio_lrck;
  wire adc_complete = audio_enabled && word_active && !channel_change &&
                      !audio_lrck && (bit_index == 23);
  wire [23:0] adc_word = {input_shift[22:0], adc_din};
  wire rx_full, rx_empty, tx_full, tx_empty;
  wire [15:0] playback_sample;

  async_fifo #(.P_WIDTH(16), .P_ABITS(P_FIFO_ABITS)) capture_fifo (
    .w_clk(audio_bclk), .w_rst_n(audio_reset_s2),
    .w_push(adc_complete), .w_full(rx_full), .w_data(adc_word[23:8]),
    .r_clk(data_clk), .r_rst_n(data_reset_s2),
    .r_pop(rx_valid && rx_ready), .r_empty(rx_empty), .r_data(rx_data)
  );
  async_fifo #(.P_WIDTH(16), .P_ABITS(P_FIFO_ABITS)) playback_fifo (
    .w_clk(data_clk), .w_rst_n(data_reset_s2),
    .w_push(tx_valid && tx_ready), .w_full(tx_full), .w_data(tx_data),
    .r_clk(audio_bclk), .r_rst_n(audio_reset_s2),
    .r_pop(left_start && !tx_empty), .r_empty(tx_empty), .r_data(playback_sample)
  );
  assign rx_valid = data_enabled && !rx_empty;
  assign tx_ready = data_enabled && !tx_full;

  always @(posedge audio_bclk or negedge reset_n) begin
    if (!reset_n) begin
      clock_seen <= 0;
      word_active <= 0;
      previous_lrck <= 1;
      bit_index <= 0;
      input_shift <= 0;
      output_sample <= 0;
      audio_rx_overruns <= 0;
      audio_tx_underruns <= 0;
    end else if (!audio_enabled) begin
      clock_seen <= 0;
      word_active <= 0;
      output_sample <= 0;
    end else begin
      clock_seen <= 1;
      previous_lrck <= audio_lrck;
      if (channel_change) begin
        word_active <= 1;
        bit_index <= 0;
        input_shift <= 0;
      end else if (word_active) begin
        if (bit_index != 63) bit_index <= bit_index + 1;
        if (bit_index < 24) input_shift <= adc_word;
      end
      if (adc_complete && rx_full) audio_rx_overruns <= audio_rx_overruns + 1;
      if (left_start) begin
        output_sample <= tx_empty ? 16'd0 : playback_sample;
        if (tx_empty) audio_tx_underruns <= audio_tx_underruns + 1;
      end
    end
  end

  //LRCK changes one bit before the MSB. Track it on rising BCLK and present
  //the MSB on the following falling edge. A Q15 sample fills the upper 16
  //bits of each 32-bit DAC slot, followed by zero padding.
  always @(negedge audio_bclk or negedge reset_n) begin
    if (!reset_n) dac_dout <= 0;
    else if (!audio_enabled || !word_active || bit_index >= 16) dac_dout <= 0;
    else dac_dout <= output_sample[15-bit_index];
  end
endmodule
