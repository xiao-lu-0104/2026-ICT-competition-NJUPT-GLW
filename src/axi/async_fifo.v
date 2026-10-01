`timescale 1ns/1ps
//async fifo: gray-code pointers + 2ff synchronizers (dual-clock safe)
//single push on w_clk / single pop on r_clk, data path holds until popped
module async_fifo #(
  parameter integer P_WIDTH = 32,
  parameter integer P_ABITS = 3              //depth = 2^P_ABITS
)(
  //write side
  input  wire               w_clk,
  input  wire               w_rst_n,
  input  wire               w_push,
  output wire               w_full,
  input  wire [P_WIDTH-1:0] w_data,
  //read side
  input  wire               r_clk,
  input  wire               r_rst_n,
  input  wire               r_pop,
  output wire               r_empty,
  output wire [P_WIDTH-1:0] r_data
);

  localparam integer LP_DEPTH = (1 << P_ABITS);

  reg  [P_WIDTH-1:0]  mem_r [0:LP_DEPTH-1];
  reg  [P_ABITS:0]    wbin_r, wgray_r, rbin_r, rgray_r;
  (* ASYNC_REG = "TRUE" *) reg  [P_ABITS:0]    rgray_wq1, rgray_wq2;  //rgray synced into w domain
  (* ASYNC_REG = "TRUE" *) reg  [P_ABITS:0]    wgray_rq1, wgray_rq2;  //wgray synced into r domain

  wire w_do = w_push && !w_full;
  wire r_do = r_pop  && !r_empty;

  wire [P_ABITS:0] wbin_n = wbin_r + w_do;
  wire [P_ABITS:0] rbin_n = rbin_r + r_do;
  wire [P_ABITS:0] wgray_n = (wbin_n >> 1) ^ wbin_n;
  wire [P_ABITS:0] rgray_n = (rbin_n >> 1) ^ rbin_n;

  //full/empty from synced gray pointers; full is REGISTERED (Cummings style) so the
  //push path w_do -> wbin_n -> wgray_n -> w_full -> w_do stays comb-loop free
  reg w_full_r;
  always @(posedge w_clk) begin
    if (!w_rst_n) w_full_r <= 1'b0;
    else          w_full_r <= (wgray_n == {~rgray_wq2[P_ABITS:P_ABITS-1], rgray_wq2[P_ABITS-2:0]});
  end
  assign w_full  = w_full_r;
  assign r_empty = (rgray_r == wgray_rq2);

  always @(posedge w_clk) begin
    if (!w_rst_n) begin
      wbin_r  <= {P_ABITS+1{1'b0}};
      wgray_r <= {P_ABITS+1{1'b0}};
      rgray_wq1 <= {P_ABITS+1{1'b0}};
      rgray_wq2 <= {P_ABITS+1{1'b0}};
    end else begin
      if (w_do) mem_r[wbin_r[P_ABITS-1:0]] <= w_data;
      wbin_r  <= wbin_n;
      wgray_r <= wgray_n;
      rgray_wq1 <= rgray_r;
      rgray_wq2 <= rgray_wq1;
    end
  end

  always @(posedge r_clk) begin
    if (!r_rst_n) begin
      rbin_r  <= {P_ABITS+1{1'b0}};
      rgray_r <= {P_ABITS+1{1'b0}};
      wgray_rq1 <= {P_ABITS+1{1'b0}};
      wgray_rq2 <= {P_ABITS+1{1'b0}};
    end else begin
      rbin_r  <= rbin_n;
      rgray_r <= rgray_n;
      wgray_rq1 <= wgray_r;
      wgray_rq2 <= wgray_rq1;
    end
  end

  //read port is combinational on the r side (distributed ram)
  assign r_data = mem_r[rbin_r[P_ABITS-1:0]];

endmodule
