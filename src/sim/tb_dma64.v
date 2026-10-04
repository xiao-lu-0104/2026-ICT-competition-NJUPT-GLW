`timescale 1ns/1ps
// tb_dma64: dma6 with P_MDW=64 (64-bit data plane) against axi_sram_ctrl P_DW=64.
// CPU/BFM side stays 32-bit register access; master side moves 64-bit beats.
// Reuses the register map and BFM style of tb_dma; memory inspected hierarchically.

module tb_dma64;

  reg clk;
  reg reset_n;

  initial clk = 0;
  always #10 clk = ~clk;

  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  integer i, j, errs, p;
  reg [31:0]stv;

  //---- CPU BFM (32b slave side) ----
  reg c_awvalid;
  wire c_awready;
  reg [31:0]c_awaddr;
  reg c_awid;
  reg [7:0]c_awlen;
  reg [2:0]c_awsize;
  reg [1:0]c_awburst;
  reg [31:0]c_wdata;
  reg [3:0]c_wstrb;
  reg c_wlast;
  reg c_wvalid;
  wire c_wready;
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
  wire [31:0]c_rdata;
  wire [1:0]c_rresp;
  wire c_rlast;
  wire c_rvalid;
  reg c_rready;

  reg ext_trig;
  wire [5:0]irq;

  //---- DMA master (64b) ----
  wire d_awvalid;
  wire d_awready;
  wire [31:0]d_awaddr;
  wire d_awid;
  wire [7:0]d_awlen;
  wire [2:0]d_awsize;
  wire [1:0]d_awburst;
  wire [63:0]d_wdata;
  wire [7:0]d_wstrb;
  wire d_wlast;
  wire d_wvalid;
  wire d_wready;
  wire [1:0]d_bresp;
  wire d_bvalid;
  wire d_bready;
  wire d_arvalid;
  wire d_arready;
  wire [31:0]d_araddr;
  wire d_arid;
  wire [7:0]d_arlen;
  wire [2:0]d_arsize;
  wire [1:0]d_arburst;
  wire [63:0]d_rdata;
  wire [1:0]d_rresp;
  wire d_rlast;
  wire d_rvalid;
  wire d_rready;

  dma6 #(.P_IDW(1), .P_MDW(64)) dma6_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .ext_trig(ext_trig),
    .irq(irq),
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
    .s_bid(),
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
    .s_rid(),
    .s_rdata(c_rdata),
    .s_rresp(c_rresp),
    .s_rlast(c_rlast),
    .s_rvalid(c_rvalid),
    .s_rready(c_rready),
    .m_awid(d_awid),
    .m_awaddr(d_awaddr),
    .m_awlen(d_awlen),
    .m_awsize(d_awsize),
    .m_awburst(d_awburst),
    .m_awvalid(d_awvalid),
    .m_awready(d_awready),
    .m_wdata(d_wdata),
    .m_wstrb(d_wstrb),
    .m_wlast(d_wlast),
    .m_wvalid(d_wvalid),
    .m_wready(d_wready),
    .m_bid(1'b0),
    .m_bresp(d_bresp),
    .m_bvalid(d_bvalid),
    .m_bready(d_bready),
    .m_arid(),
    .m_araddr(d_araddr),
    .m_arlen(d_arlen),
    .m_arsize(d_arsize),
    .m_arburst(d_arburst),
    .m_arvalid(d_arvalid),
    .m_arready(d_arready),
    .m_rid(1'b0),
    .m_rdata(d_rdata),
    .m_rresp(d_rresp),
    .m_rlast(d_rlast),
    .m_rvalid(d_rvalid),
    .m_rready(d_rready)
  );

  //---- 64-bit memory (M1 module under test as well) ----
  axi_sram_ctrl #(.P_IDW(1), .P_DW(64), .P_SIZE(8192)) sram_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(d_awid),
    .s_awaddr(d_awaddr),
    .s_awlen(d_awlen),
    .s_awsize(d_awsize),
    .s_awburst(d_awburst),
    .s_awvalid(d_awvalid),
    .s_awready(d_awready),
    .s_wdata(d_wdata),
    .s_wstrb(d_wstrb),
    .s_wlast(d_wlast),
    .s_wvalid(d_wvalid),
    .s_wready(d_wready),
    .s_bid(),
    .s_bresp(d_bresp),
    .s_bvalid(d_bvalid),
    .s_bready(d_bready),
    .s_arid(d_arid),
    .s_araddr(d_araddr),
    .s_arlen(d_arlen),
    .s_arsize(d_arsize),
    .s_arburst(d_arburst),
    .s_arvalid(d_arvalid),
    .s_arready(d_arready),
    .s_rid(),
    .s_rdata(d_rdata),
    .s_rresp(d_rresp),
    .s_rlast(d_rlast),
    .s_rvalid(d_rvalid),
    .s_rready(d_rready)
  );

  localparam [31:0] DB=32'h4000_1000;
  localparam [31:0] C0=32'h4000_1100;
  localparam [31:0] CTRL_RUN  =32'h0000_003B; //start|inten|burst8|inc|inc (8-beat bursts)
  localparam [31:0] CTRL_LONG =32'h0000_007B; //+bit6: single long burst up to 256 beats

  //cpu-side AXI master (32b slave side)
  task axi_wr;
    input [31:0]a;
    input [31:0]d;
    begin
      @(negedge clk);
      c_awvalid = 1;
      c_awaddr = a;
      c_awid = 1'b0;
      c_awlen = 8'd0;
      c_awsize = 3'b010;
      c_awburst = 2'b01;
      c_wvalid = 1;
      c_wdata = d;
      c_wstrb = 4'hF;
      c_wlast = 1'b1;
      c_bready = 1;
      @(posedge clk); //AW handshake
      @(negedge clk);
      c_awvalid = 0;
      @(posedge clk); //W handshake
      @(negedge clk);
      c_wvalid = 0;
      while (!c_bvalid) @(posedge clk);
      @(posedge clk); //B handshake
      @(negedge clk);
      c_bready = 0;
    end
  endtask

  task axi_rd;
    input [31:0]a;
    output [31:0]d;
    begin
      @(negedge clk);
      c_arvalid = 1;
      c_araddr = a;
      c_arid = 1'b0;
      c_arlen = 8'd0;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      c_rready = 1;
      @(posedge clk); //AR handshake
      @(negedge clk);
      c_arvalid = 0;
      while (!c_rvalid) @(posedge clk);
      d = c_rdata;
      @(posedge clk); //R handshake
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  task wait_done;
    input integer ch;
    input integer maxp;
    reg [31:0]st;
    begin
      p = 0;
      st = 32'h0;
      while (p < maxp) begin
        axi_rd(DB + 32'h100 + ch * 32'h20 + 32'h10, st);
        if (st[0] | st[2]) p = maxp;
        else p = p + 1;
      end
      if (!(st[0] | st[2])) begin
        errs = errs + 1;
        $display("  [TIMEOUT] ch%0d not finished", ch);
      end
    end
  endtask

  //expect channel done with NO error flag
  task wait_done_ok;
    input integer ch;
    input integer maxp;
    reg [31:0]st;
    begin
      p = 0;
      st = 32'h0;
      while (p < maxp) begin
        axi_rd(DB + 32'h100 + ch * 32'h20 + 32'h10, st);
        if (st[0] | st[2]) p = maxp;
        else p = p + 1;
      end
      if (!st[0]) begin
        errs = errs + 1;
        $display("  [TIMEOUT] ch%0d not done (st=%h)", ch, st);
      end
      if (st[2]) begin
        errs = errs + 1;
        $display("  [UNEXPECTED ERR] ch%0d st=%h", ch, st);
      end
    end
  endtask

  //expect channel to finish with the error flag set (bad config)
  task wait_err;
    input integer ch;
    input integer maxp;
    reg [31:0]st;
    begin
      p = 0;
      st = 32'h0;
      while (p < maxp) begin
        axi_rd(DB + 32'h100 + ch * 32'h20 + 32'h10, st);
        if (st[0] | st[2]) p = maxp;
        else p = p + 1;
      end
      if (!st[2]) begin
        errs = errs + 1;
        $display("  [MISSING ERR] ch%0d expected err flag, st=%h", ch, st);
      end
    end
  endtask

  //compare 64b words: n words from sbase vs dbase
  task chk_copy64;
    input [31:0]sbase;
    input [31:0]dbase;
    input integer n;
    begin
      for (j = 0; j < n; j = j + 1) begin
        if (sram_inst0.mem[(dbase >> 3) + j] !== sram_inst0.mem[(sbase >> 3) + j]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] %h[%0d] = %h, expect %h", dbase, j,
                     sram_inst0.mem[(dbase >> 3) + j], sram_inst0.mem[(sbase >> 3) + j]);
        end
      end
    end
  endtask

  initial begin
    c_awvalid = 0;
    c_awaddr = 0;
    c_awid = 0;
    c_awlen = 0;
    c_awsize = 3'b010;
    c_awburst = 2'b01;
    c_wvalid = 0;
    c_wdata = 0;
    c_wstrb = 4'hF;
    c_wlast = 1'b1;
    c_bready = 0;
    c_arvalid = 0;
    c_araddr = 0;
    c_arid = 0;
    c_arlen = 0;
    c_arsize = 3'b010;
    c_arburst = 2'b01;
    c_rready = 0;
    ext_trig = 0;
    errs = 0;
    #150;
    for (i = 0; i < 8192; i = i + 1)
      sram_inst0.mem[i] = {32'hDEAD_0000 + i * 2 + 1, 32'h1234_0000 + i * 2}; //64b pattern

    $display("==== DMA6-64 TB START ====");

    $display("[TEST1] register read (VER)");
    axi_rd(DB, stv);
    if (stv !== 32'h0001_0006) begin
      errs = errs + 1;
      $display("  [FAIL] VER = %h, expect 00010006", stv);
    end else $display("  VER = %h OK", stv);

    $display("[TEST2] basic copy ch0: 0x400->0x800, 512B (64 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd512);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 400);
    chk_copy64(32'h0000_0400, 32'h0000_0800, 64);

    $display("[TEST3] long single burst: 0x4000->0x5000, 2048B (256 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_4000);
    axi_wr(C0 + 32'h4, 32'h0000_5000);
    axi_wr(C0 + 32'h8, 32'd2048);
    axi_wr(C0 + 32'hC, CTRL_LONG);
    wait_done_ok(0, 1000);
    chk_copy64(32'h0000_4000, 32'h0000_5000, 256);

    $display("[TEST4] 4KB-crossing both sides: 0x0FE8->0x2FE8, 1016B (127 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0FE8);
    axi_wr(C0 + 32'h4, 32'h0000_2FE8);
    axi_wr(C0 + 32'h8, 32'd1016);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 1000);
    chk_copy64(32'h0000_0FE8, 32'h0000_2FE8, 127);

    $display("[TEST5] bad cfg: LEN=1012 not 8x -> err flag, no hang");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd1012);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_err(0, 200);

    $display("[TEST6] bad cfg: src 0x404 not 8-aligned -> err flag");
    axi_wr(C0 + 32'h0, 32'h0000_0404);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd256);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_err(0, 200);

    $display("[TEST7] recovery after errors: 0x400->0x800, 256B (32 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd256);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 400);
    chk_copy64(32'h0000_0400, 32'h0000_0800, 32);

    if (errs == 0) $display("==== DMA6-64 TB: ALL PASS (7 tests) ====");
    else           $display("==== DMA6-64 TB: FAIL, errs=%0d ====", errs);
    $finish;
  end

endmodule
