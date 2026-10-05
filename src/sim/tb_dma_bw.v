`timescale 1ns/1ps
//tb_dma_bw: pure-DMA streaming bandwidth benchmark: 64-bit vs 32-bit data plane.
//  chain A (64b, REAL path) : dma6(P_MDW=64) -> axi_merge64(B port, A tied idle) -> axi_sram_ctrl(P_DW=64)
//  chain B (32b, baseline)  : dma6(P_MDW=32) -> axi_sram_ctrl(P_DW=32) directly
//                             (an idle CPU through the old crossbar is a plain passthrough for the DMA;
//                              direct connection is FASTER for 32b, so the comparison is conservative)
//One run: 16KB SRAM->SRAM copy. Cycles counted from the first AR handshake to the final B handshake
//(pure data movement; register access excluded). Two modes: 256-beat long bursts / 8-beat bursts.
//clk = 130MHz (clk_fast). Copied data is byte-exact verified for both chains.
//Run: xvlog axi_sram_ctrl.v axi_merge64.v dma6.v tb_dma_bw.v
//     xelab tb_dma_bw --nolog -timescale 1ns/1ps -s bwsnap
//     xsim bwsnap -runall

module tb_dma_bw;

  localparam integer LN = 16384;                  //bytes per copy
  localparam [31:0] DB = 32'h4000_1000;           //dma6 register base
  localparam [31:0] CTRL_RUN  = 32'h0000_003B;    //start|inten|inc|inc, 8-beat bursts
  localparam [31:0] CTRL_LONG = 32'h0000_007B;    //+bit6: 256-beat bursts

  reg clk, reset_n;
  initial clk = 0;
  always #3.846 clk = ~clk;                       //130MHz
  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  integer cyc;
  initial cyc = 0;

  integer i, j, errs, p, bp100, gbm;
  integer m64_arb, m64_rbeat, m64_awb, m64_wbeat, m64_bb, m64_t0, m64_t1, m64_expect, m64_cyc;
  integer m32_arb, m32_rbeat, m32_awb, m32_wbeat, m32_bb, m32_t0, m32_t1, m32_expect, m32_cyc;
  integer m64_l, m64_b8, m32_l, m32_b8;
  integer m64_both, m64_ronly, m64_wonly, m64_idle, m64_sboth, m64_sronly, m64_swonly, m64_sidle;
  reg m64_meas, m32_meas;
  reg dbg;
  reg [7:0] dbg_v, dbg_vd;
  integer dbg_n;
  reg [31:0] stv;

  //================ chain A: 64b ================
  //CPU BFM (32b) -> dma64 slave
  reg         c64_awvalid;
  wire        c64_awready;
  reg  [31:0] c64_awaddr;
  reg         c64_awid;
  reg  [7:0]  c64_awlen;
  reg  [2:0]  c64_awsize;
  reg  [1:0]  c64_awburst;
  reg  [31:0] c64_wdata;
  reg  [3:0]  c64_wstrb;
  reg         c64_wlast;
  reg         c64_wvalid;
  wire        c64_wready;
  wire [1:0]  c64_bresp;
  wire        c64_bvalid;
  reg         c64_bready;
  reg         c64_arvalid;
  wire        c64_arready;
  reg  [31:0] c64_araddr;
  reg         c64_arid;
  reg  [7:0]  c64_arlen;
  reg  [2:0]  c64_arsize;
  reg  [1:0]  c64_arburst;
  wire [31:0] c64_rdata;
  wire [1:0]  c64_rresp;
  wire        c64_rlast;
  wire        c64_rvalid;
  reg         c64_rready;

  //dma64 master (64b)
  wire        d64_awvalid, d64_awready, d64_wvalid, d64_wready, d64_wlast;
  wire        d64_bvalid, d64_bready, d64_arvalid, d64_arready, d64_rvalid, d64_rready, d64_rlast;
  wire [31:0] d64_awaddr, d64_araddr;
  wire [63:0] d64_rdata;
  wire [63:0] d64_wdata;
  wire [7:0]  d64_awlen, d64_arlen, d64_wstrb;
  wire [2:0]  d64_awsize, d64_arsize;
  wire [1:0]  d64_awburst, d64_arburst, d64_bresp, d64_rresp;
  wire        d64_awid, d64_bid, d64_arid, d64_rid;

  //merge64 s-side (64b) -> sram64
  wire        w64_awvalid, w64_awready, w64_wvalid, w64_wready, w64_wlast;
  wire        w64_bvalid, w64_bready, w64_arvalid, w64_arready, w64_rvalid, w64_rready, w64_rlast;
  wire [31:0] w64_awaddr, w64_araddr;
  wire [63:0] w64_rdata;
  wire [63:0] w64_wdata;
  wire [7:0]  w64_awlen, w64_arlen, w64_wstrb;
  wire [2:0]  w64_awsize, w64_arsize;
  wire [1:0]  w64_awburst, w64_arburst, w64_bresp, w64_rresp;
  wire        w64_awid, w64_bid, w64_arid, w64_rid;

  dma6 #(.P_IDW(1), .P_MDW(64)) dma64_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .ext_trig(1'b0),
    .irq(),
    .s_awid(c64_awid), .s_awaddr(c64_awaddr), .s_awlen(c64_awlen), .s_awsize(c64_awsize), .s_awburst(c64_awburst),
    .s_awvalid(c64_awvalid), .s_awready(c64_awready),
    .s_wdata(c64_wdata), .s_wstrb(c64_wstrb), .s_wlast(c64_wlast), .s_wvalid(c64_wvalid), .s_wready(c64_wready),
    .s_bid(), .s_bresp(c64_bresp), .s_bvalid(c64_bvalid), .s_bready(c64_bready),
    .s_arid(c64_arid), .s_araddr(c64_araddr), .s_arlen(c64_arlen), .s_arsize(c64_arsize), .s_arburst(c64_arburst),
    .s_arvalid(c64_arvalid), .s_arready(c64_arready),
    .s_rid(), .s_rdata(c64_rdata), .s_rresp(c64_rresp), .s_rlast(c64_rlast), .s_rvalid(c64_rvalid), .s_rready(c64_rready),
    .m_awid(d64_awid), .m_awaddr(d64_awaddr), .m_awlen(d64_awlen), .m_awsize(d64_awsize), .m_awburst(d64_awburst),
    .m_awvalid(d64_awvalid), .m_awready(d64_awready),
    .m_wdata(d64_wdata), .m_wstrb(d64_wstrb), .m_wlast(d64_wlast), .m_wvalid(d64_wvalid), .m_wready(d64_wready),
    .m_bid(1'b0), .m_bresp(d64_bresp), .m_bvalid(d64_bvalid), .m_bready(d64_bready),
    .m_arid(), .m_araddr(d64_araddr), .m_arlen(d64_arlen), .m_arsize(d64_arsize), .m_arburst(d64_arburst),
    .m_arvalid(d64_arvalid), .m_arready(d64_arready),
    .m_rid(1'b0), .m_rdata(d64_rdata), .m_rresp(d64_rresp), .m_rlast(d64_rlast), .m_rvalid(d64_rvalid), .m_rready(d64_rready)
  );

  axi_merge64 #(.P_IDW(1)) merge64_inst (
    .clk(clk),
    .reset_n(reset_n),
    .a_awid(1'b0), .a_awaddr(32'h0), .a_awlen(8'h0), .a_awsize(3'b010), .a_awburst(2'b01),
    .a_awvalid(1'b0), .a_awready(),
    .a_wdata(32'h0), .a_wstrb(4'h0), .a_wlast(1'b0), .a_wvalid(1'b0), .a_wready(),
    .a_bid(), .a_bresp(), .a_bvalid(), .a_bready(1'b0),
    .a_arid(1'b0), .a_araddr(32'h0), .a_arlen(8'h0), .a_arsize(3'b010), .a_arburst(2'b01),
    .a_arvalid(1'b0), .a_arready(),
    .a_rid(), .a_rdata(), .a_rresp(), .a_rlast(), .a_rvalid(), .a_rready(1'b0),
    .b_awid(d64_awid), .b_awaddr(d64_awaddr), .b_awlen(d64_awlen), .b_awsize(d64_awsize), .b_awburst(d64_awburst),
    .b_awvalid(d64_awvalid), .b_awready(d64_awready),
    .b_wdata(d64_wdata), .b_wstrb(d64_wstrb), .b_wlast(d64_wlast), .b_wvalid(d64_wvalid), .b_wready(d64_wready),
    .b_bid(d64_bid), .b_bresp(d64_bresp), .b_bvalid(d64_bvalid), .b_bready(d64_bready),
    .b_arid(d64_arid), .b_araddr(d64_araddr), .b_arlen(d64_arlen), .b_arsize(d64_arsize), .b_arburst(d64_arburst),
    .b_arvalid(d64_arvalid), .b_arready(d64_arready),
    .b_rid(d64_rid), .b_rdata(d64_rdata), .b_rresp(d64_rresp), .b_rlast(d64_rlast), .b_rvalid(d64_rvalid), .b_rready(d64_rready),
    .s_awid(w64_awid), .s_awaddr(w64_awaddr), .s_awlen(w64_awlen), .s_awsize(w64_awsize), .s_awburst(w64_awburst),
    .s_awvalid(w64_awvalid), .s_awready(w64_awready),
    .s_wdata(w64_wdata), .s_wstrb(w64_wstrb), .s_wlast(w64_wlast), .s_wvalid(w64_wvalid), .s_wready(w64_wready),
    .s_bid(w64_bid), .s_bresp(w64_bresp), .s_bvalid(w64_bvalid), .s_bready(w64_bready),
    .s_arid(w64_arid), .s_araddr(w64_araddr), .s_arlen(w64_arlen), .s_arsize(w64_arsize), .s_arburst(w64_arburst),
    .s_arvalid(w64_arvalid), .s_arready(w64_arready),
    .s_rid(w64_rid), .s_rdata(w64_rdata), .s_rresp(w64_rresp), .s_rlast(w64_rlast), .s_rvalid(w64_rvalid), .s_rready(w64_rready)
  );

  axi_sram_ctrl #(.P_IDW(1), .P_DW(64), .P_SIZE(8192)) sram64_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(w64_awid), .s_awaddr(w64_awaddr), .s_awlen(w64_awlen), .s_awsize(w64_awsize), .s_awburst(w64_awburst),
    .s_awvalid(w64_awvalid), .s_awready(w64_awready),
    .s_wdata(w64_wdata), .s_wstrb(w64_wstrb), .s_wlast(w64_wlast), .s_wvalid(w64_wvalid), .s_wready(w64_wready),
    .s_bid(w64_bid), .s_bresp(w64_bresp), .s_bvalid(w64_bvalid), .s_bready(w64_bready),
    .s_arid(w64_arid), .s_araddr(w64_araddr), .s_arlen(w64_arlen), .s_arsize(w64_arsize), .s_arburst(w64_arburst),
    .s_arvalid(w64_arvalid), .s_arready(w64_arready),
    .s_rid(w64_rid), .s_rdata(w64_rdata), .s_rresp(w64_rresp), .s_rlast(w64_rlast), .s_rvalid(w64_rvalid), .s_rready(w64_rready)
  );

  //================ chain B: 32b ================
  reg         c32_awvalid;
  wire        c32_awready;
  reg  [31:0] c32_awaddr;
  reg         c32_awid;
  reg  [7:0]  c32_awlen;
  reg  [2:0]  c32_awsize;
  reg  [1:0]  c32_awburst;
  reg  [31:0] c32_wdata;
  reg  [3:0]  c32_wstrb;
  reg         c32_wlast;
  reg         c32_wvalid;
  wire        c32_wready;
  wire [1:0]  c32_bresp;
  wire        c32_bvalid;
  reg         c32_bready;
  reg         c32_arvalid;
  wire        c32_arready;
  reg  [31:0] c32_araddr;
  reg         c32_arid;
  reg  [7:0]  c32_arlen;
  reg  [2:0]  c32_arsize;
  reg  [1:0]  c32_arburst;
  wire [31:0] c32_rdata;
  wire [1:0]  c32_rresp;
  wire        c32_rlast;
  wire        c32_rvalid;
  reg         c32_rready;

  //dma32 master (32b) -> sram32 direct
  wire        d32_awvalid, d32_awready, d32_wvalid, d32_wready, d32_wlast;
  wire        d32_bvalid, d32_bready, d32_arvalid, d32_arready, d32_rvalid, d32_rready, d32_rlast;
  wire [31:0] d32_awaddr, d32_araddr, d32_rdata, d32_wdata;
  wire [7:0]  d32_awlen, d32_arlen;
  wire [3:0]  d32_wstrb;
  wire [2:0]  d32_awsize, d32_arsize;
  wire [1:0]  d32_awburst, d32_arburst, d32_bresp, d32_rresp;
  wire        d32_awid, d32_bid, d32_arid, d32_rid;

  dma6 #(.P_IDW(1), .P_MDW(32)) dma32_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .ext_trig(1'b0),
    .irq(),
    .s_awid(c32_awid), .s_awaddr(c32_awaddr), .s_awlen(c32_awlen), .s_awsize(c32_awsize), .s_awburst(c32_awburst),
    .s_awvalid(c32_awvalid), .s_awready(c32_awready),
    .s_wdata(c32_wdata), .s_wstrb(c32_wstrb), .s_wlast(c32_wlast), .s_wvalid(c32_wvalid), .s_wready(c32_wready),
    .s_bid(), .s_bresp(c32_bresp), .s_bvalid(c32_bvalid), .s_bready(c32_bready),
    .s_arid(c32_arid), .s_araddr(c32_araddr), .s_arlen(c32_arlen), .s_arsize(c32_arsize), .s_arburst(c32_arburst),
    .s_arvalid(c32_arvalid), .s_arready(c32_arready),
    .s_rid(), .s_rdata(c32_rdata), .s_rresp(c32_rresp), .s_rlast(c32_rlast), .s_rvalid(c32_rvalid), .s_rready(c32_rready),
    .m_awid(d32_awid), .m_awaddr(d32_awaddr), .m_awlen(d32_awlen), .m_awsize(d32_awsize), .m_awburst(d32_awburst),
    .m_awvalid(d32_awvalid), .m_awready(d32_awready),
    .m_wdata(d32_wdata), .m_wstrb(d32_wstrb), .m_wlast(d32_wlast), .m_wvalid(d32_wvalid), .m_wready(d32_wready),
    .m_bid(1'b0), .m_bresp(d32_bresp), .m_bvalid(d32_bvalid), .m_bready(d32_bready),
    .m_arid(), .m_araddr(d32_araddr), .m_arlen(d32_arlen), .m_arsize(d32_arsize), .m_arburst(d32_arburst),
    .m_arvalid(d32_arvalid), .m_arready(d32_arready),
    .m_rid(1'b0), .m_rdata(d32_rdata), .m_rresp(d32_rresp), .m_rlast(d32_rlast), .m_rvalid(d32_rvalid), .m_rready(d32_rready)
  );

  axi_sram_ctrl #(.P_IDW(1), .P_DW(32), .P_SIZE(16384)) sram32_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(d32_awid), .s_awaddr(d32_awaddr), .s_awlen(d32_awlen), .s_awsize(d32_awsize), .s_awburst(d32_awburst),
    .s_awvalid(d32_awvalid), .s_awready(d32_awready),
    .s_wdata(d32_wdata), .s_wstrb(d32_wstrb), .s_wlast(d32_wlast), .s_wvalid(d32_wvalid), .s_wready(d32_wready),
    .s_bid(d32_bid), .s_bresp(d32_bresp), .s_bvalid(d32_bvalid), .s_bready(d32_bready),
    .s_arid(d32_arid), .s_araddr(d32_araddr), .s_arlen(d32_arlen), .s_arsize(d32_arsize), .s_arburst(d32_arburst),
    .s_arvalid(d32_arvalid), .s_arready(d32_arready),
    .s_rid(d32_rid), .s_rdata(d32_rdata), .s_rresp(d32_rresp), .s_rlast(d32_rlast), .s_rvalid(d32_rvalid), .s_rready(d32_rready)
  );

  //================ monitors ================
  always @(posedge clk) begin
    cyc = cyc + 1;
    if (reset_n) begin
      //chain A
      if (d64_arvalid && d64_arready) begin
        m64_arb = m64_arb + 1;
        if (m64_meas && (m64_t0 < 0)) m64_t0 = cyc;
      end
      if (d64_rvalid && d64_rready) m64_rbeat = m64_rbeat + 1;
      if (d64_awvalid && d64_awready) m64_awb = m64_awb + 1;
      if (d64_wvalid && d64_wready) m64_wbeat = m64_wbeat + 1;
      if (d64_bvalid && d64_bready) begin
        m64_bb = m64_bb + 1;
        if (m64_meas && (m64_bb == m64_expect)) begin
          m64_t1 = cyc;
          m64_meas = 1'b0;
        end
      end
      if (m64_meas && (m64_t0 >= 0)) begin
        if ((d64_rvalid && d64_rready) && (d64_wvalid && d64_wready)) m64_both = m64_both + 1;
        else if (d64_rvalid && d64_rready) m64_ronly = m64_ronly + 1;
        else if (d64_wvalid && d64_wready) m64_wonly = m64_wonly + 1;
        else m64_idle = m64_idle + 1;
        if ((w64_rvalid && w64_rready) && (w64_wvalid && w64_wready)) m64_sboth = m64_sboth + 1;
        else if (w64_rvalid && w64_rready) m64_sronly = m64_sronly + 1;
        else if (w64_wvalid && w64_wready) m64_swonly = m64_swonly + 1;
        else m64_sidle = m64_sidle + 1;
      end
      if (dbg) begin
        dbg_v = {(d64_rvalid && d64_rready), (d64_wvalid && d64_wready),
                 (d64_arvalid && d64_arready), (d64_awvalid && d64_awready),
                 (w64_rvalid && w64_rready), (w64_wvalid && w64_wready),
                 w64_bvalid, d64_rlast};
        if (dbg_v !== dbg_vd) begin
          if (dbg_n < 80)
            $display("  [dbg] t=%0d rw=%b ar=%b aw=%b s_rw=%b bv=%b lvl=%0d awst=%0d wst=%0d",
                     cyc - m64_t0, dbg_v[7:6], dbg_v[5:4], dbg_v[3:2], dbg_v[1:0], w64_bvalid,
                     dma64_inst0.lvl, dma64_inst0.rd_st, dma64_inst0.wr_st);
          dbg_n = dbg_n + 1;
          dbg_vd = dbg_v;
        end
      end
      //chain B
      if (d32_arvalid && d32_arready) begin
        m32_arb = m32_arb + 1;
        if (m32_meas && (m32_t0 < 0)) m32_t0 = cyc;
      end
      if (d32_rvalid && d32_rready) m32_rbeat = m32_rbeat + 1;
      if (d32_awvalid && d32_awready) m32_awb = m32_awb + 1;
      if (d32_wvalid && d32_wready) m32_wbeat = m32_wbeat + 1;
      if (d32_bvalid && d32_bready) begin
        m32_bb = m32_bb + 1;
        if (m32_meas && (m32_bb == m32_expect)) begin
          m32_t1 = cyc;
          m32_meas = 1'b0;
        end
      end
    end
  end

  //================ CPU BFMs ================
  task axi64_wr;
    input [31:0] a;
    input [31:0] d;
    begin
      @(negedge clk);
      c64_awvalid = 1;
      c64_awaddr = a;
      c64_awid = 1'b0;
      c64_awlen = 8'd0;
      c64_awsize = 3'b010;
      c64_awburst = 2'b01;
      c64_wvalid = 1;
      c64_wdata = d;
      c64_wstrb = 4'hF;
      c64_wlast = 1'b1;
      c64_bready = 1;
      @(posedge clk);
      @(negedge clk);
      c64_awvalid = 0;
      @(posedge clk);
      @(negedge clk);
      c64_wvalid = 0;
      while (!c64_bvalid) @(posedge clk);
      @(posedge clk);
      @(negedge clk);
      c64_bready = 0;
    end
  endtask

  task axi64_rd;
    input [31:0] a;
    output [31:0] d;
    begin
      @(negedge clk);
      c64_arvalid = 1;
      c64_araddr = a;
      c64_arid = 1'b0;
      c64_arlen = 8'd0;
      c64_arsize = 3'b010;
      c64_arburst = 2'b01;
      c64_rready = 1;
      @(posedge clk);
      @(negedge clk);
      c64_arvalid = 0;
      while (!c64_rvalid) @(posedge clk);
      d = c64_rdata;
      @(posedge clk);
      @(negedge clk);
      c64_rready = 0;
    end
  endtask

  task axi32_wr;
    input [31:0] a;
    input [31:0] d;
    begin
      @(negedge clk);
      c32_awvalid = 1;
      c32_awaddr = a;
      c32_awid = 1'b0;
      c32_awlen = 8'd0;
      c32_awsize = 3'b010;
      c32_awburst = 2'b01;
      c32_wvalid = 1;
      c32_wdata = d;
      c32_wstrb = 4'hF;
      c32_wlast = 1'b1;
      c32_bready = 1;
      @(posedge clk);
      @(negedge clk);
      c32_awvalid = 0;
      @(posedge clk);
      @(negedge clk);
      c32_wvalid = 0;
      while (!c32_bvalid) @(posedge clk);
      @(posedge clk);
      @(negedge clk);
      c32_bready = 0;
    end
  endtask

  task axi32_rd;
    input [31:0] a;
    output [31:0] d;
    begin
      @(negedge clk);
      c32_arvalid = 1;
      c32_araddr = a;
      c32_arid = 1'b0;
      c32_arlen = 8'd0;
      c32_arsize = 3'b010;
      c32_arburst = 2'b01;
      c32_rready = 1;
      @(posedge clk);
      @(negedge clk);
      c32_arvalid = 0;
      while (!c32_rvalid) @(posedge clk);
      d = c32_rdata;
      @(posedge clk);
      @(negedge clk);
      c32_rready = 0;
    end
  endtask

  //================ run helpers ================
  task run64;
    input [31:0] src;
    input [31:0] dst;
    input [31:0] len;
    input [31:0] ctrl;
    input integer nb;      //expected number of write bursts (= B responses)
    begin
      axi64_wr(DB + 32'h100, src);
      axi64_wr(DB + 32'h104, dst);
      axi64_wr(DB + 32'h108, len);
      m64_arb = 0; m64_rbeat = 0; m64_awb = 0; m64_wbeat = 0; m64_bb = 0;
      m64_both = 0; m64_ronly = 0; m64_wonly = 0; m64_idle = 0;
      m64_sboth = 0; m64_sronly = 0; m64_swonly = 0; m64_sidle = 0;
      m64_expect = nb; m64_t0 = -1; m64_t1 = -1; m64_meas = 1'b1;
      axi64_wr(DB + 32'h10C, ctrl);
      p = 0;
      while (m64_meas && (p < 100000)) begin @(negedge clk); p = p + 1; end
      if (m64_meas) begin
        errs = errs + 1;
        $display("  [TIMEOUT] 64b: arb=%0d bb=%0d rbeat=%0d wbeat=%0d", m64_arb, m64_bb, m64_rbeat, m64_wbeat);
      end
      stv = 32'h0; p = 0;
      while (p < 400) begin
        axi64_rd(DB + 32'h110, stv);
        if (stv[0] | stv[2]) p = 400;
        else p = p + 1;
      end
      if (!stv[0]) begin errs = errs + 1; $display("  [TIMEOUT] 64b done, st=%h", stv); end
      if (stv[2])  begin errs = errs + 1; $display("  [UNEXPECTED ERR] 64b st=%h", stv); end
    end
  endtask

  task run32;
    input [31:0] src;
    input [31:0] dst;
    input [31:0] len;
    input [31:0] ctrl;
    input integer nb;
    begin
      axi32_wr(DB + 32'h100, src);
      axi32_wr(DB + 32'h104, dst);
      axi32_wr(DB + 32'h108, len);
      m32_arb = 0; m32_rbeat = 0; m32_awb = 0; m32_wbeat = 0; m32_bb = 0;
      m32_expect = nb; m32_t0 = -1; m32_t1 = -1; m32_meas = 1'b1;
      axi32_wr(DB + 32'h10C, ctrl);
      p = 0;
      while (m32_meas && (p < 100000)) begin @(negedge clk); p = p + 1; end
      if (m32_meas) begin
        errs = errs + 1;
        $display("  [TIMEOUT] 32b: arb=%0d bb=%0d rbeat=%0d wbeat=%0d", m32_arb, m32_bb, m32_rbeat, m32_wbeat);
      end
      stv = 32'h0; p = 0;
      while (p < 400) begin
        axi32_rd(DB + 32'h110, stv);
        if (stv[0] | stv[2]) p = 400;
        else p = p + 1;
      end
      if (!stv[0]) begin errs = errs + 1; $display("  [TIMEOUT] 32b done, st=%h", stv); end
      if (stv[2])  begin errs = errs + 1; $display("  [UNEXPECTED ERR] 32b st=%h", stv); end
    end
  endtask

  task chk64;
    input [31:0] sbase;
    input [31:0] dbase;
    input integer n;
    begin
      for (j = 0; j < n; j = j + 1) begin
        if (sram64_inst0.mem[(dbase >> 3) + j] !== sram64_inst0.mem[(sbase >> 3) + j]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH64] word %0d: %h vs %h", j,
                     sram64_inst0.mem[(dbase >> 3) + j], sram64_inst0.mem[(sbase >> 3) + j]);
        end
      end
    end
  endtask

  task chk32;
    input [31:0] sbase;
    input [31:0] dbase;
    input integer n;
    begin
      for (j = 0; j < n; j = j + 1) begin
        if (sram32_inst0.mem[(dbase >> 2) + j] !== sram32_inst0.mem[(sbase >> 2) + j]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH32] word %0d: %h vs %h", j,
                     sram32_inst0.mem[(dbase >> 2) + j], sram32_inst0.mem[(sbase >> 2) + j]);
        end
      end
    end
  endtask

  //================ main ================
  initial begin
    c64_awvalid = 0; c64_awaddr = 0; c64_awid = 0; c64_awlen = 0; c64_awsize = 3'b010; c64_awburst = 2'b01;
    c64_wvalid = 0; c64_wdata = 0; c64_wstrb = 4'hF; c64_wlast = 1'b1; c64_bready = 0;
    c64_arvalid = 0; c64_araddr = 0; c64_arid = 0; c64_arlen = 0; c64_arsize = 3'b010; c64_arburst = 2'b01; c64_rready = 0;
    c32_awvalid = 0; c32_awaddr = 0; c32_awid = 0; c32_awlen = 0; c32_awsize = 3'b010; c32_awburst = 2'b01;
    c32_wvalid = 0; c32_wdata = 0; c32_wstrb = 4'hF; c32_wlast = 1'b1; c32_bready = 0;
    c32_arvalid = 0; c32_araddr = 0; c32_arid = 0; c32_arlen = 0; c32_arsize = 3'b010; c32_arburst = 2'b01; c32_rready = 0;
    m64_meas = 0; m32_meas = 0; dbg = 0; dbg_vd = 8'hFF; dbg_n = 0;
    m64_t0 = -1; m64_t1 = -1; m32_t0 = -1; m32_t1 = -1;
    m64_both = 0; m64_ronly = 0; m64_wonly = 0; m64_idle = 0;
    m64_sboth = 0; m64_sronly = 0; m64_swonly = 0; m64_sidle = 0;
    errs = 0;

    #150;
    for (i = 0; i < 8192; i = i + 1)
      sram64_inst0.mem[i] = {32'hDEAD_0000 + i * 2 + 1, 32'h1234_0000 + i * 2};
    for (i = 0; i < 16384; i = i + 1)
      sram32_inst0.mem[i] = 32'h5000_0000 + i;

    $display("==== DMA BW TB START (clk=130MHz, 16KB SRAM->SRAM copy) ====");

    axi64_rd(DB, stv);
    if (stv !== 32'h0001_0006) begin errs = errs + 1; $display("  [FAIL] dma64 VER = %h", stv); end
    else $display("  dma64 VER OK");
    axi32_rd(DB, stv);
    if (stv !== 32'h0001_0006) begin errs = errs + 1; $display("  [FAIL] dma32 VER = %h", stv); end
    else $display("  dma32 VER OK");

    //---- A1: 64b long burst ----
    $display("[A1] 64b long-burst (256 beats), 16KB ...");
    dbg = 1'b1;
    run64(32'h0000_0000, 32'h0000_8000, LN, CTRL_LONG, 8);
    dbg = 1'b0;
    m64_l = m64_t1 - m64_t0 + 1;
    if (m64_rbeat != LN/8) begin errs = errs + 1; $display("  [BAD] rbeat=%0d", m64_rbeat); end
    if (m64_wbeat != LN/8) begin errs = errs + 1; $display("  [BAD] wbeat=%0d", m64_wbeat); end
    if (m64_arb != 8)      begin errs = errs + 1; $display("  [BAD] ar bursts=%0d", m64_arb); end
    if (m64_bb != 8)       begin errs = errs + 1; $display("  [BAD] b resp=%0d", m64_bb); end
    bp100 = (LN * 100) / m64_l;
    gbm   = (LN * 130) / m64_l;
    $display("  cyc=%0d  %0d.%02d B/cyc  %0d.%03d GB/s@130M  eff=%0d%% (ideal=%0d)",
             m64_l, bp100 / 100, bp100 % 100, gbm / 1000, gbm % 1000, (LN/8*100)/m64_l, LN/8);
    $display("  master: both=%0d ronly=%0d wonly=%0d idle=%0d | sram: both=%0d ronly=%0d wonly=%0d idle=%0d",
             m64_both, m64_ronly, m64_wonly, m64_idle, m64_sboth, m64_sronly, m64_swonly, m64_sidle);

    //---- A2: 64b 8-beat bursts ----
    $display("[A2] 64b burst-8, 16KB ...");
    run64(32'h0000_0000, 32'h0000_8000, LN, CTRL_RUN, 256);
    m64_b8 = m64_t1 - m64_t0 + 1;
    if (m64_rbeat != LN/8) begin errs = errs + 1; $display("  [BAD] rbeat=%0d", m64_rbeat); end
    if (m64_bb != 256)     begin errs = errs + 1; $display("  [BAD] b resp=%0d", m64_bb); end
    bp100 = (LN * 100) / m64_b8;
    gbm   = (LN * 130) / m64_b8;
    $display("  cyc=%0d  %0d.%02d B/cyc  %0d.%03d GB/s@130M  eff=%0d%%",
             m64_b8, bp100 / 100, bp100 % 100, gbm / 1000, gbm % 1000, (LN/8*100)/m64_b8);

    //---- B1: 32b long burst ----
    $display("[B1] 32b long-burst (256 beats), 16KB ...");
    run32(32'h0000_0000, 32'h0000_8000, LN, CTRL_LONG, 16);
    m32_l = m32_t1 - m32_t0 + 1;
    if (m32_rbeat != LN/4) begin errs = errs + 1; $display("  [BAD] rbeat=%0d", m32_rbeat); end
    if (m32_wbeat != LN/4) begin errs = errs + 1; $display("  [BAD] wbeat=%0d", m32_wbeat); end
    if (m32_arb != 16)     begin errs = errs + 1; $display("  [BAD] ar bursts=%0d", m32_arb); end
    if (m32_bb != 16)      begin errs = errs + 1; $display("  [BAD] b resp=%0d", m32_bb); end
    bp100 = (LN * 100) / m32_l;
    gbm   = (LN * 130) / m32_l;
    $display("  cyc=%0d  %0d.%02d B/cyc  %0d.%03d GB/s@130M  eff=%0d%% (ideal=%0d)",
             m32_l, bp100 / 100, bp100 % 100, gbm / 1000, gbm % 1000, (LN/4*100)/m32_l, LN/4);

    //---- B2: 32b 8-beat bursts ----
    $display("[B2] 32b burst-8, 16KB ...");
    run32(32'h0000_0000, 32'h0000_8000, LN, CTRL_RUN, 512);
    m32_b8 = m32_t1 - m32_t0 + 1;
    if (m32_rbeat != LN/4) begin errs = errs + 1; $display("  [BAD] rbeat=%0d", m32_rbeat); end
    if (m32_bb != 512)     begin errs = errs + 1; $display("  [BAD] b resp=%0d", m32_bb); end
    bp100 = (LN * 100) / m32_b8;
    gbm   = (LN * 130) / m32_b8;
    $display("  cyc=%0d  %0d.%02d B/cyc  %0d.%03d GB/s@130M  eff=%0d%%",
             m32_b8, bp100 / 100, bp100 % 100, gbm / 1000, gbm % 1000, (LN/4*100)/m32_b8);

    //---- data check ----
    chk64(32'h0000_0000, 32'h0000_8000, LN/8);
    chk32(32'h0000_0000, 32'h0000_8000, LN/4);
    if (errs == 0) $display("  data copy verified (64b: %0d words, 32b: %0d words)", LN/8, LN/4);

    //---- summary ----
    $display("==== SUMMARY ====");
    $display("  long-burst : 64b=%0d cyc, 32b=%0d cyc, speedup=%0d.%02dx", m64_l, m32_l,
             m32_l / m64_l, ((m32_l * 100) / m64_l) % 100);
    $display("  burst-8    : 64b=%0d cyc, 32b=%0d cyc, speedup=%0d.%02dx", m64_b8, m32_b8,
             m32_b8 / m64_b8, ((m32_b8 * 100) / m64_b8) % 100);

    if (errs == 0) $display("==== DMA BW TB: ALL PASS ====");
    else           $display("==== DMA BW TB: FAIL, errs=%0d ====", errs);
    $finish;
  end

  initial begin
    #10_000_000;
    $display("==== DMA BW TB: GLOBAL TIMEOUT ====");
    $finish;
  end

endmodule
