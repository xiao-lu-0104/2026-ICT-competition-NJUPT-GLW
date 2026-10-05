`timescale 1ns/1ps
//board wrapper for the 64-bit data-plane SoC (Wukong board, XC7A100T).
//  clk50 (M21) -> clk_gen_dual64: clk = 70 MHz (cpu domain), clk_fast = 126 MHz (data plane)
//  the core is held in reset until the MMCM reports lock.
//  P_INIT_FILE: 64-bit-line firmware image (src/firmware/fw64.mem for the current demo).
module soc_top_board64 #(
  parameter P_INIT_FILE = "none"
)(
  input   wire clk50,       //M21, 50 MHz oscillator
  input   wire reset_n,     //H7 push button, active low
  input   wire uart_rxd,    //F3 <- CH340 TXD
  output  wire uart_txd,    //E3 -> CH340 RXD
  output  wire lockup       //G21 LED1: steady low = CPU healthy
);

  wire clk;
  wire clk_fast;
  wire locked;
  wire rst_n_core;

  clk_gen_dual64 clkgen_inst0 (
    .clk_in   (clk50),
    .reset_n  (reset_n),
    .clk      (clk),
    .clk_fast (clk_fast),
    .locked   (locked)
  );

  //hold the core in reset until the MMCM is locked
  assign rst_n_core = reset_n & locked;

  soc_top_dual64 #(
    .P_INIT_FILE  (P_INIT_FILE),
    .P_FIR_SPC    (4),
    .P_CLK_FAST_HZ(126_000_000)
  ) core_inst0 (
    .clk      (clk),
    .clk_fast (clk_fast),
    .reset_n  (rst_n_core),
    .uart_rxd (uart_rxd),
    .uart_txd (uart_txd),
    .lockup   (lockup)
  );

endmodule
