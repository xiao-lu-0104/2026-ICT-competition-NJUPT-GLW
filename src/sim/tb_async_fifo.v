`timescale 1ns/1ps
module fifo_reset_case #(parameter ABITS=2, W_HALF=5, R_HALF=7, R_PHASE=1)(output reg done=0);
  reg wc=0, rc=0, reset_n=0;
  always #(W_HALF) wc=~wc;
  initial begin #(R_PHASE); forever #(R_HALF) rc=~rc; end
  (* ASYNC_REG="TRUE" *) reg [1:0] wr=0, rr=0;
  always @(posedge wc or negedge reset_n)
    if (!reset_n) wr<=0; else wr<={wr[0],1'b1};
  always @(posedge rc or negedge reset_n)
    if (!reset_n) rr<=0; else rr<={rr[0],1'b1};
  reg push=0,pop=0;
  wire full,empty;
  integer wn=0,rn=0,phase=0,full_hits=0,empty_hits=0,epoch;
  reg [31:0] model[0:4095];
  wire [31:0] data=32'h51ab0000+(epoch*32'h10000)+wn;
  wire [31:0] result;
  async_fifo #(.P_WIDTH(32),.P_ABITS(ABITS)) dut(
    .w_clk(wc),.w_rst_n(wr[1]),.w_push(push),.w_full(full),.w_data(data),
    .r_clk(rc),.r_rst_n(rr[1]),.r_pop(pop),.r_empty(empty),.r_data(result));
  reg [ABITS:0] prev_w=0,prev_r=0,diff_w,diff_r;
  always @(posedge wc) begin
    if (!wr[1]) begin wn=0;prev_w=0; end
    else begin
      diff_w=dut.wgray_r^prev_w;
      if ((diff_w & (diff_w-1'b1)) != 0) $fatal(1,"FIFO Gray write changed multiple bits");
      prev_w=dut.wgray_r;
      if (full) full_hits=full_hits+1;
      if (push && !full) begin model[wn]=data;wn=wn+1; end
    end
  end
  always @(posedge rc) begin
    if (!rr[1]) begin rn=0;prev_r=0; end
    else begin
      diff_r=dut.rgray_r^prev_r;
      if ((diff_r & (diff_r-1'b1)) != 0) $fatal(1,"FIFO Gray read changed multiple bits");
      prev_r=dut.rgray_r;
      if (empty) empty_hits=empty_hits+1;
      if (pop && !empty) begin
        if (rn>=wn || result !== model[rn]) $fatal(1,"FIFO order mismatch depth=%0d index=%0d",1<<ABITS,rn);
        rn=rn+1;
      end
    end
  end
  always @(negedge wc) push=reset_n && (phase==1 || (phase==2 && (($random & 3)!=0)));
  always @(negedge rc) pop=reset_n && (phase==3 || (phase==2 && (($random & 3)!=0)));
  initial begin
    for (epoch=0;epoch<3;epoch=epoch+1) begin
      // Reset both domains off-edge, including two occupied FIFO flushes.
      phase=0; reset_n=0;
      #103; reset_n=1;
      repeat (5) @(negedge wc);
      phase=1;
      repeat (70) @(negedge wc);
      phase=2;
      repeat (1500) @(negedge wc);
      if (epoch==2) begin
        phase=3;
        repeat (80) @(negedge rc);
        if (wn!=rn || !empty) $fatal(1,"FIFO drain failed");
      end else begin
        phase=1;
        repeat (70) @(negedge wc);
        if (!full) $fatal(1,"FIFO reset stimulus did not reach full");
      end
      #2;
    end
    if (full_hits==0 || empty_hits==0 || wn<100) $fatal(1,"FIFO coverage missing");
    $display("FIFO depth=%0d ordered=%0d full=%0d empty=%0d",1<<ABITS,rn,full_hits,empty_hits);
    done=1;
  end
endmodule
module tb_async_fifo;
  wire d0,d1,d2,d3,d4,d5;
  fifo_reset_case #(.ABITS(2)) a(d0);
  fifo_reset_case #(.ABITS(3)) b(d1);
  fifo_reset_case #(.ABITS(4)) c(d2);
  fifo_reset_case #(.ABITS(2),.W_HALF(7),.R_HALF(5)) d(d3);
  fifo_reset_case #(.ABITS(4),.W_HALF(7),.R_HALF(5)) e(d4);
  fifo_reset_case #(.ABITS(3),.W_HALF(5),.R_HALF(5)) f(d5);
  initial begin wait(d0 && d1 && d2 && d3 && d4 && d5); $display("ASYNC FIFO RESET ALL PASS"); $finish; end
  initial begin #1000000; $fatal(1,"FIFO watchdog timeout"); end
endmodule
