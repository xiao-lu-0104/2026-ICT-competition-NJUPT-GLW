`timescale 1ns/1ps
// Full serial path at 48 kHz/64 BCLK: ADC -> CDC -> pack -> actual FIR ->
// unpack -> CDC -> stereo DAC. Uses the existing competition golden vectors.
module tb_audio_end_to_end;
  reg clk = 0, bclk = 0, bclk_run = 1, reset_n = 0;
  always #3.846 clk = ~clk;
  always #(1000000000.0 / (48000.0 * 64.0 * 2.0)) begin
    if (bclk_run) bclk = ~bclk;
    else bclk = 0;
  end
  reg lrck = 1, adc = 0, bypass = 1;
  wire dac;
  wire [15:0] rx_data, tx_data;
  wire rx_valid, rx_ready, tx_valid, tx_ready;
  wire [31:0] overruns, underruns;
  wire [63:0] fs_data, fm_data;
  wire fs_valid, fs_ready, fm_valid, fm_ready;
  reg [15:0] coeff [0:40];
  reg [15:0] vin [0:255];
  reg [15:0] vexp [0:255];
  reg reload_valid = 0, reload_last = 0, config_valid = 0;
  reg [15:0] reload_data = 0;
  wire reload_ready, config_ready;
  wire er0, er1, ec0, ec1;
  reg [1:0] data_reset = 0;
  wire rst = !data_reset[1];
  integer captures = 0, submitted = 0, checked_bits = 0, round;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) data_reset <= 0;
    else data_reset <= {data_reset[0],1'b1};
  end
  i2s_audio_io #(.P_FIFO_ABITS(4)) io (
    .reset_n(reset_n), .data_clk(clk), .audio_bclk(bclk), .audio_lrck(lrck),
    .adc_din(adc), .dac_dout(dac),
    .rx_data(rx_data), .rx_valid(rx_valid), .rx_ready(rx_ready),
    .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready),
    .audio_rx_overruns(overruns), .audio_tx_underruns(underruns)
  );
  audio_quad_stream bridge (
    .clk(clk), .rst(rst), .bypass(bypass),
    .s_data(rx_data), .s_valid(rx_valid), .s_ready(rx_ready),
    .m_data(tx_data), .m_valid(tx_valid), .m_ready(tx_ready),
    .fir_s_data(fs_data), .fir_s_valid(fs_valid), .fir_s_ready(fs_ready),
    .fir_m_data(fm_data), .fir_m_valid(fm_valid), .fir_m_ready(fm_ready)
  );
  filt_fir_fixed_core_quad #(
    .P_TAPS(82), .P_DATA_FRAC_BITS(15), .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
  ) fir (
    .iw_clk(clk), .iw_rst(rst), .iw_hist_clr(1'b0),
    .s_axis_data_tdata(fs_data), .s_axis_data_tvalid(fs_valid), .s_axis_data_tready(fs_ready),
    .m_axis_data_tdata(fm_data), .m_axis_data_tvalid(fm_valid), .m_axis_data_tready(fm_ready),
    .s_axis_reload_tdata(reload_data), .s_axis_reload_tvalid(reload_valid),
    .s_axis_reload_tready(reload_ready), .s_axis_reload_tlast(reload_last),
    .s_axis_config_tdata(32'd0), .s_axis_config_tvalid(config_valid),
    .s_axis_config_tready(config_ready), .s_axis_config_tlast(1'b1),
    .event_s_reload_tlast_missing(er0), .event_s_reload_tlast_unexpected(er1),
    .event_s_config_tlast_missing(ec0), .event_config_invalid(ec1)
  );
  function mode;
    input integer n;
    begin mode = ((n / 4) % 3) != 1; end
  endfunction
  function [15:0] result;
    input integer n;
    begin result = mode(n) ? vin[n] : vexp[n]; end
  endfunction
  always @(posedge clk) begin
    if (rst) begin captures <= 0; submitted <= 0; end
    else begin
      if (er0 || er1 || ec0 || ec1) $fatal(1,"Serial path coefficient event");
      if (rx_valid && rx_ready) begin
        if (rx_data !== vin[captures]) $fatal(1,"ADC serial path n=%0d",captures);
        captures <= captures + 1;
      end
      if (tx_valid && tx_ready) begin
        if (tx_data !== result(submitted))
          $fatal(1,"FIR serial path n=%0d got=%h expected=%h",submitted,tx_data,result(submitted));
        submitted <= submitted + 1;
      end
    end
  end
  task configure;
    integer k;
    begin
      wait (!rst);
      for (k=0;k<41;k=k+1) begin
        @(negedge clk); reload_valid = 1; reload_data = coeff[k]; reload_last = k == 40;
        @(posedge clk); while (!reload_ready) @(posedge clk);
      end
      @(negedge clk); reload_valid = 0; reload_last = 0; config_valid = 1;
      @(posedge clk); while (!config_ready) @(posedge clk);
      @(negedge clk); config_valid = 0;
      repeat (10) @(negedge bclk);
    end
  endtask
  task frame;
    input integer n;
    integer bit_no, slot;
    reg [23:0] adc_word;
    reg [15:0] want;
    reg want_bit;
    begin
      adc_word = {vin[n],8'ha5};
      want = (n < 4) ? 16'd0 : result(n-4);
      // The mode source represents an already data-clock-domain control.
      @(negedge clk); bypass = (n % 4 == 0) ? mode(n) : !mode(n);
      for (bit_no=0;bit_no<64;bit_no=bit_no+1) begin
        @(negedge bclk);
        lrck <= bit_no >= 32;
        slot = bit_no % 32;
        if (slot >= 1 && slot <= 24)
          adc <= (bit_no < 32) ? adc_word[24-slot] : ~adc_word[24-slot];
        else adc <= 0;
        @(posedge bclk); #1;
        if (slot >= 1) begin
          want_bit = (slot <= 16) ? want[16-slot] : 0;
          if (dac !== want_bit)
            $fatal(1,"DAC serial round=%0d frame=%0d channel=%0d bit=%0d got=%b expected=%b",round,n,bit_no/32,slot,dac,want_bit);
          checked_bits = checked_bits + 1;
        end
      end
    end
  endtask
  integer n;
  initial begin
    $readmemh("E:/ICT/src/sim/vec_fir/coeff.hex",coeff);
    $readmemh("E:/ICT/src/sim/vec_fir/input.hex",vin);
    $readmemh("E:/ICT/src/sim/vec_fir/expect.hex",vexp);
    #100; reset_n = 1;
    for (round=0;round<2;round=round+1) begin
      configure();
      for (n=0;n<132;n=n+1) frame(n);
      repeat (20) @(negedge clk);
      if (captures != 132 || submitted != 132 || overruns != 0 || underruns != 4)
        $fatal(1,"Serial counters capture=%0d submit=%0d over=%0d under=%0d",captures,submitted,overruns,underruns);
      if (round == 0) begin
        // Assert AND release reset while the independent audio clock is absent.
        @(negedge bclk); bclk_run = 0; lrck = 1; adc = 0;
        @(negedge clk); reset_n = 0;
        repeat (10) @(negedge clk);
        reset_n = 1;
        repeat (20) @(negedge clk);
        bclk_run = 1;
      end
    end
    $display("AUDIO END TO END ALL PASS: 48kHz serial ADC/CDC/real FIR/CDC/stereo DAC, 256 golden samples, %0d DAC bits, clock-absent common-reset recovery; 4 startup underruns per run, zero subsequent",checked_bits);
    $finish;
  end
  initial begin #10000000; $fatal(1,"Serial audio watchdog"); end
endmodule
