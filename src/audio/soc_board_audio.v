`timescale 1ns/1ps
// Isolated SoC audio candidate; one shared four-lane FIR, scheduler disabled.
module soc_board_audio #(
  parameter P_INIT_FILE="none"
)(
  input wire clk50, reset_n, uart_rxd, adc_din,
  output wire uart_txd, lockup,
  output wire audio_mclk, audio_bclk, audio_lrck, dac_dout
);
  wire clk,clk_fast,locked,audio_locked,audio_logic_clk,bclk_sample_enable,bclk_fall_enable;
  clk_gen_dual64 #(.P_CPU_DIVIDE(18.125)) clkgen_inst0 (
    .clk_in(clk50),.reset_n(1'b1),.clk(clk),.clk_fast(clk_fast),.locked(locked));
  audio_clock_gen audio_clock (
    .clk50(clk50),.audio_mclk(audio_mclk),.audio_bclk(audio_bclk),
    .audio_lrck(audio_lrck),.locked(audio_locked),.audio_logic_clk(audio_logic_clk),
    .bclk_sample_enable(bclk_sample_enable),.bclk_fall_enable(bclk_fall_enable));
  soc_top_audio #(.P_INIT_FILE(P_INIT_FILE),.P_DATA_DW(128),
    .P_FIR_SPC(4),.P_CLK_FAST_HZ(130000000),.P_SCHED_EN(0)) core_inst0 (
    .clk(clk),.clk_fast(clk_fast),.reset_n(reset_n && locked && audio_locked),
    .uart_rxd(uart_rxd),.uart_txd(uart_txd),.lockup(lockup),
    .audio_bclk(audio_bclk),.audio_lrck(audio_lrck),.adc_din(adc_din),.dac_dout(dac_dout),
    .audio_logic_clk(audio_logic_clk),.bclk_sample_enable(bclk_sample_enable),.bclk_fall_enable(bclk_fall_enable));
endmodule
