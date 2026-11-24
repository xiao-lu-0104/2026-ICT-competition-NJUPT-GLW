`timescale 1ns/1ps
// Optional FPGA-master audio clock source from the Wukong 50 MHz oscillator.
// Integer MMCM: VCO=725MHz, MCLK=725/59 MHz, fs=48000.529661Hz (+11.03ppm
// nominal relative to 48kHz; board oscillator tolerance is additional).
// No logic-button reset here: keep ADC clocks running while downstream audio
// logic receives its common reset. PCM1808 must be configured as SLAVE.
module audio_clock_gen (
  input wire clk50,
  output wire audio_mclk,
  output wire audio_bclk,
  output wire audio_lrck,
  output wire audio_logic_clk,
  output wire bclk_sample_enable, bclk_fall_enable,
  output wire locked
);
  wire fb_raw, fb, mclk_raw, mclk;
  MMCME2_BASE #(
    .CLKIN1_PERIOD(20.0),
    .DIVCLK_DIVIDE(2),
    .CLKFBOUT_MULT_F(29.0),
    .CLKOUT0_DIVIDE_F(59.0),
    .CLKOUT0_DUTY_CYCLE(0.5),
    .CLKOUT0_PHASE(0.0),
    .STARTUP_WAIT("FALSE")
  ) mmcm (
    .CLKIN1(clk50), .CLKFBIN(fb), .CLKFBOUT(fb_raw),
    .CLKOUT0(mclk_raw), .LOCKED(locked), .RST(1'b0), .PWRDWN(1'b0),
    .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(),
    .CLKOUT2(), .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(),
    .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
  );
  BUFG fb_buf (.I(fb_raw), .O(fb));
  BUFG mclk_buf (.I(mclk_raw), .O(mclk));
  reg [7:0] phase = 0;
  reg lrck_next = 0, lrck_pin = 0;
  wire [7:0] phase_ahead = phase + 8'd2;
  always @(posedge mclk) begin
    if (!locked) begin phase <= 0; lrck_next <= 0; end
    else begin
      phase <= phase + 1'b1;
      // Prepare one MCLK before the falling BCLK which starts a new slot.
      if (bclk_sample_enable) lrck_next <= phase_ahead[7];
    end
  end
  // phase[7] changes on a FALLING phase[1] edge: LRCK precedes the
  // following rising BCLK by half a BCLK period, as required by I2S.
  // State/FIFO logic uses MCLK+enables. Only the output launch flops use
  // falling BCLK, so external setup/hold is checked against actual edges.
  BUFG bclk_buf (.I(phase[1]), .O(audio_bclk));
  always @(negedge audio_bclk) begin
    if (!locked) lrck_pin <= 0;
    else lrck_pin <= lrck_next;
  end
  assign audio_lrck = lrck_pin;
  assign audio_logic_clk = mclk;
  assign bclk_sample_enable = locked && phase[1:0]==2'd2;
  assign bclk_fall_enable = locked && phase[1:0]==2'd3;
  // Forward MCLK with an I/O DDR register rather than a fabric data route.
  ODDR #(.DDR_CLK_EDGE("SAME_EDGE"), .INIT(1'b0), .SRTYPE("SYNC")) mclk_forward (
    .C(mclk), .CE(1'b1), .D1(1'b1), .D2(1'b0),
    .Q(audio_mclk), .R(1'b0), .S(1'b0)
  );
endmodule
