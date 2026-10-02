`timescale 1ns/1ps
//50 MHz -> 70 MHz clock generator for the Wukong board bring-up (optional stage).
//MMCME2_BASE primitive only (no IP): VCO = 50 * 21 = 1050 MHz, CLKOUT = 1050 / 15 = 70.000 MHz.
//M21 is an MRCC pin, so the MMCM input path is legal on this board.
module clk_gen_70m(
  input   wire clk_in,      //board 50 MHz on M21
  input   wire reset_n,     //async reset, MMCM holds until locked
  output  wire clk_out,     //70 MHz, BUFG buffered
  output  wire locked
);

  wire clkfb;
  wire clkout0;
  wire locked_i;

  MMCME2_BASE #(
    .BANDWIDTH          ("OPTIMIZED"),
    .CLKFBOUT_MULT_F    (21.000),
    .CLKFBOUT_PHASE     (0.0),
    .CLKIN1_PERIOD      (20.000),
    .CLKOUT0_DIVIDE_F   (15.000),
    .CLKOUT0_DUTY_CYCLE (0.5),
    .CLKOUT0_PHASE      (0.0),
    .CLKOUT1_DIVIDE     (16),
    .CLKOUT2_DIVIDE     (32),
    .CLKOUT3_DIVIDE     (32),
    .CLKOUT4_DIVIDE     (32),
    .CLKOUT5_DIVIDE     (32),
    .CLKOUT6_DIVIDE     (32),
    .DIVCLK_DIVIDE      (1),
    .REF_JITTER1        (0.010),
    .STARTUP_WAIT       ("FALSE")
  ) mmcm_inst0 (
    .CLKOUT0  (clkout0),
    .CLKOUT1  (),
    .CLKOUT2  (),
    .CLKOUT3  (),
    .CLKOUT4  (),
    .CLKOUT5  (),
    .CLKOUT6  (),
    .CLKFBOUT (clkfb),
    .CLKFBOUTB(),
    .CLKOUT0B (),
    .CLKOUT1B (),
    .CLKOUT2B (),
    .CLKOUT3B (),
    .CLKOUT4B (),
    .CLKOUT5B (),
    .CLKOUT6B (),
    .CLKFBIN  (clkfb),
    .CLKIN1   (clk_in),
    .CLKIN2   (1'b0),
    .CLKINSEL (1'b1),
    .DADDR    (7'h0),
    .DCLK     (1'b0),
    .DEN      (1'b0),
    .DI       (16'h0),
    .DO       (),
    .DRDY     (),
    .DWE      (1'b0),
    .LOCKED   (locked_i),
    .PSCLK    (1'b0),
    .PSEN     (1'b0),
    .PSINCDEC (1'b0),
    .PSDONE   (),
    .PWRDWN   (1'b0),
    .RST      (~reset_n)
  );

  BUFG bufg_inst0 (
    .I (clkout0),
    .O (clk_out)
  );

  assign locked = locked_i;

endmodule
