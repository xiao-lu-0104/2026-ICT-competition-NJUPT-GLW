`timescale 1ns/1ps

//64-bit data-plane SRAM controller regression: mirrors tb_sram cases on a
//64-bit port (P_DW=64, 8192x64 = 64KB), plus byte-lane strobes across both
//halves and an 8-byte-stride neighbor-isolation check.
module tb_sram64;

  reg clk;
  reg reset_n;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  reg c_awvalid;
  wire c_awready;
  reg [31:0]c_awaddr;
  reg c_awid;
  reg [7:0]c_awlen;
  reg [2:0]c_awsize;
  reg [1:0]c_awburst;
  reg [63:0]c_wdata;
  reg [7:0]c_wstrb;
  reg c_wlast;
  reg c_wvalid;
  wire c_wready;
  wire c_bid;
  wire [1:0]c_bresp;
  wire c_bvalid;
  reg c_bready;

  reg c_arvalid;
  wire c_arready;
  reg [31:0]c_araddr;
  reg c_arid;
  reg [7:0]c_arlen;
  reg [2:0]c_arsize;
  reg [1:0]c_arburst;
  wire c_rid;
  wire [63:0]c_rdata;
  wire [1:0]c_rresp;
  wire c_rlast;
  wire c_rvalid;
  reg c_rready;

  reg c_id;
  reg [63:0]r_data [0:15];
  reg r_bid;
  reg r_rid;
  reg [1:0]r_bresp;
  reg [1:0]r_rresp;
  integer r_cnt;
  integer done;

  axi_sram_ctrl #(
    .P_IDW(1),
    .P_DW(64),
    .P_SIZE(8192)
  ) dut (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(c_awid),
    .s_awaddr(c_awaddr),
    .s_awlen(c_awlen),
    .s_awsize(c_awsize),
    .s_awburst(c_awburst),
    .s_awvalid(c_awvalid),
    .s_awready(c_awready),
    .s_wdata(c_wdata),
    .s_wstrb(c_wstrb),
    .s_wlast(c_wlast),
    .s_wvalid(c_wvalid),
    .s_wready(c_wready),
    .s_bid(c_bid),
    .s_bresp(c_bresp),
    .s_bvalid(c_bvalid),
    .s_bready(c_bready),
    .s_arid(c_arid),
    .s_araddr(c_araddr),
    .s_arlen(c_arlen),
    .s_arsize(c_arsize),
    .s_arburst(c_arburst),
    .s_arvalid(c_arvalid),
    .s_arready(c_arready),
    .s_rid(c_rid),
    .s_rdata(c_rdata),
    .s_rresp(c_rresp),
    .s_rlast(c_rlast),
    .s_rvalid(c_rvalid),
    .s_rready(c_rready)
  );

  task axi_wr;
    input [31:0]a;
    input [7:0]len;
    input [63:0]d0;
    input [7:0]st;
    integer i;
    begin
      @(negedge clk);
      c_awid = c_id;
      c_awaddr = a;
      c_awlen = len;
      c_awsize = 3'b011;
      c_awburst = 2'b01;
      c_awvalid = 1;
      @(posedge clk);
      while (!c_awready) @(posedge clk);
      @(negedge clk);
      c_awvalid = 0;
      c_bready = 1;
      for (i = 0; i <= len; i = i + 1) begin
        c_wdata = d0 + i;
        c_wstrb = st;
        c_wlast = (i == len);
        c_wvalid = 1;
        @(posedge clk);
        while (!c_wready) @(posedge clk);
        @(negedge clk);
      end
      c_wvalid = 0;
      @(posedge clk);
      while (!c_bvalid) @(posedge clk);
      r_bid = c_bid;
      r_bresp = c_bresp;
      @(negedge clk);
      c_bready = 0;
    end
  endtask

  task axi_rd;
    input [31:0]a;
    input [7:0]len;
    integer n;
    begin
      @(negedge clk);
      c_arid = c_id;
      c_araddr = a;
      c_arlen = len;
      c_arsize = 3'b011;
      c_arburst = 2'b01;
      c_arvalid = 1;
      @(posedge clk);
      while (!c_arready) @(posedge clk);
      @(negedge clk);
      c_arvalid = 0;
      c_rready = 1;
      n = 0;
      done = 0;
      while (!done) begin
        @(posedge clk);
        if (c_rvalid && c_rready) begin
          r_data[n] = c_rdata;
          if (n == 0) r_rid = c_rid;
          r_rresp = c_rresp;
          if (c_rlast) done = 1;
          n = n + 1;
        end
      end
      r_cnt = n;
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  integer i;

  initial begin
    c_awvalid = 0;
    c_awaddr = 0;
    c_awid = 0;
    c_awlen = 0;
    c_awsize = 3'b011;
    c_awburst = 2'b01;
    c_wdata = 0;
    c_wstrb = 8'hFF;
    c_wlast = 1'b1;
    c_wvalid = 0;
    c_bready = 0;
    c_arvalid = 0;
    c_araddr = 0;
    c_arid = 0;
    c_arlen = 0;
    c_arsize = 3'b011;
    c_arburst = 2'b01;
    c_rready = 0;
    c_id = 0;
    errs = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $display("==== SRAM64 TB START ====");

    //case1 single 64-bit word write/read
    axi_wr(32'h0000_0100, 8'd0, 64'hAABBCCDD_11223344, 8'hFF);
    if (r_bresp !== 2'b00) begin
      errs = errs + 1;
      $display("  [FAIL] c1 bresp=%b", r_bresp);
    end
    axi_rd(32'h0000_0100, 8'd0);
    if (r_data[0] !== 64'hAABBCCDD_11223344) begin
      errs = errs + 1;
      $display("  [FAIL] c1 rd=%h", r_data[0]);
    end

    //case2 byte-lane strobes across both halves + 8-byte neighbor isolation
    axi_wr(32'h0000_0108, 8'd0, 64'h99AABBCC_DDEEFF00, 8'hFF);
    axi_wr(32'h0000_0100, 8'd0, 64'h00000000_0000AAAA, 8'h03);
    axi_rd(32'h0000_0100, 8'd0);
    if (r_data[0] !== 64'hAABBCCDD_1122AAAA) begin
      errs = errs + 1;
      $display("  [FAIL] c2 low-lane rd=%h", r_data[0]);
    end
    axi_wr(32'h0000_0100, 8'd0, 64'hBBBB0000_00000000, 8'hF0);
    axi_rd(32'h0000_0100, 8'd0);
    if (r_data[0] !== 64'hBBBB0000_1122AAAA) begin
      errs = errs + 1;
      $display("  [FAIL] c2 high-lane rd=%h", r_data[0]);
    end
    axi_rd(32'h0000_0108, 8'd0);
    if (r_data[0] !== 64'h99AABBCC_DDEEFF00) begin
      errs = errs + 1;
      $display("  [FAIL] c2 neighbor rd=%h", r_data[0]);
    end

    //case3 burst 16 beats of 64-bit
    axi_wr(32'h0000_0200, 8'd15, 64'h0000_0000_0000_5000, 8'hFF);
    axi_rd(32'h0000_0200, 8'd15);
    if (r_cnt !== 16) begin
      errs = errs + 1;
      $display("  [FAIL] c3 cnt=%0d", r_cnt);
    end
    for (i = 0; i < 16; i = i + 1)
      if (r_data[i] !== (64'h5000 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c3 rd[%0d]=%h", i, r_data[i]);
      end

    //case4 id echo
    c_id = 1;
    axi_wr(32'h0000_0110, 8'd0, 64'h0123456789ABCDEF, 8'hFF);
    if (r_bid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c4 bid=%b", r_bid);
    end
    axi_rd(32'h0000_0110, 8'd0);
    if (r_data[0] !== 64'h0123456789ABCDEF || r_rid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rd=%h rid=%b", r_data[0], r_rid);
    end
    c_id = 0;

    //case5 error response and write inhibit
    axi_wr(32'h0000_0000, 8'd0, 64'hCAFE_0001_CAFE_0001, 8'hFF);
    axi_wr(32'h0001_0000, 8'd0, 64'h0000_0000_0000_1234, 8'hFF);
    if (r_bresp !== 2'b10) begin
      errs = errs + 1;
      $display("  [FAIL] c5 wr resp=%b", r_bresp);
    end
    axi_rd(32'h0000_0000, 8'd0);
    if (r_data[0] !== 64'hCAFE_0001_CAFE_0001) begin
      errs = errs + 1;
      $display("  [FAIL] c5 bad write not inhibited rd=%h", r_data[0]);
    end
    axi_rd(32'h0002_0000, 8'd0);
    if (r_rresp !== 2'b10) begin
      errs = errs + 1;
      $display("  [FAIL] c5 rd resp=%b", r_rresp);
    end

    //case6 read+write concurrent
    fork
      axi_rd(32'h0000_0200, 8'd15);
      axi_wr(32'h0000_0300, 8'd15, 64'h0000_0000_0000_7000, 8'hFF);
    join
    for (i = 0; i < 16; i = i + 1)
      if (r_data[i] !== (64'h5000 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c6 rd[%0d]=%h", i, r_data[i]);
      end
    if (r_bresp !== 2'b00) begin
      errs = errs + 1;
      $display("  [FAIL] c6 wr resp=%b", r_bresp);
    end
    axi_rd(32'h0000_0300, 8'd15);
    for (i = 0; i < 16; i = i + 1)
      if (r_data[i] !== (64'h7000 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c6 wr data[%0d]=%h", i, r_data[i]);
      end

    //case7 back to back singles on 8-byte stride
    axi_wr(32'h0000_0118, 8'd0, 64'h1111_2222_3333_4444, 8'hFF);
    axi_wr(32'h0000_0120, 8'd0, 64'h5555_6666_7777_8888, 8'hFF);
    axi_rd(32'h0000_0118, 8'd0);
    if (r_data[0] !== 64'h1111_2222_3333_4444) begin
      errs = errs + 1;
      $display("  [FAIL] c7 rd0=%h", r_data[0]);
    end
    axi_rd(32'h0000_0120, 8'd0);
    if (r_data[0] !== 64'h5555_6666_7777_8888) begin
      errs = errs + 1;
      $display("  [FAIL] c7 rd1=%h", r_data[0]);
    end

    // Reset while a write burst is active: keep VALID high across its first
    // reset edge. The first committed beat survives; the next must not write.
    axi_wr(32'h400, 0, 64'h1111, 8'hff);
    axi_wr(32'h408, 0, 64'h2222, 8'hff);
    @(negedge clk);
    c_awaddr = 32'h400; c_awlen = 1; c_awvalid = 1;
    @(posedge clk); while (!c_awready) @(posedge clk);
    @(negedge clk); c_awvalid = 0;
    c_wvalid = 1; c_wlast = 0; c_wdata = 64'habcd;
    @(posedge clk); while (!c_wready) @(posedge clk);
    @(negedge clk); c_wlast = 1; c_wdata = 64'hdead;
    #2; reset_n = 0;
    #1;
    if (c_awready || c_wready || c_arready || c_bvalid || c_rvalid) begin
      errs = errs + 1; $display("[FAIL] reset bus not quiet");
    end
    repeat (3) @(negedge clk);
    c_wvalid = 0; reset_n = 1;
    axi_rd(32'h400, 0);
    if (r_data[0] !== 64'habcd) begin
      errs = errs + 1; $display("[FAIL] committed data lost on reset");
    end
    axi_rd(32'h408, 0);
    if (r_data[0] !== 64'h2222) begin
      errs = errs + 1; $display("[FAIL] reset edge wrote pending beat");
    end
    // Abandon a stalled read response, flush, then restart both directions.
    @(negedge clk); c_araddr = 32'h400; c_arlen = 1; c_arvalid = 1;
    @(posedge clk); while (!c_arready) @(posedge clk);
    @(negedge clk); c_arvalid = 0; c_rready = 0;
    repeat (2) @(negedge clk);
    if (!c_rvalid || c_rdata !== 64'habcd) begin
      errs = errs + 1; $display("[FAIL] read response before reset");
    end
    #2; reset_n = 0;
    repeat (3) @(negedge clk);
    reset_n = 1;
    @(negedge clk);
    if (c_rvalid || c_bvalid) begin
      errs = errs + 1; $display("[FAIL] stale response after reset");
    end
    axi_wr(32'h410, 0, 64'hfeed, 8'hff);
    axi_rd(32'h410, 0);
    if (r_data[0] !== 64'hfeed) begin
      errs = errs + 1; $display("[FAIL] restart after reset");
    end
    // An accepted final W may commit on the first reset edge; its B is flushed.
    @(negedge clk); c_awaddr=32'h418; c_awlen=0; c_awvalid=1; c_bready=0;
    @(posedge clk); while (!c_awready) @(posedge clk);
    @(negedge clk); c_awvalid=0; c_wdata=64'hcafe; c_wlast=1; c_wvalid=1;
    @(posedge clk); while (!c_wready) @(posedge clk);
    @(negedge clk); c_wvalid=0;
    #2; reset_n=0;
    repeat (3) @(negedge clk);
    reset_n=1;
    axi_rd(32'h418,0);
    if (r_data[0] !== 64'hcafe || c_bvalid) begin
      errs=errs+1; $display("[FAIL] accepted final write lost or stale B after reset");
    end
    $display("SRAM64 reset-in-flight checks complete");

    if (errs == 0) $display("==== SRAM64 ALL PASS ====");
    else $display("==== SRAM64 FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #1_000_000;
    $display("==== SRAM64 WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
