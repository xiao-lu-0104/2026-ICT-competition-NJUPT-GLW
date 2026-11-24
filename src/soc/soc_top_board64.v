`timescale 1ns/1ps
//board wrapper for the 64-bit data-plane SoC (Wukong board V1, XC7A100T).
//  clk50 (M22, V1 board) -> clk_gen_dual64: clk = 70 MHz (cpu domain), clk_fast = 126 MHz (data plane)
//  the core is held in reset until the MMCM reports lock.
//  P_INIT_FILE: 64-bit-line firmware image (src/firmware/fw64.mem for the current demo).
//  P_CLK_FAST_HZ: actual fast-domain clock (126 MHz board default; pass 130_000_000 with
//  the clk_gen_dual64_130 clock variant for the 130 MHz experiment build).
module soc_top_board64 #(
  parameter P_INIT_FILE = "none",
  parameter integer P_CLK_FAST_HZ = 126_000_000,
  parameter integer P_DATA_DW = 64,
  parameter real P_CPU_DIVIDE = 0.0, // 0 = clock variant default
  parameter integer P_SCHED_EN = 0     //P05 block scheduler (0 = delivered default)
)(
  input   wire clk50,       //M22, 50 MHz oscillator (V1 board; M21 is dead on V1)
  input   wire reset_n,     //H7 push button, active low
  input   wire uart_rxd,    //F3 <- USB-UART bridge TXD
  output  wire uart_txd,    //E3 -> USB-UART bridge RXD
  output  wire lockup       //H6 LED (V1 led_1[0]): steady low = CPU healthy
);

  wire clk;
  wire clk_fast;
  wire locked;
  wire rst_n_core;

  // Keep MMCM clocks running during a logic/button reset. Synchronous RAM
  // controls must see reset clock edges; stopping the MMCM here would prevent
  // the flush. Configuration/GSR starts the MMCM; LOCKED still gates the SoC.
  clk_gen_dual64 #(.P_CPU_DIVIDE(P_CPU_DIVIDE)) clkgen_inst0 (
    .clk_in   (clk50),
    .reset_n  (1'b1),
    .clk      (clk),
    .clk_fast (clk_fast),
    .locked   (locked)
  );

  //hold the core in reset until the MMCM is locked
  assign rst_n_core = reset_n & locked;

  soc_top_dual64 #(
    .P_INIT_FILE  (P_INIT_FILE),
    .P_FIR_SPC    (4),
    .P_DATA_DW    (P_DATA_DW),
    .P_SCHED_EN   (P_SCHED_EN),
    .P_CLK_FAST_HZ(P_CLK_FAST_HZ)
  ) core_inst0 (
    .clk      (clk),
    .clk_fast (clk_fast),
    .reset_n  (rst_n_core),
    .uart_rxd (uart_rxd),
    .uart_txd (uart_txd),
    .lockup   (lockup)
  );

endmodule
