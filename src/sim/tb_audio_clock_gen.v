`timescale 1ns/1ps
module tb_audio_clock_gen;
  reg clk50 = 0;
  always #10 clk50 = ~clk50;
  wire mclk, bclk, lrck, locked;
  audio_clock_gen dut (.clk50(clk50), .audio_mclk(mclk),
    .audio_bclk(bclk), .audio_lrck(lrck), .locked(locked));
  realtime before_edge, elapsed, mperiod;
  integer n, edges = 0;
  reg observe = 0, previous_lrck = 0;
  always @(posedge mclk) begin
    if (observe) begin
      #1;
      edges = edges + 1;
      if (lrck != previous_lrck && bclk !== 1'b0)
        $fatal(1,"LRCK transition is not on falling BCLK");
      previous_lrck = lrck;
    end
  end
  initial begin
    wait (locked);
    repeat (512) @(posedge mclk);
    @(posedge mclk); before_edge = $realtime;
    repeat (32) @(posedge mclk);
    mperiod = ($realtime-before_edge)/32.0;
    if (mperiod < 81.28 || mperiod > 81.48)
      $fatal(1,"MCLK period %0.6f ns outside nominal tolerance",mperiod);
    @(posedge bclk); before_edge = $realtime;
    repeat (64) @(posedge bclk);
    elapsed = $realtime-before_edge;
    if (elapsed < mperiod*256-1 || elapsed > mperiod*256+1)
      $fatal(1,"MCLK/BCLK ratio incorrect");
    #2; previous_lrck = lrck; observe = 1;
    @(posedge lrck); before_edge = $realtime;
    repeat (4) @(posedge lrck);
    elapsed = ($realtime-before_edge)/4.0;
    observe = 0;
    if (elapsed < mperiod*256-1 || elapsed > mperiod*256+1)
      $fatal(1,"MCLK/LRCK ratio incorrect");
    if (!locked) $fatal(1,"Audio MMCM lost lock");
    $display("AUDIO CLOCK GEN ALL PASS: MCLK period=%0.6fns, frame=%0.6fns, fs=%0.6fHz, 256fs/64fs, LRCK falling-edge alignment",mperiod,elapsed,1e9/elapsed);
    $finish;
  end
  initial begin #1000000; $fatal(1,"Audio clock watchdog"); end
endmodule
