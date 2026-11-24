`timescale 1ns/1ps
//50 MHz -> 70 MHz (cpu) + 130 MHz (data plane) clock generator -- the 130 MHz
//experiment variant (board-level production default stays 126 MHz in
//clk_gen_dual64.v; build scripts pick exactly one of the two files, both share
//the module name clk_gen_dual64).
//MMCME2_BASE primitive only (no IP): VCO = 50 * 52 / 2 = 1300 MHz.
//  CLKOUT0 = 1300 / 18.5 = 70.270 MHz (clk,  cpu + AHB + bridge + M0; +0.4%, plenty of margin)
//  CLKOUT1 = 1300 / 10   = 130.000 MHz (clk_fast, 64-bit data plane + FIR + DMA + UART)
//VCO 1300 MHz is legal for xc7a100t-2 (600-1440 MHz) and CLKFBOUT_MULT_F 52 is
//within the 2-64 range (an earlier M=91/VCO=910 idea was rejected by Vivado).
//known-tight one (WNS +0.002 ns when last implemented) -- use for the
//"130 MHz on real silicon" experiment/evidence, not as the demo default.
//NOTE: pair this with -generic P_CLK_FAST_HZ=130000000 so the UART divisor
//becomes 1128 (130e6/115200) instead of 1093.
module clk_gen_dual64 #(
  parameter real P_CPU_DIVIDE = 0.0 // 0 preserves this clock variant default
)(
  input   wire clk_in,      //board 50 MHz on M22 (V1 board)
  input   wire reset_n,     //async reset, MMCM holds until locked
  output  wire clk,         //70 MHz,  BUFG buffered
  output  wire clk_fast,    //130 MHz, BUFG buffered
  output  wire locked
);

  wire clkfb;
  wire clkout0;
  wire clkout1;
  wire locked_i;

  MMCME2_BASE #(
    .BANDWIDTH          ("OPTIMIZED"),
    .CLKFBOUT_MULT_F    (52.000),
    .CLKFBOUT_PHASE     (0.0),
    .CLKIN1_PERIOD      (20.000),
    .CLKOUT0_DIVIDE_F   ((P_CPU_DIVIDE == 0.0) ? 18.500 : P_CPU_DIVIDE),
    .CLKOUT0_DUTY_CYCLE (0.5),
    .CLKOUT0_PHASE      (0.0),
    .CLKOUT1_DIVIDE     (10),
    .CLKOUT2_DIVIDE     (32),
    .CLKOUT3_DIVIDE     (32),
    .CLKOUT4_DIVIDE     (32),
    .CLKOUT5_DIVIDE     (32),
    .CLKOUT6_DIVIDE     (32),
    .DIVCLK_DIVIDE      (2),
    .REF_JITTER1        (0.010),
    .STARTUP_WAIT       ("FALSE")
  ) mmcm_inst0 (
    .CLKOUT0  (clkout0),
    .CLKOUT1  (clkout1),
    .CLKFBOUT (clkfb),
    .CLKFBIN  (clkfb),
    .CLKIN1   (clk_in),
    .LOCKED   (locked_i),
    .PWRDWN   (1'b0),
    .RST      (~reset_n)
  );

  BUFG bufg_clk (
    .I (clkout0),
    .O (clk)
  );

  BUFG bufg_clk_fast (
    .I (clkout1),
    .O (clk_fast)
  );

  assign locked = locked_i;

endmodule
