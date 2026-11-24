`timescale 1ns/1ps
//tb_merge64: axi_merge64 (32b A port + 64b B port -> 64b SRAM64).
//Checks: A-port lane placement (low/high 4-byte lanes), B-port 64-bit bursts,
//round-trip data integrity, and mixed A+B traffic (arbitration + no deadlock).

module tb_merge64;

  reg clk;
  reg reset_n;
  integer errs, p;

  initial clk = 0;
  always #10 clk = ~clk;
  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  //A: 32-bit master
  reg  [0:0] a_awid;
  reg  [31:0] a_awaddr;
  reg  [7:0] a_awlen;
  reg  [2:0] a_awsize;
  reg  [1:0] a_awburst;
  reg  a_awvalid;
  wire a_awready;
  reg  [31:0] a_wdata;
  reg  [3:0] a_wstrb;
  reg  a_wlast;
  reg  a_wvalid;
  wire a_wready;
  wire [0:0] a_bid;
  wire [1:0] a_bresp;
  wire a_bvalid;
  reg  a_bready;
  reg  [0:0] a_arid;
  reg  [31:0] a_araddr;
  reg  [7:0] a_arlen;
  reg  [2:0] a_arsize;
  reg  [1:0] a_arburst;
  reg  a_arvalid;
  wire a_arready;
  wire [0:0] a_rid;
  wire [31:0] a_rdata;
  wire [1:0] a_rresp;
  wire a_rlast;
  wire a_rvalid;
  reg  a_rready;

  //B: 64-bit master
  reg  [0:0] b_awid;
  reg  [31:0] b_awaddr;
  reg  [7:0] b_awlen;
  reg  [2:0] b_awsize;
  reg  [1:0] b_awburst;
  reg  b_awvalid;
  wire b_awready;
  reg  [63:0] b_wdata;
  reg  [7:0] b_wstrb;
  reg  b_wlast;
  reg  b_wvalid;
  wire b_wready;
  wire [0:0] b_bid;
  wire [1:0] b_bresp;
  wire b_bvalid;
  reg  b_bready;
  reg  [0:0] b_arid;
  reg  [31:0] b_araddr;
  reg  [7:0] b_arlen;
  reg  [2:0] b_arsize;
  reg  [1:0] b_arburst;
  reg  b_arvalid;
  wire b_arready;
  wire [0:0] b_rid;
  wire [63:0] b_rdata;
  wire [1:0] b_rresp;
  wire b_rlast;
  wire b_rvalid;
  reg  b_rready;

  //S: to SRAM64
  wire [0:0] s_awid;
  wire [31:0] s_awaddr;
  wire [7:0] s_awlen;
  wire [2:0] s_awsize;
  wire [1:0] s_awburst;
  wire s_awvalid;
  wire s_awready;
  wire [63:0] s_wdata;
  wire [7:0] s_wstrb;
  wire s_wlast;
  wire s_wvalid;
  wire s_wready;
  wire [0:0] s_bid;
  wire [1:0] s_bresp;
  wire s_bvalid;
  wire s_bready;
  wire [0:0] s_arid;
  wire [31:0] s_araddr;
  wire [7:0] s_arlen;
  wire [2:0] s_arsize;
  wire [1:0] s_arburst;
  wire s_arvalid;
  wire s_arready;
  wire [0:0] s_rid;
  wire [63:0] s_rdata;
  wire [1:0] s_rresp;
  wire s_rlast;
  wire s_rvalid;
  wire s_rready;

  axi_merge64 #(.P_IDW(1)) dut (
    .clk(clk), .reset_n(reset_n),
    .a_awid(a_awid), .a_awaddr(a_awaddr), .a_awlen(a_awlen), .a_awsize(a_awsize), .a_awburst(a_awburst),
    .a_awvalid(a_awvalid), .a_awready(a_awready), .a_wdata(a_wdata), .a_wstrb(a_wstrb), .a_wlast(a_wlast),
    .a_wvalid(a_wvalid), .a_wready(a_wready), .a_bid(a_bid), .a_bresp(a_bresp), .a_bvalid(a_bvalid), .a_bready(a_bready),
    .a_arid(a_arid), .a_araddr(a_araddr), .a_arlen(a_arlen), .a_arsize(a_arsize), .a_arburst(a_arburst),
    .a_arvalid(a_arvalid), .a_arready(a_arready), .a_rid(a_rid), .a_rdata(a_rdata), .a_rresp(a_rresp),
    .a_rlast(a_rlast), .a_rvalid(a_rvalid), .a_rready(a_rready),
    .b_awid(b_awid), .b_awaddr(b_awaddr), .b_awlen(b_awlen), .b_awsize(b_awsize), .b_awburst(b_awburst),
    .b_awvalid(b_awvalid), .b_awready(b_awready), .b_wdata(b_wdata), .b_wstrb(b_wstrb), .b_wlast(b_wlast),
    .b_wvalid(b_wvalid), .b_wready(b_wready), .b_bid(b_bid), .b_bresp(b_bresp), .b_bvalid(b_bvalid), .b_bready(b_bready),
    .b_arid(b_arid), .b_araddr(b_araddr), .b_arlen(b_arlen), .b_arsize(b_arsize), .b_arburst(b_arburst),
    .b_arvalid(b_arvalid), .b_arready(b_arready), .b_rid(b_rid), .b_rdata(b_rdata), .b_rresp(b_rresp),
    .b_rlast(b_rlast), .b_rvalid(b_rvalid), .b_rready(b_rready),
    .s_awid(s_awid), .s_awaddr(s_awaddr), .s_awlen(s_awlen), .s_awsize(s_awsize), .s_awburst(s_awburst),
    .s_awvalid(s_awvalid), .s_awready(s_awready), .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wlast(s_wlast),
    .s_wvalid(s_wvalid), .s_wready(s_wready), .s_bid(s_bid), .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
    .s_arid(s_arid), .s_araddr(s_araddr), .s_arlen(s_arlen), .s_arsize(s_arsize), .s_arburst(s_arburst),
    .s_arvalid(s_arvalid), .s_arready(s_arready), .s_rid(s_rid), .s_rdata(s_rdata), .s_rresp(s_rresp),
    .s_rlast(s_rlast), .s_rvalid(s_rvalid), .s_rready(s_rready)
  );

  axi_sram_ctrl #(.P_IDW(1), .P_DW(64), .P_SIZE(8192)) sram (
    .clk(clk), .reset_n(reset_n),
    .s_awid(s_awid), .s_awaddr(s_awaddr), .s_awlen(s_awlen), .s_awsize(s_awsize), .s_awburst(s_awburst),
    .s_awvalid(s_awvalid), .s_awready(s_awready), .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wlast(s_wlast),
    .s_wvalid(s_wvalid), .s_wready(s_wready), .s_bid(s_bid), .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
    .s_arid(s_arid), .s_araddr(s_araddr), .s_arlen(s_arlen), .s_arsize(s_arsize), .s_arburst(s_arburst),
    .s_arvalid(s_arvalid), .s_arready(s_arready), .s_rid(s_rid), .s_rdata(s_rdata), .s_rresp(s_rresp),
    .s_rlast(s_rlast), .s_rvalid(s_rvalid), .s_rready(s_rready)
  );

  integer i, j, k;
  reg [63:0] r64;
  reg [2:0] aw_st_q;
  integer ev_n;
  initial begin
    aw_st_q = 3'd0;
    ev_n = 0;
  end
  always @(posedge clk) begin
    if ((dut.aw_st !== aw_st_q) && (ev_n < 300)) begin
      ev_n = ev_n + 1;
      $display("  [ws] t=%0t %0d->%0d awd=%b wd=%b wbb=%b hot=%b sbv=%b sbr=%b aa=%b arr=%b wr=%b", $time,
               aw_st_q, dut.aw_st, dut.a_awdone, dut.a_wdone, dut.wr_busy, dut.a_wr_hot,
               s_bvalid, s_bready, a_awvalid, a_awready, a_wready);
    end
    aw_st_q = dut.aw_st;
  end

  //---- A single-beat write (32b) ----
  task a_wr32;
    input [31:0] a;
    input [31:0] d;
    begin
      @(negedge clk);
      a_awvalid = 1; a_awaddr = a; a_awid = 0; a_awlen = 0; a_awsize = 3'b010; a_awburst = 2'b01;
      a_wvalid = 1; a_wdata = d; a_wstrb = 4'hF; a_wlast = 1;
      a_bready = 1;
      fork
        begin while (!(a_awvalid && a_awready)) @(posedge clk); end
        begin while (!(a_wvalid  && a_wready )) @(posedge clk); end
      join
      @(negedge clk);
      a_awvalid = 0; a_wvalid = 0;
      while (!a_bvalid) @(posedge clk);
      @(posedge clk); @(negedge clk); a_bready = 0;
    end
  endtask

  //---- A single-beat read (32b) ----
  task a_rd32;
    input [31:0] a;
    output [31:0] d;
    begin
      @(negedge clk);
      a_arvalid = 1; a_araddr = a; a_arid = 0; a_arlen = 0; a_arsize = 3'b010; a_arburst = 2'b01;
      a_rready = 1;
      while (!(a_arvalid && a_arready)) @(posedge clk);
      @(negedge clk); a_arvalid = 0;
      while (!a_rvalid) @(posedge clk);
      d = a_rdata;
      @(posedge clk); @(negedge clk); a_rready = 0;
    end
  endtask

  //---- B write burst (64b, nbeats, data = fb + k) ----
  task b_wr_burst;
    input [31:0] base;
    input integer n;
    input [63:0] fb;
    begin
      @(negedge clk);
      b_awvalid = 1; b_awaddr = base; b_awid = 0; b_awlen = n - 1; b_awsize = 3'b011; b_awburst = 2'b01;
      b_wvalid = 0;
      while (!(b_awvalid && b_awready)) @(posedge clk);
      @(negedge clk); b_awvalid = 0;
      for (k = 0; k < n; k = k + 1) begin
        b_wvalid = 1; b_wdata = fb + k; b_wstrb = 8'hFF; b_wlast = (k == n - 1);
        while (!(b_wvalid && b_wready)) @(posedge clk);
        @(negedge clk);
      end
      b_wvalid = 0;
      b_bready = 1;
      while (!b_bvalid) @(posedge clk);
      @(posedge clk); @(negedge clk); b_bready = 0;
    end
  endtask

  //---- B read burst (64b, nbeats), checks against fb + k ----
  task b_rd_burst_chk;
    input [31:0] base;
    input integer n;
    input [63:0] fb;
    begin
      @(negedge clk);
      b_arvalid = 1; b_araddr = base; b_arid = 0; b_arlen = n - 1; b_arsize = 3'b011; b_arburst = 2'b01;
      b_rready = 1;
      while (!(b_arvalid && b_arready)) @(posedge clk);
      @(negedge clk); b_arvalid = 0;
      for (k = 0; k < n; k = k + 1) begin
        @(posedge clk);
        while (!(b_rvalid && b_rready)) @(posedge clk);
        if (b_rdata !== (fb + k)) begin
          errs = errs + 1;
          if (errs <= 10) $display("  [B-RD MISMATCH] beat%0d = %h expect %h", k, b_rdata, fb + k);
        end
      end
      @(negedge clk); b_rready = 0;
    end
  endtask

  initial begin
    a_awvalid = 0; a_awaddr = 0; a_awid = 0; a_awlen = 0; a_awsize = 3'b010; a_awburst = 2'b01;
    a_wvalid = 0; a_wdata = 0; a_wstrb = 4'hF; a_wlast = 1; a_bready = 0;
    a_arvalid = 0; a_araddr = 0; a_arid = 0; a_arlen = 0; a_arsize = 3'b010; a_arburst = 2'b01; a_rready = 0;
    b_awvalid = 0; b_awaddr = 0; b_awid = 0; b_awlen = 0; b_awsize = 3'b011; b_awburst = 2'b01;
    b_wvalid = 0; b_wdata = 0; b_wstrb = 8'hFF; b_wlast = 1; b_bready = 0;
    b_arvalid = 0; b_araddr = 0; b_arid = 0; b_arlen = 0; b_arsize = 3'b011; b_arburst = 2'b01; b_rready = 0;
    errs = 0;
    #150;

    $display("==== MERGE64 TB START ====");
    $display("  [T1] A lane writes");

    //TEST1: A-side lane placement: write low lane @0x10, high lane @0x14
    a_wr32(32'h0000_0010, 32'hA5A5_1111);
    a_wr32(32'h0000_0014, 32'h5A5A_2222);
    if (sram.mem[32'h10 >> 3] !== 64'h5A5A_2222_A5A5_1111) begin
      errs = errs + 1;
      $display("  [FAIL] mem[2] = %h expect 5a5a2222a5a51111", sram.mem[32'h10 >> 3]);
    end

    //TEST2: A-side lane reads
    a_rd32(32'h0000_0010, r64[31:0]);
    if (r64[31:0] !== 32'hA5A5_1111) begin
      errs = errs + 1;
      $display("  [FAIL] A-rd low lane = %h", r64[31:0]);
    end
    a_rd32(32'h0000_0014, r64[31:0]);
    if (r64[31:0] !== 32'h5A5A_2222) begin
      errs = errs + 1;
      $display("  [FAIL] A-rd high lane = %h", r64[31:0]);
    end

    //TEST3: B write burst 8 beats @0x1000, data 64'h1000_0000+k
    $display("  [T3] B write burst");
    b_wr_burst(32'h0000_1000, 8, 64'h0000_0000_1000_0000);
    for (j = 0; j < 8; j = j + 1) begin
      if (sram.mem[(32'h1000 >> 3) + j] !== (64'h0000_0000_1000_0000 + j)) begin
        errs = errs + 1;
        $display("  [FAIL] B-wr beat%0d = %h", j, sram.mem[(32'h1000 >> 3) + j]);
      end
    end
    //A-side narrow reads of B-written data (cross-check lanes)
    a_rd32(32'h0000_1000, r64[31:0]);
    if (r64[31:0] !== 32'h1000_0000) begin
      errs = errs + 1;
      $display("  [FAIL] A-rd after B = %h", r64[31:0]);
    end

    //TEST4: B read burst returns what B wrote
    $display("  [T4] B read burst");
    b_rd_burst_chk(32'h0000_1000, 8, 64'h0000_0000_1000_0000);

    //TEST5: mixed traffic: B writes 16 beats while A issues 4 single reads
    $display("  [T5] mixed");
    fork
      b_wr_burst(32'h0000_2000, 16, 64'h0000_0000_2000_0000);
      begin
        for (j = 0; j < 4; j = j + 1) begin
          a_rd32(32'h0000_0010, r64[31:0]);
          if (r64[31:0] !== 32'hA5A5_1111) begin
            errs = errs + 1;
            $display("  [FAIL] mixed A-rd = %h", r64[31:0]);
          end
        end
      end
    join
    for (j = 0; j < 16; j = j + 1) begin
      if (sram.mem[(32'h2000 >> 3) + j] !== (64'h0000_0000_2000_0000 + j)) begin
        errs = errs + 1;
        $display("  [FAIL] mixed B-wr beat%0d = %h", j, sram.mem[(32'h2000 >> 3) + j]);
      end
    end

    //TEST6: B read burst while A writes
    $display("  [T6] mixed 2");
    fork
      b_rd_burst_chk(32'h0000_2000, 16, 64'h0000_0000_2000_0000);
      begin
        a_wr32(32'h0000_0030, 32'hDEAD_BEEF);
      end
    join
    if (sram.mem[32'h30 >> 3][31:0] !== 32'hDEAD_BEEF) begin
      errs = errs + 1;
      $display("  [FAIL] mixed A-wr = %h", sram.mem[32'h30 >> 3]);
    end

    //TEST7: continuous B read bursts while A reads (system pattern:
    //DMA streaming reads from SRAM vs CPU instruction fetch reads)
    $display("[TEST7] concurrent B read bursts + A reads");
    fork
      begin : b_rd_loop
        for (j = 0; j < 8; j = j + 1)
          b_rd_burst_chk(32'h0000_1000, 8, 64'h0000_0000_1000_0000);
      end
      begin : a_rd_loop
        for (i = 0; i < 64; i = i + 1)
          a_rd32(32'h0000_0010, r64[31:0]);
      end
    join
    $display("  [OK] concurrent phase completed");

    // T8: flush a read burst stalled at its consumer, then reuse ownership.
    @(negedge clk); b_araddr = 32'h1000; b_arlen = 7;
    b_arvalid = 1; b_rready = 0;
    @(posedge clk); while (!b_arready) @(posedge clk);
    @(negedge clk); b_arvalid = 0;
    repeat (3) @(negedge clk);
    if (!b_rvalid) begin errs = errs + 1; $display("[FAIL] no stalled read before reset"); end
    #3; reset_n = 0;
    repeat (3) @(negedge clk);
    reset_n = 1;
    @(negedge clk);
    if (b_rvalid || a_rvalid || dut.rd_busy || dut.wr_busy) begin
      errs = errs + 1; $display("[FAIL] stale owner/response after reset");
    end
    b_rd_burst_chk(32'h1000, 8, 64'h1000_0000);
    // T9: abort an A-port address with its W beat absent, then restart.
    @(negedge clk); a_awaddr = 32'h40; a_awvalid = 1; a_wvalid = 0;
    @(posedge clk); while (!a_awready) @(posedge clk);
    @(negedge clk); a_awvalid = 0;
    repeat (2) @(negedge clk);
    #3; reset_n = 0;
    repeat (3) @(negedge clk);
    reset_n = 1;
    a_wr32(32'h40, 32'h1234_abcd);
    a_rd32(32'h40, r64[31:0]);
    if (r64[31:0] !== 32'h1234_abcd) begin
      errs = errs + 1; $display("[FAIL] recovery after partial AW reset");
    end
    if (errs == 0) $display("==== MERGE64 TB ALL PASS (9 tests) ====");
    else           $display("==== MERGE64 TB FAIL, errs=%0d ====", errs);
    $finish;
  end

  //watchdog: if a deadlock wedges the DUT, shout with the FSM state
  initial begin
    #5_000_000;
    $display("");
    $display("==== MERGE64 TB WATCHDOG: DEADLOCK? ====");
    $display("  aw_st=%0d a_awdone=%b a_wdone=%b wr_busy=%b wr_is_b=%b b_awdone=%b",
             dut.aw_st, dut.a_awdone, dut.a_wdone, dut.wr_busy, dut.wr_is_b, dut.b_awdone);
    $display("  ar_st=%0d a_ardone=%b rd_busy=%b rd_is_b=%b b_ardone=%b",
             dut.ar_st, dut.a_ardone, dut.rd_busy, dut.rd_is_b, dut.b_ardone);
    $display("  s_arvalid=%b s_arready=%b s_rvalid=%b s_rready=%b s_rlast=%b",
             s_arvalid, s_arready, s_rvalid, s_rready, s_rlast);
    $display("  wr: s_awvalid=%b s_awready=%b s_wvalid=%b s_wready=%b s_bvalid=%b s_bready=%b s_wlast=%b",
             s_awvalid, s_awready, s_wvalid, s_wready, s_bvalid, s_bready, s_wlast);
    $display("  wrA: a_awvalid=%b a_awready=%b a_wvalid=%b a_wready=%b a_wack=%b a_wr_hot=%b a_awaddr_e=%h a_wdata_e=%h",
             a_awvalid, a_awready, a_wvalid, a_wready, dut.a_wack, dut.a_wr_hot, dut.a_awaddr_e, dut.a_wdata_r);
    $display("  wrB: b_awvalid=%b b_awready=%b b_wvalid=%b b_wready=%b b_bvalid=%b b_bready=%b b_awdone=%b",
             b_awvalid, b_awready, b_wvalid, b_wready, b_bvalid, b_bready, dut.b_awdone);
    $display("  b_arvalid=%b b_arready=%b b_rvalid=%b b_rready=%b b_rlast=%b",
             b_arvalid, b_arready, b_rvalid, b_rready, b_rlast);
    $finish;
  end

endmodule
