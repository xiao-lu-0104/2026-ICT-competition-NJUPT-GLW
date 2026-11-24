`timescale 1ns/1ps

module tb_crossbar;

  reg clk;
  reg reset_n;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  //s0 master = bridge
  reg s0_awvalid;
  wire s0_awready;
  reg [31:0]s0_awaddr;
  reg s0_awid;
  reg [7:0]s0_awlen;
  reg [2:0]s0_awsize;
  reg [1:0]s0_awburst;
  reg [31:0]s0_wdata;
  reg [3:0]s0_wstrb;
  reg s0_wlast;
  reg s0_wvalid;
  wire s0_wready;
  wire s0_bid;
  wire [1:0]s0_bresp;
  wire s0_bvalid;
  reg s0_bready;
  reg s0_arvalid;
  wire s0_arready;
  reg [31:0]s0_araddr;
  reg s0_arid;
  reg [7:0]s0_arlen;
  reg [2:0]s0_arsize;
  reg [1:0]s0_arburst;
  wire s0_rid;
  wire [31:0]s0_rdata;
  wire [1:0]s0_rresp;
  wire s0_rlast;
  wire s0_rvalid;
  reg s0_rready;

  //s1 master = dma
  reg s1_awvalid;
  wire s1_awready;
  reg [31:0]s1_awaddr;
  reg s1_awid;
  reg [7:0]s1_awlen;
  reg [2:0]s1_awsize;
  reg [1:0]s1_awburst;
  reg [31:0]s1_wdata;
  reg [3:0]s1_wstrb;
  reg s1_wlast;
  reg s1_wvalid;
  wire s1_wready;
  wire s1_bid;
  wire [1:0]s1_bresp;
  wire s1_bvalid;
  reg s1_bready;
  reg s1_arvalid;
  wire s1_arready;
  reg [31:0]s1_araddr;
  reg s1_arid;
  reg [7:0]s1_arlen;
  reg [2:0]s1_arsize;
  reg [1:0]s1_arburst;
  wire s1_rid;
  wire [31:0]s1_rdata;
  wire [1:0]s1_rresp;
  wire s1_rlast;
  wire s1_rvalid;
  reg s1_rready;

  //m0 sram port
  wire [31:0]m0_awaddr, m0_wdata, m0_araddr, m0_rdata;
  wire [7:0]m0_awlen, m0_arlen;
  wire [2:0]m0_awsize, m0_arsize;
  wire [1:0]m0_awburst, m0_arburst, m0_bresp, m0_rresp;
  wire [3:0]m0_wstrb;
  wire m0_awid, m0_awvalid, m0_awready, m0_wlast, m0_wvalid, m0_wready;
  wire m0_bid, m0_bvalid, m0_bready;
  wire m0_arid, m0_arvalid, m0_arready;
  wire m0_rid, m0_rlast, m0_rvalid, m0_rready;

  //m1 fir port
  wire [31:0]m1_awaddr, m1_wdata, m1_araddr, m1_rdata;
  wire [7:0]m1_awlen, m1_arlen;
  wire [2:0]m1_awsize, m1_arsize;
  wire [1:0]m1_awburst, m1_arburst, m1_bresp, m1_rresp;
  wire [3:0]m1_wstrb;
  wire m1_awid, m1_awvalid, m1_awready, m1_wlast, m1_wvalid, m1_wready;
  wire m1_bid, m1_bvalid, m1_bready;
  wire m1_arid, m1_arvalid, m1_arready;
  wire m1_rid, m1_rlast, m1_rvalid, m1_rready;

  //m2 dma port
  wire [31:0]m2_awaddr, m2_wdata, m2_araddr, m2_rdata;
  wire [7:0]m2_awlen, m2_arlen;
  wire [2:0]m2_awsize, m2_arsize;
  wire [1:0]m2_awburst, m2_arburst, m2_bresp, m2_rresp;
  wire [3:0]m2_wstrb;
  wire m2_awid, m2_awvalid, m2_awready, m2_wlast, m2_wvalid, m2_wready;
  wire m2_bid, m2_bvalid, m2_bready;
  wire m2_arid, m2_arvalid, m2_arready;
  wire m2_rid, m2_rlast, m2_rvalid, m2_rready;

  //m3 default port
  wire [31:0]m3_awaddr, m3_wdata, m3_araddr, m3_rdata;
  wire [7:0]m3_awlen, m3_arlen;
  wire [2:0]m3_awsize, m3_arsize;
  wire [1:0]m3_awburst, m3_arburst, m3_bresp, m3_rresp;
  wire [3:0]m3_wstrb;
  wire m3_awid, m3_awvalid, m3_awready, m3_wlast, m3_wvalid, m3_wready;
  wire m3_bid, m3_bvalid, m3_bready;
  wire m3_arid, m3_arvalid, m3_arready;
  wire m3_rid, m3_rlast, m3_rvalid, m3_rready;

  time s0_aw_t, s0_b_t, s0_ar_t, s0_r_t;
  time s1_aw_t, s1_b_t, s1_ar_t, s1_r_t;
  reg s0_bid_r, s0_rid_r;
  reg s1_bid_r, s1_rid_r;
  reg [1:0]s0_bresp_r, s0_rresp_r;
  reg [1:0]s1_bresp_r, s1_rresp_r;
  reg [31:0]rbuf0 [0:15];
  reg [31:0]rbuf1 [0:15];
  integer done0, done1;

  axi_crossbar #(
    .P_IDW(1)
  ) dut (
    .clk(clk),
    .reset_n(reset_n),
    .s0_awid(s0_awid),
    .s0_awaddr(s0_awaddr),
    .s0_awlen(s0_awlen),
    .s0_awsize(s0_awsize),
    .s0_awburst(s0_awburst),
    .s0_awvalid(s0_awvalid),
    .s0_awready(s0_awready),
    .s0_wdata(s0_wdata),
    .s0_wstrb(s0_wstrb),
    .s0_wlast(s0_wlast),
    .s0_wvalid(s0_wvalid),
    .s0_wready(s0_wready),
    .s0_bid(s0_bid),
    .s0_bresp(s0_bresp),
    .s0_bvalid(s0_bvalid),
    .s0_bready(s0_bready),
    .s0_arid(s0_arid),
    .s0_araddr(s0_araddr),
    .s0_arlen(s0_arlen),
    .s0_arsize(s0_arsize),
    .s0_arburst(s0_arburst),
    .s0_arvalid(s0_arvalid),
    .s0_arready(s0_arready),
    .s0_rid(s0_rid),
    .s0_rdata(s0_rdata),
    .s0_rresp(s0_rresp),
    .s0_rlast(s0_rlast),
    .s0_rvalid(s0_rvalid),
    .s0_rready(s0_rready),
    .s1_awid(s1_awid),
    .s1_awaddr(s1_awaddr),
    .s1_awlen(s1_awlen),
    .s1_awsize(s1_awsize),
    .s1_awburst(s1_awburst),
    .s1_awvalid(s1_awvalid),
    .s1_awready(s1_awready),
    .s1_wdata(s1_wdata),
    .s1_wstrb(s1_wstrb),
    .s1_wlast(s1_wlast),
    .s1_wvalid(s1_wvalid),
    .s1_wready(s1_wready),
    .s1_bid(s1_bid),
    .s1_bresp(s1_bresp),
    .s1_bvalid(s1_bvalid),
    .s1_bready(s1_bready),
    .s1_arid(s1_arid),
    .s1_araddr(s1_araddr),
    .s1_arlen(s1_arlen),
    .s1_arsize(s1_arsize),
    .s1_arburst(s1_arburst),
    .s1_arvalid(s1_arvalid),
    .s1_arready(s1_arready),
    .s1_rid(s1_rid),
    .s1_rdata(s1_rdata),
    .s1_rresp(s1_rresp),
    .s1_rlast(s1_rlast),
    .s1_rvalid(s1_rvalid),
    .s1_rready(s1_rready),
    .m0_awid(m0_awid),
    .m0_awaddr(m0_awaddr),
    .m0_awlen(m0_awlen),
    .m0_awsize(m0_awsize),
    .m0_awburst(m0_awburst),
    .m0_awvalid(m0_awvalid),
    .m0_awready(m0_awready),
    .m0_wdata(m0_wdata),
    .m0_wstrb(m0_wstrb),
    .m0_wlast(m0_wlast),
    .m0_wvalid(m0_wvalid),
    .m0_wready(m0_wready),
    .m0_bid(m0_bid),
    .m0_bresp(m0_bresp),
    .m0_bvalid(m0_bvalid),
    .m0_bready(m0_bready),
    .m0_arid(m0_arid),
    .m0_araddr(m0_araddr),
    .m0_arlen(m0_arlen),
    .m0_arsize(m0_arsize),
    .m0_arburst(m0_arburst),
    .m0_arvalid(m0_arvalid),
    .m0_arready(m0_arready),
    .m0_rid(m0_rid),
    .m0_rdata(m0_rdata),
    .m0_rresp(m0_rresp),
    .m0_rlast(m0_rlast),
    .m0_rvalid(m0_rvalid),
    .m0_rready(m0_rready),
    .m1_awid(m1_awid),
    .m1_awaddr(m1_awaddr),
    .m1_awlen(m1_awlen),
    .m1_awsize(m1_awsize),
    .m1_awburst(m1_awburst),
    .m1_awvalid(m1_awvalid),
    .m1_awready(m1_awready),
    .m1_wdata(m1_wdata),
    .m1_wstrb(m1_wstrb),
    .m1_wlast(m1_wlast),
    .m1_wvalid(m1_wvalid),
    .m1_wready(m1_wready),
    .m1_bid(m1_bid),
    .m1_bresp(m1_bresp),
    .m1_bvalid(m1_bvalid),
    .m1_bready(m1_bready),
    .m1_arid(m1_arid),
    .m1_araddr(m1_araddr),
    .m1_arlen(m1_arlen),
    .m1_arsize(m1_arsize),
    .m1_arburst(m1_arburst),
    .m1_arvalid(m1_arvalid),
    .m1_arready(m1_arready),
    .m1_rid(m1_rid),
    .m1_rdata(m1_rdata),
    .m1_rresp(m1_rresp),
    .m1_rlast(m1_rlast),
    .m1_rvalid(m1_rvalid),
    .m1_rready(m1_rready),
    .m2_awid(m2_awid),
    .m2_awaddr(m2_awaddr),
    .m2_awlen(m2_awlen),
    .m2_awsize(m2_awsize),
    .m2_awburst(m2_awburst),
    .m2_awvalid(m2_awvalid),
    .m2_awready(m2_awready),
    .m2_wdata(m2_wdata),
    .m2_wstrb(m2_wstrb),
    .m2_wlast(m2_wlast),
    .m2_wvalid(m2_wvalid),
    .m2_wready(m2_wready),
    .m2_bid(m2_bid),
    .m2_bresp(m2_bresp),
    .m2_bvalid(m2_bvalid),
    .m2_bready(m2_bready),
    .m2_arid(m2_arid),
    .m2_araddr(m2_araddr),
    .m2_arlen(m2_arlen),
    .m2_arsize(m2_arsize),
    .m2_arburst(m2_arburst),
    .m2_arvalid(m2_arvalid),
    .m2_arready(m2_arready),
    .m2_rid(m2_rid),
    .m2_rdata(m2_rdata),
    .m2_rresp(m2_rresp),
    .m2_rlast(m2_rlast),
    .m2_rvalid(m2_rvalid),
    .m2_rready(m2_rready),
    .m3_awid(m3_awid),
    .m3_awaddr(m3_awaddr),
    .m3_awlen(m3_awlen),
    .m3_awsize(m3_awsize),
    .m3_awburst(m3_awburst),
    .m3_awvalid(m3_awvalid),
    .m3_awready(m3_awready),
    .m3_wdata(m3_wdata),
    .m3_wstrb(m3_wstrb),
    .m3_wlast(m3_wlast),
    .m3_wvalid(m3_wvalid),
    .m3_wready(m3_wready),
    .m3_bid(m3_bid),
    .m3_bresp(m3_bresp),
    .m3_bvalid(m3_bvalid),
    .m3_bready(m3_bready),
    .m3_arid(m3_arid),
    .m3_araddr(m3_araddr),
    .m3_arlen(m3_arlen),
    .m3_arsize(m3_arsize),
    .m3_arburst(m3_arburst),
    .m3_arvalid(m3_arvalid),
    .m3_arready(m3_arready),
    .m3_rid(m3_rid),
    .m3_rdata(m3_rdata),
    .m3_rresp(m3_rresp),
    .m3_rlast(m3_rlast),
    .m3_rvalid(m3_rvalid),
    .m3_rready(m3_rready)
  );

  axi_ram #(
    .P_IDW(1),
    .P_SIZE(16384)
  ) sl_ram (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m0_awid),
    .s_awaddr(m0_awaddr),
    .s_awlen(m0_awlen),
    .s_awsize(m0_awsize),
    .s_awburst(m0_awburst),
    .s_awvalid(m0_awvalid),
    .s_awready(m0_awready),
    .s_wdata(m0_wdata),
    .s_wstrb(m0_wstrb),
    .s_wlast(m0_wlast),
    .s_wvalid(m0_wvalid),
    .s_wready(m0_wready),
    .s_bid(m0_bid),
    .s_bresp(m0_bresp),
    .s_bvalid(m0_bvalid),
    .s_bready(m0_bready),
    .s_arid(m0_arid),
    .s_araddr(m0_araddr),
    .s_arlen(m0_arlen),
    .s_arsize(m0_arsize),
    .s_arburst(m0_arburst),
    .s_arvalid(m0_arvalid),
    .s_arready(m0_arready),
    .s_rid(m0_rid),
    .s_rdata(m0_rdata),
    .s_rresp(m0_rresp),
    .s_rlast(m0_rlast),
    .s_rvalid(m0_rvalid),
    .s_rready(m0_rready)
  );

  ax_stub #(
    .P_B_DLY(4),
    .P_R_DLY(2)
  ) sl_fir (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m1_awid),
    .s_awaddr(m1_awaddr),
    .s_awlen(m1_awlen),
    .s_awsize(m1_awsize),
    .s_awburst(m1_awburst),
    .s_awvalid(m1_awvalid),
    .s_awready(m1_awready),
    .s_wdata(m1_wdata),
    .s_wstrb(m1_wstrb),
    .s_wlast(m1_wlast),
    .s_wvalid(m1_wvalid),
    .s_wready(m1_wready),
    .s_bid(m1_bid),
    .s_bresp(m1_bresp),
    .s_bvalid(m1_bvalid),
    .s_bready(m1_bready),
    .s_arid(m1_arid),
    .s_araddr(m1_araddr),
    .s_arlen(m1_arlen),
    .s_arsize(m1_arsize),
    .s_arburst(m1_arburst),
    .s_arvalid(m1_arvalid),
    .s_arready(m1_arready),
    .s_rid(m1_rid),
    .s_rdata(m1_rdata),
    .s_rresp(m1_rresp),
    .s_rlast(m1_rlast),
    .s_rvalid(m1_rvalid),
    .s_rready(m1_rready)
  );

  ax_stub #(
    .P_B_DLY(0),
    .P_R_DLY(0)
  ) sl_dma (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m2_awid),
    .s_awaddr(m2_awaddr),
    .s_awlen(m2_awlen),
    .s_awsize(m2_awsize),
    .s_awburst(m2_awburst),
    .s_awvalid(m2_awvalid),
    .s_awready(m2_awready),
    .s_wdata(m2_wdata),
    .s_wstrb(m2_wstrb),
    .s_wlast(m2_wlast),
    .s_wvalid(m2_wvalid),
    .s_wready(m2_wready),
    .s_bid(m2_bid),
    .s_bresp(m2_bresp),
    .s_bvalid(m2_bvalid),
    .s_bready(m2_bready),
    .s_arid(m2_arid),
    .s_araddr(m2_araddr),
    .s_arlen(m2_arlen),
    .s_arsize(m2_arsize),
    .s_arburst(m2_arburst),
    .s_arvalid(m2_arvalid),
    .s_arready(m2_arready),
    .s_rid(m2_rid),
    .s_rdata(m2_rdata),
    .s_rresp(m2_rresp),
    .s_rlast(m2_rlast),
    .s_rvalid(m2_rvalid),
    .s_rready(m2_rready)
  );

  ax_stub #(
    .P_ERR(1)
  ) sl_def (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m3_awid),
    .s_awaddr(m3_awaddr),
    .s_awlen(m3_awlen),
    .s_awsize(m3_awsize),
    .s_awburst(m3_awburst),
    .s_awvalid(m3_awvalid),
    .s_awready(m3_awready),
    .s_wdata(m3_wdata),
    .s_wstrb(m3_wstrb),
    .s_wlast(m3_wlast),
    .s_wvalid(m3_wvalid),
    .s_wready(m3_wready),
    .s_bid(m3_bid),
    .s_bresp(m3_bresp),
    .s_bvalid(m3_bvalid),
    .s_bready(m3_bready),
    .s_arid(m3_arid),
    .s_araddr(m3_araddr),
    .s_arlen(m3_arlen),
    .s_arsize(m3_arsize),
    .s_arburst(m3_arburst),
    .s_arvalid(m3_arvalid),
    .s_arready(m3_arready),
    .s_rid(m3_rid),
    .s_rdata(m3_rdata),
    .s_rresp(m3_rresp),
    .s_rlast(m3_rlast),
    .s_rvalid(m3_rvalid),
    .s_rready(m3_rready)
  );

  task w0;
    input [31:0]a;
    input [7:0]len;
    input [31:0]d0;
    integer i;
    begin
      @(negedge clk);
      s0_awid = 1'b0;
      s0_awaddr = a;
      s0_awlen = len;
      s0_awsize = 3'b010;
      s0_awburst = 2'b01;
      s0_awvalid = 1;
      @(posedge clk);
      while (!s0_awready) @(posedge clk);
      s0_aw_t = $time;
      @(negedge clk);
      s0_awvalid = 0;
      for (i = 0; i <= len; i = i + 1) begin
        s0_wdata = d0 + i;
        s0_wstrb = 4'hF;
        s0_wlast = (i == len);
        s0_wvalid = 1;
        @(posedge clk);
        while (!s0_wready) @(posedge clk);
        @(negedge clk);
      end
      s0_wvalid = 0;
      s0_bready = 1;
      @(posedge clk);
      while (!s0_bvalid) @(posedge clk);
      s0_bid_r = s0_bid;
      s0_bresp_r = s0_bresp;
      s0_b_t = $time;
      @(negedge clk);
      s0_bready = 0;
    end
  endtask

  task w1;
    input [31:0]a;
    input [7:0]len;
    input [31:0]d0;
    integer i;
    begin
      @(negedge clk);
      s1_awid = 1'b1;
      s1_awaddr = a;
      s1_awlen = len;
      s1_awsize = 3'b010;
      s1_awburst = 2'b01;
      s1_awvalid = 1;
      @(posedge clk);
      while (!s1_awready) @(posedge clk);
      s1_aw_t = $time;
      @(negedge clk);
      s1_awvalid = 0;
      for (i = 0; i <= len; i = i + 1) begin
        s1_wdata = d0 + i;
        s1_wstrb = 4'hF;
        s1_wlast = (i == len);
        s1_wvalid = 1;
        @(posedge clk);
        while (!s1_wready) @(posedge clk);
        @(negedge clk);
      end
      s1_wvalid = 0;
      s1_bready = 1;
      @(posedge clk);
      while (!s1_bvalid) @(posedge clk);
      s1_bid_r = s1_bid;
      s1_bresp_r = s1_bresp;
      s1_b_t = $time;
      @(negedge clk);
      s1_bready = 0;
    end
  endtask

  task r0;
    input [31:0]a;
    input [7:0]len;
    integer n;
    begin
      @(negedge clk);
      s0_arid = 1'b0;
      s0_araddr = a;
      s0_arlen = len;
      s0_arsize = 3'b010;
      s0_arburst = 2'b01;
      s0_arvalid = 1;
      @(posedge clk);
      while (!s0_arready) @(posedge clk);
      s0_ar_t = $time;
      @(negedge clk);
      s0_arvalid = 0;
      s0_rready = 1;
      n = 0;
      done0 = 0;
      while (!done0) begin
        @(posedge clk);
        if (s0_rvalid && s0_rready) begin
          rbuf0[n] = s0_rdata;
          if (n == 0) begin
            s0_rid_r = s0_rid;
            s0_rresp_r = s0_rresp;
          end
          n = n + 1;
          if (s0_rlast) done0 = 1;
        end
      end
      @(negedge clk);
      s0_rready = 0;
    end
  endtask

  task r1;
    input [31:0]a;
    input [7:0]len;
    integer n;
    begin
      @(negedge clk);
      s1_arid = 1'b1;
      s1_araddr = a;
      s1_arlen = len;
      s1_arsize = 3'b010;
      s1_arburst = 2'b01;
      s1_arvalid = 1;
      @(posedge clk);
      while (!s1_arready) @(posedge clk);
      s1_ar_t = $time;
      @(negedge clk);
      s1_arvalid = 0;
      s1_rready = 1;
      n = 0;
      done1 = 0;
      while (!done1) begin
        @(posedge clk);
        if (s1_rvalid && s1_rready) begin
          rbuf1[n] = s1_rdata;
          if (n == 0) begin
            s1_rid_r = s1_rid;
            s1_rresp_r = s1_rresp;
          end
          n = n + 1;
          if (s1_rlast) done1 = 1;
        end
      end
      @(negedge clk);
      s1_rready = 0;
    end
  endtask

  integer i;

  initial begin
    s0_awvalid = 0;
    s0_awaddr = 0;
    s0_awid = 0;
    s0_awlen = 0;
    s0_awsize = 3'b010;
    s0_awburst = 2'b01;
    s0_wvalid = 0;
    s0_wdata = 0;
    s0_wstrb = 4'hF;
    s0_wlast = 1'b1;
    s0_bready = 0;
    s0_arvalid = 0;
    s0_araddr = 0;
    s0_arid = 0;
    s0_arlen = 0;
    s0_arsize = 3'b010;
    s0_arburst = 2'b01;
    s0_rready = 0;
    s1_awvalid = 0;
    s1_awaddr = 0;
    s1_awid = 0;
    s1_awlen = 0;
    s1_awsize = 3'b010;
    s1_awburst = 2'b01;
    s1_wvalid = 0;
    s1_wdata = 0;
    s1_wstrb = 4'hF;
    s1_wlast = 1'b1;
    s1_bready = 0;
    s1_arvalid = 0;
    s1_araddr = 0;
    s1_arid = 0;
    s1_arlen = 0;
    s1_arsize = 3'b010;
    s1_arburst = 2'b01;
    s1_rready = 0;
    errs = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $display("==== CROSSBAR TB START ====");

    //case1 both masters write different slaves, then id echo checks
    fork
      w0(32'h0000_0100, 8'd3, 32'hA0);
      w1(32'h4000_0100, 8'd3, 32'hB0);
    join
    if (s0_bid_r !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c1 sram bid=%b", s0_bid_r);
    end
    if (s1_bid_r !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c1 fir bid=%b", s1_bid_r);
    end
    w1(32'h0000_0200, 8'd0, 32'hDEAD);
    if (s1_bid_r !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c1 sram bid echo=%b", s1_bid_r);
    end
    r1(32'h0000_0200, 8'd0);
    if (rbuf1[0] !== 32'hDEAD || s1_rid_r !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c1 sram rd=%h rid=%b", rbuf1[0], s1_rid_r);
    end
    r0(32'h0000_0100, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf0[i] !== (32'hA0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c1 sram rd[%0d]=%h", i, rbuf0[i]);
      end
    r1(32'h4000_0100, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf1[i] !== (32'hB0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c1 fir rd[%0d]=%h", i, rbuf1[i]);
      end
    if (sl_fir.aw_a !== 32'h4000_0100) begin
      errs = errs + 1;
      $display("  [FAIL] c1 fir aw=%h", sl_fir.aw_a);
    end
    if (sl_dma.aw_t !== 0) begin
      errs = errs + 1;
      $display("  [FAIL] c1 dma port hit");
    end
    if (sl_def.ar_t !== 0) begin
      errs = errs + 1;
      $display("  [FAIL] c1 default port hit");
    end

    //case2 same-slave write conflict, rr=0 -> s1 first
    fork
      w0(32'h4000_0010, 8'd3, 32'hC0);
      w1(32'h4000_0020, 8'd3, 32'hD0);
    join
    if (sl_fir.prev_aw_a !== 32'h4000_0020 || sl_fir.aw_a !== 32'h4000_0010) begin
      errs = errs + 1;
      $display("  [FAIL] c2 aw order %h,%h", sl_fir.prev_aw_a, sl_fir.aw_a);
    end
    if (!(s0_aw_t > s1_b_t)) begin
      errs = errs + 1;
      $display("  [FAIL] c2 lock s0_aw_t=%0t s1_b_t=%0t", s0_aw_t, s1_b_t);
    end
    r0(32'h4000_0010, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf0[i] !== (32'hC0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c2 wr0[%0d]=%h", i, rbuf0[i]);
      end
    r1(32'h4000_0020, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf1[i] !== (32'hD0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c2 wr1[%0d]=%h", i, rbuf1[i]);
      end

    //case3 rr flipped -> s0 first
    fork
      w0(32'h4000_0030, 8'd3, 32'hE0);
      w1(32'h4000_0040, 8'd3, 32'hF0);
    join
    if (sl_fir.prev_aw_a !== 32'h4000_0030 || sl_fir.aw_a !== 32'h4000_0040) begin
      errs = errs + 1;
      $display("  [FAIL] c3 aw order %h,%h", sl_fir.prev_aw_a, sl_fir.aw_a);
    end
    if (!(s1_aw_t > s0_b_t)) begin
      errs = errs + 1;
      $display("  [FAIL] c3 lock s1_aw_t=%0t s0_b_t=%0t", s1_aw_t, s0_b_t);
    end
    r0(32'h4000_0030, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf0[i] !== (32'hE0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c3 wr0[%0d]=%h", i, rbuf0[i]);
      end
    r1(32'h4000_0040, 8'd3);
    for (i = 0; i < 4; i = i + 1)
      if (rbuf1[i] !== (32'hF0 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c3 wr1[%0d]=%h", i, rbuf1[i]);
      end

    //case4 read conflict on same slave
    fork
      w0(32'h4000_0080, 8'd3, 32'h51);
      w1(32'h4000_0090, 8'd3, 32'h61);
    join
    fork
      r0(32'h4000_0080, 8'd3);
      r1(32'h4000_0090, 8'd3);
    join
    for (i = 0; i < 4; i = i + 1)
      if (rbuf0[i] !== (32'h51 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c4 rd0[%0d]=%h", i, rbuf0[i]);
      end
    for (i = 0; i < 4; i = i + 1)
      if (rbuf1[i] !== (32'h61 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c4 rd1[%0d]=%h", i, rbuf1[i]);
      end
    if (s0_rid_r !== 1'b0 || s1_rid_r !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rid %b %b", s0_rid_r, s1_rid_r);
    end
    if (!(s0_ar_t > s1_r_t)) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rd lock s0_ar_t=%0t s1_r_t=%0t", s0_ar_t, s1_r_t);
    end
    if (sl_fir.prev_ar_a !== 32'h4000_0090 || sl_fir.ar_a !== 32'h4000_0080) begin
      errs = errs + 1;
      $display("  [FAIL] c4 ar order %h,%h", sl_fir.prev_ar_a, sl_fir.ar_a);
    end

    //case5 read+write same slave concurrently
    fork
      r0(32'h4000_0080, 8'd3);
      w1(32'h4000_00B0, 8'd1, 32'h11);
    join
    for (i = 0; i < 4; i = i + 1)
      if (rbuf0[i] !== (32'h51 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c5 rd[%0d]=%h", i, rbuf0[i]);
      end
    r1(32'h4000_00B0, 8'd1);
    for (i = 0; i < 2; i = i + 1)
      if (rbuf1[i] !== (32'h11 + i)) begin
        errs = errs + 1;
        $display("  [FAIL] c5 wr[%0d]=%h", i, rbuf1[i]);
      end

    //case6a dma window vs fir window
    w0(32'h4000_1004, 8'd0, 32'h1234);
    if (sl_dma.aw_a !== 32'h4000_1004) begin
      errs = errs + 1;
      $display("  [FAIL] c6 dma aw=%h", sl_dma.aw_a);
    end
    if (sl_fir.aw_a !== 32'h4000_00B0) begin
      errs = errs + 1;
      $display("  [FAIL] c6 fir port hit %h", sl_fir.aw_a);
    end
    r0(32'h4000_1004, 8'd0);
    if (rbuf0[0] !== 32'h1234) begin
      errs = errs + 1;
      $display("  [FAIL] c6 dma rd=%h", rbuf0[0]);
    end

    //case6b default port error response
    r0(32'h5000_0000, 8'd0);
    if (s0_rresp_r !== 2'b11 || sl_def.ar_a !== 32'h5000_0000) begin
      errs = errs + 1;
      $display("  [FAIL] c6 decerr rresp=%b ar=%h", s0_rresp_r, sl_def.ar_a);
    end
    w0(32'h6000_0000, 8'd0, 32'h55);
    if (s0_bresp_r !== 2'b11 || sl_def.aw_a !== 32'h6000_0000) begin
      errs = errs + 1;
      $display("  [FAIL] c6 err bresp=%b aw=%h", s0_bresp_r, sl_def.aw_a);
    end

    // Flush a held response; synchronous owner state cannot change between clocks.
    w0(32'h90, 0, 32'h55aa_1234);
    @(negedge clk); s0_araddr = 32'h90; s0_arlen = 0;
    s0_arvalid = 1; s0_rready = 0;
    @(posedge clk); while (!s0_arready) @(posedge clk);
    @(negedge clk); s0_arvalid = 0;
    while (!s0_rvalid) @(negedge clk);
    #3; reset_n = 0;
    #1;
    if (dut.rd_owner[0] !== 2'd1) begin
      errs = errs + 1; $display("[FAIL] read owner changed asynchronously");
    end
    repeat (3) @(negedge clk);
    reset_n = 1;
    @(negedge clk);
    if (s0_rvalid || s1_rvalid || dut.rd_owner[0] !== 0) begin
      errs = errs + 1; $display("[FAIL] stale response after reset");
    end
    r1(32'h90, 0);
    if (rbuf1[0] !== 32'h55aa_1234) begin
      errs = errs + 1; $display("[FAIL] owner recovery after reset");
    end
    if (errs == 0) $display("==== CROSSBAR ALL PASS ====");
    else $display("==== %0d ERRORS ====", errs);
    $finish;
  end

  initial begin
    #1_000_000;
    $display("==== CROSSBAR WATCHDOG ====");
    $finish;
  end

endmodule

module ax_stub #(
  parameter   integer P_B_DLY = 0,
  parameter   integer P_R_DLY = 0,
  parameter   integer P_ERR   = 0
) (
  input   wire        clk,
  input   wire        reset_n,
  input   wire        s_awid,
  input   wire [31:0] s_awaddr,
  input   wire [7:0]  s_awlen,
  input   wire [2:0]  s_awsize,
  input   wire [1:0]  s_awburst,
  input   wire        s_awvalid,
  output  wire        s_awready,
  input   wire [31:0] s_wdata,
  input   wire [3:0]  s_wstrb,
  input   wire        s_wlast,
  input   wire        s_wvalid,
  output  wire        s_wready,
  output  wire        s_bid,
  output  wire [1:0]  s_bresp,
  output  wire        s_bvalid,
  input   wire        s_bready,
  input   wire        s_arid,
  input   wire [31:0] s_araddr,
  input   wire [7:0]  s_arlen,
  input   wire [2:0]  s_arsize,
  input   wire [1:0]  s_arburst,
  input   wire        s_arvalid,
  output  wire        s_arready,
  output  wire        s_rid,
  output  wire [31:0] s_rdata,
  output  wire [1:0]  s_rresp,
  output  wire        s_rlast,
  output  wire        s_rvalid,
  input   wire        s_rready
);

  reg [31:0]mem [0:255];
  integer j;

  initial begin
    for (j = 0; j < 256; j = j + 1) mem[j] = 32'h0;
  end

  //write
  reg [1:0]wst;
  reg [31:0]waddr;
  reg bid_r;
  integer bcnt;

  assign s_awready = (wst == 2'd0);
  assign s_wready = (wst == 2'd1);
  assign s_bid = bid_r;
  assign s_bresp = P_ERR ? 2'b11 : 2'b00;
  assign s_bvalid = (wst == 2'd3);

  reg [31:0]aw_a, prev_aw_a;
  time aw_t, prev_aw_t;
  time b_t, prev_b_t;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      wst <= 2'd0;
      waddr <= 32'h0;
      bid_r <= 1'b0;
      bcnt <= 0;
      aw_a <= 32'h0;
      prev_aw_a <= 32'h0;
      aw_t <= 0;
      prev_aw_t <= 0;
      b_t <= 0;
      prev_b_t <= 0;
    end else begin
      case (wst)
        2'd0: begin
          if (s_awvalid) begin
            waddr <= s_awaddr;
            bid_r <= s_awid;
            prev_aw_a <= aw_a;
            aw_a <= s_awaddr;
            prev_aw_t <= aw_t;
            aw_t <= $time;
            wst <= 2'd1;
          end
        end
        2'd1: begin
          if (s_wvalid) begin
            if (s_wstrb[0]) mem[waddr[9:2]][7:0] <= s_wdata[7:0];
            if (s_wstrb[1]) mem[waddr[9:2]][15:8] <= s_wdata[15:8];
            if (s_wstrb[2]) mem[waddr[9:2]][23:16] <= s_wdata[23:16];
            if (s_wstrb[3]) mem[waddr[9:2]][31:24] <= s_wdata[31:24];
            waddr <= waddr + 32'd4;
            if (s_wlast) begin
              bcnt <= P_B_DLY;
              wst <= 2'd2;
            end
          end
        end
        2'd2: begin
          if (bcnt > 0) bcnt <= bcnt - 1;
          else wst <= 2'd3;
        end
        2'd3: begin
          if (s_bready) begin
            prev_b_t <= b_t;
            b_t <= $time;
            wst <= 2'd0;
          end
        end
        default: wst <= 2'd0;
      endcase
    end
  end

  //read
  reg [1:0]rst;
  reg [31:0]raddr;
  reg [7:0]rleft;
  reg rid_r;
  integer rcnt;

  assign s_arready = (rst == 2'd0);
  assign s_rvalid = (rst == 2'd2);
  assign s_rid = rid_r;
  assign s_rdata = mem[raddr[9:2]];
  assign s_rresp = P_ERR ? 2'b11 : 2'b00;
  assign s_rlast = (rst == 2'd2) && (rleft == 8'd0);

  reg [31:0]ar_a, prev_ar_a;
  time ar_t, prev_ar_t;
  time r_t, prev_r_t;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rst <= 2'd0;
      raddr <= 32'h0;
      rleft <= 8'h0;
      rid_r <= 1'b0;
      rcnt <= 0;
      ar_a <= 32'h0;
      prev_ar_a <= 32'h0;
      ar_t <= 0;
      prev_ar_t <= 0;
      r_t <= 0;
      prev_r_t <= 0;
    end else begin
      case (rst)
        2'd0: begin
          if (s_arvalid) begin
            raddr <= s_araddr;
            rleft <= s_arlen;
            rid_r <= s_arid;
            prev_ar_a <= ar_a;
            ar_a <= s_araddr;
            prev_ar_t <= ar_t;
            ar_t <= $time;
            rcnt <= P_R_DLY;
            rst <= 2'd1;
          end
        end
        2'd1: begin
          if (rcnt > 0) rcnt <= rcnt - 1;
          else rst <= 2'd2;
        end
        2'd2: begin
          if (s_rvalid && s_rready) begin
            raddr <= raddr + 32'd4;
            rleft <= rleft - 8'd1;
            if (rleft == 8'd0) begin
              prev_r_t <= r_t;
              r_t <= $time;
              rst <= 2'd0;
            end
          end
        end
        default: rst <= 2'd0;
      endcase
    end
  end

endmodule
