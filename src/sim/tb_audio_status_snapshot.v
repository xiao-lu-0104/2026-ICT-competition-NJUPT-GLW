`timescale 1ns/1ps
module tb_audio_status_snapshot;
  reg clk=0,aclk=0,reset_n=0;
  always #3.846 clk=~clk;
  always #162.76 aclk=~aclk;
  reg [1:0] reset_pipe=0;
  always @(posedge clk or negedge reset_n)
    if(!reset_n)reset_pipe<=0;else reset_pipe<={reset_pipe[0],1'b1};
  reg request=0;
  reg [31:0] rx=32'hfffffff0,tx=32'h80000000;
  wire busy,valid;
  wire [31:0] rx_s,tx_s;
  audio_status_snapshot dut (.data_clk(clk),.data_reset_n(reset_pipe[1]),
    .audio_clk(aclk),.reset_n(reset_n),.request(request),
    .source_rx_overruns(rx),.source_tx_underruns(tx),
    .busy(busy),.valid(valid),.rx_overruns(rx_s),.tx_underruns(tx_s));
  task snap;
    begin
      @(negedge clk);request=1;@(negedge clk);request=0;
      wait(valid && !busy);@(negedge clk);
      if(rx_s!==rx || tx_s!==tx)$fatal(1,"Audio coherent snapshot mismatch");
    end
  endtask
  initial begin
    repeat(8)@(negedge clk);reset_n=1;
    repeat(10)@(negedge aclk);
    snap();
    @(negedge aclk);rx=32'h12345678;tx=32'h87654321;
    repeat(20)@(negedge clk);
    if(rx_s!==32'hfffffff0 || tx_s!==32'h80000000)$fatal(1,"Snapshot changed without request");
    snap();
    @(negedge clk);request=1;@(negedge clk);request=0;
    repeat(2)@(negedge clk);reset_n=0;
    repeat(8)@(negedge clk);reset_n=1;
    repeat(10)@(negedge aclk);rx=2;tx=4;
    snap();
    $display("AUDIO STATUS SNAPSHOT ALL PASS: bundled counters, stable hold, repeated requests, reset during pending transfer");
    $finish;
  end
  initial begin #100000;$fatal(1,"Audio snapshot watchdog");end
endmodule
