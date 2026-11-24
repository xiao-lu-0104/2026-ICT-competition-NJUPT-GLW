`timescale 1ns/1ps
//50 MHz -> 70 MHz (cpu) + 126 MHz (data plane) clock generator for the Wukong board.
//MMCME2_BASE primitive only (no IP): VCO = 50 * 63 / 5 = 630 MHz.
//  CLKOUT0 = 630 / 9 = 70.000 MHz (clk,  cpu + AHB + bridge + M0)
//  CLKOUT1 = 630 / 5 = 126.000 MHz (clk_fast, 64-bit data plane + FIR + DMA + UART)
//126 MHz (period 7.937 ns) instead of 130 MHz keeps ~+0.24 ns more setup margin than
//the 130 MHz build (+0.002 ns WNS) while losing only 3% data-plane throughput.
//M21 is an MRCC pin, so the MMCM input path is legal on this board.
module clk_gen_dual64 #(
  parameter real P_CPU_DIVIDE = 0.0 // 0 preserves this clock variant default
)(
  input   wire clk_in,      //board 50 MHz on M21
  input   wire reset_n,     //async reset, MMCM holds until locked
  output  wire clk,         //70 MHz,  BUFG buffered
  output  wire clk_fast,    //126 MHz, BUFG buffered
  output  wire locked
);

  wire clkfb;
  wire clkout0;
  wire clkout1;
  wire locked_i;

  MMCME2_BASE #(
    .BANDWIDTH          ("OPTIMIZED"),
    .CLKFBOUT_MULT_F    (63.000),
    .CLKFBOUT_PHASE     (0.0),
    .CLKIN1_PERIOD      (20.000),
    .CLKOUT0_DIVIDE_F   ((P_CPU_DIVIDE == 0.0) ? 9.000 : P_CPU_DIVIDE),
    .CLKOUT0_DUTY_CYCLE (0.5),
    .CLKOUT0_PHASE      (0.0),
    .CLKOUT1_DIVIDE     (5),
    .CLKOUT2_DIVIDE     (32),
    .CLKOUT3_DIVIDE     (32),
    .CLKOUT4_DIVIDE     (32),
    .CLKOUT5_DIVIDE     (32),
    .CLKOUT6_DIVIDE     (32),
    .DIVCLK_DIVIDE      (5),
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
