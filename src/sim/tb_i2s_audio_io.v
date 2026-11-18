`timescale 1ns/1ps
module tb_i2s_audio_io;
  reg clk = 0, bclk = 0, reset_n = 1;
  always #3.846 clk = ~clk;
  always #(1000000000.0 / (48000.0 * 64.0 * 2.0)) bclk = ~bclk;
  reg lrck = 1, adc_din = 0;
  wire dac_dout;
  wire [15:0] rx_data;
  wire rx_valid, tx_ready;
  reg rx_ready = 1, tx_valid = 0;
  reg [15:0] tx_data = 0;
  wire [31:0] overruns, underruns;
  integer received = 0;
  integer expected_frame = 0;
  reg held = 0;
  reg [15:0] held_data;
  i2s_audio_io #(.P_FIFO_ABITS(2)) dut (
    .reset_n(reset_n), .data_clk(clk), .audio_bclk(bclk), .audio_lrck(lrck),
    .adc_din(adc_din), .dac_dout(dac_dout),
    .rx_data(rx_data), .rx_valid(rx_valid), .rx_ready(rx_ready),
    .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready),
    .audio_rx_overruns(overruns), .audio_tx_underruns(underruns)
  );
  function [15:0] input_sample;
    input integer frame;
    begin input_sample = 16'h8000 + frame * 16'h1234; end
  endfunction
  function [15:0] output_sample;
    input integer frame;
    begin
      case (frame)
        0: output_sample = 16'h8000;
        1: output_sample = 16'h7fff;
        2: output_sample = 16'h1234;
        3: output_sample = 16'hfedc;
        default: output_sample = 0;
      endcase
    end
  endfunction

  always @(posedge clk) begin
    if (reset_n) begin
      if (held && (!rx_valid || rx_data !== held_data))
        $fatal(1, "Capture data changed under backpressure");
      held <= rx_valid && !rx_ready;
      held_data <= rx_data;
      if (rx_valid && rx_ready) begin
        if (rx_data !== input_sample(expected_frame))
          $fatal(1, "ADC frame %0d got=%h expected=%h", expected_frame, rx_data, input_sample(expected_frame));
        received <= received + 1;
        expected_frame <= expected_frame + 1;
      end
    end else held <= 0;
  end

  task send_frame;
    input integer frame;
    integer bit_no, slot_bit;
    reg [23:0] left_word, right_word;
    reg [15:0] expected;
    reg expected_bit;
    begin
      left_word = {input_sample(frame), 8'h5a};
      right_word = 24'h654321;
      expected = output_sample(frame);
      for (bit_no = 0; bit_no < 64; bit_no = bit_no + 1) begin
        @(negedge bclk);
        lrck <= (bit_no >= 32);
        slot_bit = bit_no % 32;
        if (slot_bit >= 1 && slot_bit <= 24)
          adc_din <= (bit_no < 32) ? left_word[24-slot_bit] : right_word[24-slot_bit];
        else adc_din <= 0;
        @(posedge bclk);
        #1;
        if (slot_bit >= 1) begin
          expected_bit = (slot_bit <= 16) ? expected[16-slot_bit] : 0;
          if (dac_dout !== expected_bit)
            $fatal(1, "DAC frame=%0d slot=%0d bit=%0d got=%b expected=%b",
                   frame, bit_no/32, slot_bit, dac_dout, expected_bit);
        end
      end
    end
  endtask
  integer n;
  initial begin
    #1; reset_n = 0;
    #100; reset_n = 1;
    repeat (8) @(negedge bclk);
    for (n = 0; n < 4; n = n + 1) begin
      @(negedge clk); tx_valid = 1; tx_data = output_sample(n);
      @(posedge clk);
      while (!tx_ready) @(posedge clk);
      @(negedge clk); tx_valid = 0;
    end
    repeat (5) @(negedge bclk);
    for (n = 0; n < 5; n = n + 1) send_frame(n);
    repeat (10) @(negedge clk);
    if (received != 5 || overruns != 0 || underruns != 1)
      $fatal(1, "Normal frame counters rx=%0d over=%0d under=%0d", received, overruns, underruns);

    @(negedge clk); rx_ready = 0;
    for (n = 5; n < 11; n = n + 1) send_frame(n);
    repeat (10) @(negedge clk);
    @(negedge clk); rx_ready = 1;
    repeat (100) @(negedge clk);
    if (received != 9 || overruns != 2 || underruns != 7)
      $fatal(1, "Overflow counters rx=%0d over=%0d under=%0d", received, overruns, underruns);
    //Reset during the next ADC word. Its partial sample must be discarded.
    fork
      send_frame(11);
      begin
        repeat (12) @(negedge bclk);
        #7; reset_n = 0;
        received = 0;
        expected_frame = 12;
        #173; reset_n = 1;
      end
    join
    send_frame(12);
    repeat (100) @(negedge clk);
    if (received != 1 || overruns != 0 || underruns != 1)
      $fatal(1, "Midword reset recovery rx=%0d over=%0d under=%0d", received, overruns, underruns);
    $display("I2S AUDIO ALL PASS: signed ADC, stereo DAC, FIFO stalls/errors, midword reset");
    $finish;
  end
  initial begin #1000000; $fatal(1, "I2S watchdog"); end
endmodule
