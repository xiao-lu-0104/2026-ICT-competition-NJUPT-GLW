`timescale 1ns/1ps

//performance benchmark on the datapath subset (no M0, no bridge, no UART)
//TB acts as the host on crossbar s0; dma6 is the s1 master
//slaves: m0 sram ctrl, m1 fir_wrap, m2 dma6 regs, m3 tied off (never reached)
//P1: dma single channel 4KB sram->sram, burst4/8/16 -> effective MB/s
//P2: full chain single block N=256: dma in -> fir -> dma out (vs golden)
//P3: three block streaming loop with CONT=1 fast path (zero overlap baseline)
module tb_perf;

  localparam [31:0]FB   = 32'h4000_0000; //fir base
  localparam [31:0]DMAB = 32'h4000_1000; //dma base
  localparam [31:0]CH0  = DMAB + 32'h100;
  localparam [31:0]CH1  = DMAB + 32'h120;
  localparam [31:0]CH2  = DMAB + 32'h140;
  localparam [31:0]CH3  = DMAB + 32'h160;
  localparam [31:0]IN0  = 32'h0000_8000; //sram input area (256 words)
  localparam [31:0]OUT0 = 32'h0000_9000; //sram output area (256 words)

  reg clk;
  reg reset_n;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  //TB master on s0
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
  wire [31:0]c_rdata;
  wire [1:0]c_rresp;
  wire c_rlast;
  wire c_rvalid;
  reg c_rready;

  reg c_id;

  //crossbar m0 (sram)
  wire [31:0]m0_awaddr, m0_wdata, m0_araddr, m0_rdata;
  wire [7:0]m0_awlen, m0_arlen;
  wire [2:0]m0_awsize, m0_arsize;
  wire [1:0]m0_awburst, m0_arburst, m0_bresp, m0_rresp;
  wire [3:0]m0_wstrb;
  wire m0_awid, m0_awvalid, m0_awready, m0_wlast, m0_wvalid, m0_wready;
  wire m0_bid, m0_bvalid, m0_bready;
  wire m0_arid, m0_arvalid, m0_arready;
  wire m0_rid, m0_rlast, m0_rvalid, m0_rready;

  //crossbar m1 (fir)
  wire [31:0]m1_awaddr, m1_wdata, m1_araddr, m1_rdata;
  wire [7:0]m1_awlen, m1_arlen;
  wire [2:0]m1_awsize, m1_arsize;
  wire [1:0]m1_awburst, m1_arburst, m1_bresp, m1_rresp;
  wire [3:0]m1_wstrb;
  wire m1_awid, m1_awvalid, m1_awready, m1_wlast, m1_wvalid, m1_wready;
  wire m1_bid, m1_bvalid, m1_bready;
  wire m1_arid, m1_arvalid, m1_arready;
  wire m1_rid, m1_rlast, m1_rvalid, m1_rready;

  //crossbar m2 (dma regs)
  wire [31:0]m2_awaddr, m2_wdata, m2_araddr, m2_rdata;
  wire [7:0]m2_awlen, m2_arlen;
  wire [2:0]m2_awsize, m2_arsize;
  wire [1:0]m2_awburst, m2_arburst, m2_bresp, m2_rresp;
  wire [3:0]m2_wstrb;
  wire m2_awid, m2_awvalid, m2_awready, m2_wlast, m2_wvalid, m2_wready;
  wire m2_bid, m2_bvalid, m2_bready;
  wire m2_arid, m2_arvalid, m2_arready;
  wire m2_rid, m2_rlast, m2_rvalid, m2_rready;

  //crossbar m3 (tied off, never reached)
  wire [31:0]m3_awaddr, m3_wdata, m3_araddr, m3_rdata;
  wire [7:0]m3_awlen, m3_arlen;
  wire [2:0]m3_awsize, m3_arsize;
  wire [1:0]m3_awburst, m3_arburst, m3_bresp, m3_rresp;
  wire [3:0]m3_wstrb;
  wire m3_awid, m3_awvalid, m3_awready, m3_wlast, m3_wvalid, m3_wready;
  wire m3_bid, m3_bvalid, m3_bready;
  wire m3_arid, m3_arvalid, m3_arready;
  wire m3_rid, m3_rlast, m3_rvalid, m3_rready;

  //dma master (s1)
  wire [31:0]dm_awaddr, dm_wdata, dm_araddr, dm_rdata;
  wire [7:0]dm_awlen, dm_arlen;
  wire [2:0]dm_awsize, dm_arsize;
  wire [1:0]dm_awburst, dm_arburst, dm_bresp, dm_rresp;
  wire [3:0]dm_wstrb;
  wire dm_awid, dm_awvalid, dm_awready, dm_wlast, dm_wvalid, dm_wready;
  wire dm_bid, dm_bvalid, dm_bready;
  wire dm_arid, dm_arvalid, dm_arready;
  wire dm_rid, dm_rlast, dm_rvalid, dm_rready;

  wire [5:0]dma_irq;
  wire fir_done;

  axi_crossbar #(
    .P_IDW(1)
  ) xbar (
    .clk(clk),
    .reset_n(reset_n),
    .s0_awid(c_awid),
    .s0_awaddr(c_awaddr),
    .s0_awlen(c_awlen),
    .s0_awsize(c_awsize),
    .s0_awburst(c_awburst),
    .s0_awvalid(c_awvalid),
    .s0_awready(c_awready),
    .s0_wdata(c_wdata),
    .s0_wstrb(c_wstrb),
    .s0_wlast(c_wlast),
    .s0_wvalid(c_wvalid),
    .s0_wready(c_wready),
    .s0_bid(c_bid),
    .s0_bresp(c_bresp),
    .s0_bvalid(c_bvalid),
    .s0_bready(c_bready),
    .s0_arid(c_arid),
    .s0_araddr(c_araddr),
    .s0_arlen(c_arlen),
    .s0_arsize(c_arsize),
    .s0_arburst(c_arburst),
    .s0_arvalid(c_arvalid),
    .s0_arready(c_arready),
    .s0_rid(c_rid),
    .s0_rdata(c_rdata),
    .s0_rresp(c_rresp),
    .s0_rlast(c_rlast),
    .s0_rvalid(c_rvalid),
    .s0_rready(c_rready),
    .s1_awid(dm_awid),
    .s1_awaddr(dm_awaddr),
    .s1_awlen(dm_awlen),
    .s1_awsize(dm_awsize),
    .s1_awburst(dm_awburst),
    .s1_awvalid(dm_awvalid),
    .s1_awready(dm_awready),
    .s1_wdata(dm_wdata),
    .s1_wstrb(dm_wstrb),
    .s1_wlast(dm_wlast),
    .s1_wvalid(dm_wvalid),
    .s1_wready(dm_wready),
    .s1_bid(dm_bid),
    .s1_bresp(dm_bresp),
    .s1_bvalid(dm_bvalid),
    .s1_bready(dm_bready),
    .s1_arid(dm_arid),
    .s1_araddr(dm_araddr),
    .s1_arlen(dm_arlen),
    .s1_arsize(dm_arsize),
    .s1_arburst(dm_arburst),
    .s1_arvalid(dm_arvalid),
    .s1_arready(dm_arready),
    .s1_rid(dm_rid),
    .s1_rdata(dm_rdata),
    .s1_rresp(dm_rresp),
    .s1_rlast(dm_rlast),
    .s1_rvalid(dm_rvalid),
    .s1_rready(dm_rready),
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

  //m3 tied off: tb never addresses it
  assign m3_awready = 1'b0;
  assign m3_wready = 1'b0;
  assign m3_bid = 1'b0;
  assign m3_bresp = 2'b00;
  assign m3_bvalid = 1'b0;
  assign m3_arready = 1'b0;
  assign m3_rid = 1'b0;
  assign m3_rdata = 32'h0;
  assign m3_rresp = 2'b00;
  assign m3_rlast = 1'b0;
  assign m3_rvalid = 1'b0;

  axi_sram_ctrl #(
    .P_IDW(1),
    .P_SIZE(16384)
  ) sram (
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

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
    .P_INPUT_SAMPLE_RATE_HZ(50_000_000),
    .P_DATA_FRAC_BITS(15),
    .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
  ) fir (
    .clk(clk),
    .reset_n(reset_n),
    .o_done(fir_done),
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

  dma6 #(
    .P_IDW(1)
  ) dma (
    .clk(clk),
    .reset_n(reset_n),
    .ext_trig(fir_done),
    .irq(dma_irq),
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
    .s_rready(m2_rready),
    .m_awid(dm_awid),
    .m_awaddr(dm_awaddr),
    .m_awlen(dm_awlen),
    .m_awsize(dm_awsize),
    .m_awburst(dm_awburst),
    .m_awvalid(dm_awvalid),
    .m_awready(dm_awready),
    .m_wdata(dm_wdata),
    .m_wstrb(dm_wstrb),
    .m_wlast(dm_wlast),
    .m_wvalid(dm_wvalid),
    .m_wready(dm_wready),
    .m_bid(dm_bid),
    .m_bresp(dm_bresp),
    .m_bvalid(dm_bvalid),
    .m_bready(dm_bready),
    .m_arid(dm_arid),
    .m_araddr(dm_araddr),
    .m_arlen(dm_arlen),
    .m_arsize(dm_arsize),
    .m_arburst(dm_arburst),
    .m_arvalid(dm_arvalid),
    .m_arready(dm_arready),
    .m_rid(dm_rid),
    .m_rdata(dm_rdata),
    .m_rresp(dm_rresp),
    .m_rlast(dm_rlast),
    .m_rvalid(dm_rvalid),
    .m_rready(dm_rready)
  );

  //golden vectors
  reg signed [15:0] coeff [0:40];
  reg signed [15:0] vin [0:255];
  reg signed [15:0] vexp [0:255];

  //cycle stamps
  integer cyc;
  integer t_chw; //W beat to dma ch ctrl with start bit
  integer t_firw; //W beat to fir CTRL with start bit
  integer t_i0, t_i1, t_i2; //dma irq[0]/irq[1]/irq[2] rising edge
  integer t_fd; //fir done pulse
  integer tFprv;
  reg [5:0]irq_d;

  initial begin
    cyc = 0;
    t_chw = 0;
    t_firw = 0;
    t_i0 = 0;
    t_i1 = 0;
    t_i2 = 0;
    t_fd = 0;
    irq_d = 6'h0;
  end

  always @(posedge clk) begin
    cyc = cyc + 1;
    irq_d <= dma_irq;
    if (c_wvalid && c_wready && (c_awaddr == CH0 + 32'h0C) && c_wdata[0]) t_chw = cyc;
    if (c_wvalid && c_wready && (c_awaddr == FB) && c_wdata[0]) t_firw = cyc;
    if (dma_irq[0] && !irq_d[0]) t_i0 = cyc;
    if (dma_irq[1] && !irq_d[1]) t_i1 = cyc;
    if (dma_irq[2] && !irq_d[2]) t_i2 = cyc;
    if (fir_done) t_fd = cyc;
  end

  task axi_wr;
    input [31:0]a;
    input [31:0]d;
    begin
      @(negedge clk);
      c_awvalid = 1;
      c_awaddr = a;
      c_awid = c_id;
      c_awlen = 8'd0;
      c_awsize = 3'b010;
      c_awburst = 2'b01;
      @(posedge clk);
      while (!c_awready) @(posedge clk);
      @(negedge clk);
      c_awvalid = 0;
      c_wvalid = 1;
      c_wdata = d;
      c_wstrb = 4'hF;
      c_wlast = 1'b1;
      @(posedge clk);
      while (!c_wready) @(posedge clk);
      @(negedge clk);
      c_wvalid = 0;
      c_bready = 1;
      @(posedge clk);
      while (!c_bvalid) @(posedge clk);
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
      c_arid = c_id;
      c_arlen = 8'd0;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      @(posedge clk);
      while (!c_arready) @(posedge clk);
      @(negedge clk);
      c_arvalid = 0;
      c_rready = 1;
      @(posedge clk);
      while (!c_rvalid) @(posedge clk);
      d = c_rdata;
      @(posedge clk);
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  integer i;
  reg [31:0]rd;
  integer t0, t1, t0s;
  integer tF1, tF6, t_end;
  integer kk;
  reg [31:0]cbase, inadr, outadr;
  reg [31:0]pk [0:127];

  task clr_irq;
    begin
      axi_wr(CH0 + 32'h10, 32'h5);
      axi_wr(CH1 + 32'h10, 32'h5);
    end
  endtask

  task clr_irq4;
    begin
      axi_wr(CH0 + 32'h10, 32'h5);
      axi_wr(CH1 + 32'h10, 32'h5);
      axi_wr(CH2 + 32'h10, 32'h5);
      axi_wr(CH3 + 32'h10, 32'h5);
    end
  endtask

  //p1: dma 4KB sram->sram
  task p1_run;
    input [1:0]bc;
    input [31:0]dst;
    begin
      axi_wr(CH0 + 32'h00, 32'h0000_0000);
      axi_wr(CH0 + 32'h04, dst);
      axi_wr(CH0 + 32'h08, 32'd4096);
      axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | ({30'b0, bc} << 2) | 32'h10 | 32'h20);
      wait (dma_irq[0]);
      @(posedge clk);
      @(posedge clk);
      $display("[P1] burst_code=%0d cycles=%0d eff=%0d MB/s (70MHz eq.)",
               bc, t_i0 - t_chw, 286720 / (t_i0 - t_chw));
      clr_irq;
    end
  endtask

  task check_words;
    input [31:0]base;
    input integer n;
    input [31:0]pat_base;
    begin
      for (i = 0; i < n; i = i + 1) begin
        axi_rd(base + i * 4, rd);
        if (rd !== (pat_base + i)) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("[MISMATCH] %h=%h exp=%h", base + i * 4, rd, pat_base + i);
        end
      end
    end
  endtask

  task load_coeff;
    begin
      for (i = 0; i < 41; i = i + 1)
        axi_wr(FB + 32'h100 + i * 4, coeff[i]);
    end
  endtask

  task load_sram_in;
    begin
      for (i = 0; i < 256; i = i + 1)
        axi_wr(IN0 + i * 4, {16'h0, vin[i]});
    end
  endtask

  task clear_sram_out;
    begin
      for (i = 0; i < 64; i = i + 1)
        axi_wr(OUT0 + i * 4, 32'h0);
    end
  endtask

  task check_sram_out;
    input integer base;
    input integer first;
    input integer n;
    begin
      for (i = first; i < first + n; i = i + 1) begin
        axi_rd(OUT0 + (i - base) * 4, rd);
        if (rd[15:0] !== vexp[i][15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("[MISMATCH] out[%0d]=%0d exp=%0d", i, $signed(rd[15:0]), $signed(vexp[i]));
        end
      end
    end
  endtask

  task check_packed;
    input [31:0]base;
    input integer first;
    input integer n;
    begin
      for (i = 0; i < 128; i = i + 1)
        axi_rd(base + i * 4, pk[i]);
      for (i = first; i < first + n; i = i + 1) begin
        if ((i % 2) == 0) rd = pk[i / 2][15:0];
        else rd = pk[i / 2][31:16];
        if (rd[15:0] !== vexp[i][15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("[MISMATCH] p5 out[%0d]=%0d exp=%0d", i, $signed(rd[15:0]), $signed(vexp[i]));
        end
      end
    end
  endtask

  //P5: ping-pong overlap benchmark (block k on buffer page (k-1)%2)
  //schedule: ch_in(k) and ch_out(k-1) queued on dma; after a(k), start FIR(k) which overlaps ch_out(k-1)
  task p5_run;
    input lng;
    begin
      reset_n = 0;
      #100;
      reset_n = 1;
      #50;
      //page independence quick check (non-packed, in_buf has a bus write port): patterns must not alias
      axi_wr(FB + 32'h400, 32'h1111_2222);
      axi_wr(FB + 32'h2400, 32'h3333_4444);
      axi_rd(FB + 32'h400, rd);
      if (rd[15:0] !== 16'h2222) begin errs = errs + 1; $display("[MISMATCH] pg in0 rd=%h", rd); end
      axi_rd(FB + 32'h2400, rd);
      if (rd[15:0] !== 16'h4444) begin errs = errs + 1; $display("[MISMATCH] pg in1 rd=%h", rd); end
      //word-fold probe: PACK word0 (addr +0x0) and word128 (addr +0x200) must not alias
      axi_wr(FB, 32'h4);
      axi_wr(FB + 32'h400, 32'h1111_0001);
      axi_wr(FB + 32'h600, 32'h2222_0002);
      axi_rd(FB + 32'h400, rd);
      if (rd !== 32'h1111_0001) begin errs = errs + 1; $display("[MISMATCH] fold W0 rd=%h", rd); end
      axi_rd(FB + 32'h600, rd);
      if (rd !== 32'h2222_0002) begin errs = errs + 1; $display("[MISMATCH] fold W128 rd=%h", rd); end
      axi_wr(FB, 32'h0);
      load_coeff;
      for (i = 0; i < 255; i = i + 1)
        axi_wr(IN0 + i * 4, {vin[(2 * i + 1) % 256], vin[(2 * i) % 256]});
      for (i = 0; i < 128; i = i + 1) begin
        axi_wr(OUT0 + i * 4, 32'hDEAD_0000 + i);
        axi_wr(OUT0 + 32'h400 + i * 4, 32'hBEEF_0000 + i);
      end
      clr_irq4;
      cbase = lng ? 32'h0000_007F : 32'h0000_003F;

      //block 1: ch_in(1) on CH0 page0, full manual config + start
      axi_wr(CH0 + 32'h00, IN0);
      axi_wr(CH0 + 32'h04, FB + 32'h400);
      axi_wr(CH0 + 32'h08, 32'd1020);
      axi_wr(CH0 + 32'h0C, cbase);
      wait (dma_irq[0]);
      @(posedge clk);
      @(posedge clk);
      axi_wr(CH0 + 32'h10, 32'h5);
      axi_wr(FB + 32'h00C, 510);
      axi_wr(FB, 32'h7);
      t0s = t_firw;
      wait (fir_done);
      @(posedge clk);
      @(posedge clk);
      tF1 = t_fd;
      tFprv = tF1;

      //pre-configure ch_in(2) and ch_out(1): the loop then only needs start writes on the hot path
      axi_wr(CH2 + 32'h00, IN0);
      axi_wr(CH2 + 32'h04, FB + 32'h2400);
      axi_wr(CH2 + 32'h08, 32'd1020);
      axi_wr(CH1 + 32'h00, FB + 32'h800);
      axi_wr(CH1 + 32'h04, OUT0);
      axi_wr(CH1 + 32'h08, 32'd1020);

      for (kk = 2; kk <= 6; kk = kk + 1) begin
        //hot path 1: start in(kk) immediately, its config was written last round
        if ((kk % 2) == 0) axi_wr(CH2 + 32'h0C, cbase);
        else axi_wr(CH0 + 32'h0C, cbase);
        //pre-configure in(kk+1) for the next round (its channel is idle now)
        if (kk + 1 <= 6) begin
          if (((kk + 1) % 2) == 0) begin
            axi_wr(CH2 + 32'h00, IN0);
            axi_wr(CH2 + 32'h04, FB + 32'h400 + (((kk) % 2) ? 32'h2000 : 32'h0));
            axi_wr(CH2 + 32'h08, 32'd1020);
          end else begin
            axi_wr(CH0 + 32'h00, IN0);
            axi_wr(CH0 + 32'h04, FB + 32'h400 + (((kk) % 2) ? 32'h2000 : 32'h0));
            axi_wr(CH0 + 32'h08, 32'd1020);
          end
        end
        //wait ch_in(kk), then fire the FIR immediately
        if ((kk % 2) == 0) wait (dma_irq[2]);
        else wait (dma_irq[0]);
        @(posedge clk);
        @(posedge clk);
        axi_wr(FB, 32'h7 | (((kk - 1) % 2) ? 32'h18 : 32'h0));
        //everything below rides in the FIR shadow; out(kk-1) starts only after in(kk) finished,
        //which keeps the dma task order strictly [in(kk), out(kk-1), in(kk+1), out(kk), ...]
        if ((kk % 2) == 0) axi_wr(CH2 + 32'h10, 32'h5);
        else axi_wr(CH0 + 32'h10, 32'h5);
        if (((kk - 1) % 2) == 1) axi_wr(CH1 + 32'h0C, cbase);
        else axi_wr(CH3 + 32'h0C, cbase);
        if (kk <= 6) begin
          if ((kk % 2) == 1) begin
            axi_wr(CH1 + 32'h00, FB + 32'h800 + (((kk - 1) % 2) ? 32'h2000 : 32'h0));
            axi_wr(CH1 + 32'h04, OUT0 + (((kk - 1) % 2) ? 32'h400 : 32'h0));
            axi_wr(CH1 + 32'h08, 32'd1020);
          end else begin
            axi_wr(CH3 + 32'h00, FB + 32'h800 + (((kk - 1) % 2) ? 32'h2000 : 32'h0));
            axi_wr(CH3 + 32'h04, OUT0 + (((kk - 1) % 2) ? 32'h400 : 32'h0));
            axi_wr(CH3 + 32'h08, 32'd1020);
          end
        end
        wait (fir_done);
        @(posedge clk);
        @(posedge clk);
        if (kk == 6) tF6 = t_fd;
        $display("[P5dbg] kk=%0d dF=%0d dFIR=%0d dA=%0d", kk,
                 t_fd - tFprv, t_firw - tFprv, (((kk % 2) == 0) ? t_i2 : t_i0) - tFprv);
        tFprv = t_fd;
      end

      //final ch_out(6) on CH3: config was written in the last loop round
      axi_wr(CH1 + 32'h10, 32'h5);
      axi_wr(CH3 + 32'h10, 32'h5);
      axi_wr(CH3 + 32'h0C, cbase);
      wait (dma_irq[3]);
      @(posedge clk);
      @(posedge clk);
      t_end = cyc;
      clr_irq4;

      //block5 result in OUT0 (page0 read path), block6 in OUT0+0x400 (page1 read path)
      check_packed(OUT0, 82, 174);
      check_packed(OUT0 + 32'h400, 82, 174);

      $display("[P5] long=%0d: steady=%0d cyc/blk -> %0d.%02d samples/cycle | %0d smp window %0d cyc -> %0d.%02d",
               lng, (tF6 - tF1) / 5, (255000 / (tF6 - tF1)) / 100, (255000 / (tF6 - tF1)) % 100,
               3060, t_end - t0s, (306000 / (t_end - t0s)) / 100, (306000 / (t_end - t0s)) % 100);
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
    c_id = 0;
    errs = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $readmemh("E:/ICT/src/sim/vec_fir/coeff.hex", coeff);
    $readmemh("E:/ICT/src/sim/vec_fir/input.hex", vin);
    $readmemh("E:/ICT/src/sim/vec_fir/expect.hex", vexp);

    $display("==== PERF TB START ====");

    //P1: fill 1024 words at 0x0000 with pattern 0xA0000000+i
    for (i = 0; i < 1024; i = i + 1)
      axi_wr(i * 4, 32'hA000_0000 + i);

    clr_irq;
    p1_run(2'd1, 32'h4000); //burst4
    p1_run(2'd2, 32'h5000); //burst8
    p1_run(2'd3, 32'h6000); //burst16
    check_words(32'h4000, 4, 32'hA000_0000);
    check_words(32'h5000, 4, 32'hA000_0000);
    check_words(32'h6000, 4, 32'hA000_0000);

    //P1L: 4KB long-burst (CTRL bit6: up to 256 beats in one burst)
    axi_wr(CH0 + 32'h00, 32'h0000_0000);
    axi_wr(CH0 + 32'h04, 32'h0000_7000);
    axi_wr(CH0 + 32'h08, 32'd4096);
    axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | 32'h0C | 32'h10 | 32'h20 | 32'h40);
    wait (dma_irq[0]);
    @(posedge clk);
    @(posedge clk);
    $display("[P1] long-burst cycles=%0d eff=%0d MB/s (70MHz eq.)", t_i0 - t_chw, 286720 / (t_i0 - t_chw));
    clr_irq;
    check_words(32'h7000, 4, 32'hA000_0000);

    $display("---- P1 done ----");

    //P2: full chain single block N=256
    load_coeff;
    load_sram_in;
    clear_sram_out;
    clr_irq;

    //ch1 armed on fir done: out_buf -> sram
    axi_wr(CH1 + 32'h00, FB + 32'h800);
    axi_wr(CH1 + 32'h04, OUT0);
    axi_wr(CH1 + 32'h08, 32'd1024);
    axi_wr(CH1 + 32'h18, 32'd2);
    axi_wr(CH1 + 32'h0C, 32'h2 | 32'h8 | 32'h10 | 32'h20);

    //ch0: sram -> in_buf, software start
    axi_wr(CH0 + 32'h00, IN0);
    axi_wr(CH0 + 32'h04, FB + 32'h400);
    axi_wr(CH0 + 32'h08, 32'd1024);
    axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | 32'h8 | 32'h10 | 32'h20);
    wait (dma_irq[0]);
    @(posedge clk);
    @(posedge clk);
    $display("[P2] dma-in  cycles=%0d", t_i0 - t_chw);
    clr_irq;

    axi_wr(FB + 32'h00C, 256);
    axi_wr(FB, 32'h1);
    wait (fir_done);
    @(posedge clk);
    @(posedge clk);
    $display("[P2] fir      cycles=%0d", t_fd - t_firw);

    wait (dma_irq[1]);
    @(posedge clk);
    @(posedge clk);
    $display("[P2] dma-out  cycles=%0d", t_i1 - t_fd);
    $display("[P2] total    cycles=%0d", t_i1 - t_chw);
    clr_irq;

    check_sram_out(0, 0, 256);
    $display("---- P2 done (errs=%0d) ----", errs);

    //P2long: full chain single block N=256, LONG bursts on both legs
    clr_irq;
    clear_sram_out;

    //ch1 armed on fir done: out_buf -> sram (LONG)
    axi_wr(CH1 + 32'h00, FB + 32'h800);
    axi_wr(CH1 + 32'h04, OUT0);
    axi_wr(CH1 + 32'h08, 32'd1024);
    axi_wr(CH1 + 32'h18, 32'd2);
    axi_wr(CH1 + 32'h0C, 32'h2 | 32'h40 | 32'h10 | 32'h20);

    //ch0: sram -> in_buf (LONG), software start
    axi_wr(CH0 + 32'h00, IN0);
    axi_wr(CH0 + 32'h04, FB + 32'h400);
    axi_wr(CH0 + 32'h08, 32'd1024);
    axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | 32'h40 | 32'h10 | 32'h20);
    wait (dma_irq[0]);
    @(posedge clk);
    @(posedge clk);
    $display("[P2long] dma-in  cycles=%0d", t_i0 - t_chw);
    clr_irq;

    axi_wr(FB + 32'h00C, 256);
    axi_wr(FB, 32'h1);
    wait (fir_done);
    @(posedge clk);
    @(posedge clk);
    $display("[P2long] fir      cycles=%0d", t_fd - t_firw);

    wait (dma_irq[1]);
    @(posedge clk);
    @(posedge clk);
    $display("[P2long] dma-out  cycles=%0d", t_i1 - t_fd);
    $display("[P2long] total    cycles=%0d", t_i1 - t_chw);
    clr_irq;

    check_sram_out(0, 0, 256);
    $display("---- P2long done (errs=%0d) ----", errs);

    //P3: three block loop, CONT=1, zero overlap baseline
    //reset clears fir history and init_done; block1 does full init
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    load_coeff;
    clr_irq;

    //ch1: out_buf -> sram, ext trig (fires every fir done)
    axi_wr(CH1 + 32'h00, FB + 32'h800);
    axi_wr(CH1 + 32'h04, OUT0);
    axi_wr(CH1 + 32'h08, 32'd1024);
    axi_wr(CH1 + 32'h18, 32'd2);
    axi_wr(CH1 + 32'h0C, 32'h2 | 32'h8 | 32'h10 | 32'h20);

    //ch0: same input segment reloaded every block, ext trig for blocks 2..3
    axi_wr(CH0 + 32'h00, IN0);
    axi_wr(CH0 + 32'h04, FB + 32'h400);
    axi_wr(CH0 + 32'h08, 32'd1024);
    axi_wr(CH0 + 32'h18, 32'd2);
    axi_wr(CH0 + 32'h0C, 32'h2 | 32'h8 | 32'h10 | 32'h20);

    //block 1: manual start of ch0
    axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | 32'h8 | 32'h10 | 32'h20);
    wait (dma_irq[0]);
    @(posedge clk);
    @(posedge clk);
    clr_irq;

    axi_wr(FB + 32'h00C, 256);
    axi_wr(FB, 32'h3);
    @(posedge clk);
    @(posedge clk);
    t0s = t_firw;
    wait (fir_done);
    @(posedge clk);
    @(posedge clk);
    t0 = t_fd;
    $display("[P3] block1 fir done, block1 start cyc=%0d", t0s);

    //blocks 2..3: wait both dma channels, then start next block
    for (i = 2; i <= 3; i = i + 1) begin
      wait (dma_irq[0]);
      @(posedge clk);
      @(posedge clk);
      wait (dma_irq[1]);
      @(posedge clk);
      @(posedge clk);
      clr_irq;
      axi_wr(FB, 32'h3);
      wait (fir_done);
      @(posedge clk);
      @(posedge clk);
      $display("[P3] block%0d fir cycles=%0d (steady with dma overlap: %0d)",
               i, t_fd - t0, (t_fd - t0) / (i - 1));
    end

    //final block output: steady samples 82..255 must match golden
    wait (dma_irq[1]);
    @(posedge clk);
    @(posedge clk);
    clr_irq;
    check_sram_out(0, 82, 174);
    $display("[P3] 3 blocks, 768 samples in %0d cycles -> %0d.%02d samples/cycle",
             t_fd - t0s, (768 * 100) / (t_fd - t0s) / 100, (768 * 100) / (t_fd - t0s) % 100);

    //P4: packed streaming (PACK=1), 3 blocks x 256 samples as 128-word moves
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    load_coeff;
    for (i = 0; i < 128; i = i + 1)
      axi_wr(IN0 + i * 4, {vin[2 * i + 1], vin[2 * i]});
    for (i = 0; i < 128; i = i + 1)
      axi_wr(OUT0 + i * 4, 32'hDEAD0000 + i); //marker: detect missed dma-out
    axi_wr(FB, 32'h4); //PACK=1, no start
    clr_irq;

    //ch1: out_buf -> sram, 128 words, ext trig
    axi_wr(CH1 + 32'h00, FB + 32'h800);
    axi_wr(CH1 + 32'h04, OUT0);
    axi_wr(CH1 + 32'h08, 32'd512);
    axi_wr(CH1 + 32'h18, 32'd2);
    axi_wr(CH1 + 32'h0C, 32'h2 | 32'h8 | 32'h10 | 32'h20);

    //ch0: sram -> in_buf, 128 words, ext trig for blocks 2..3
    axi_wr(CH0 + 32'h00, IN0);
    axi_wr(CH0 + 32'h04, FB + 32'h400);
    axi_wr(CH0 + 32'h08, 32'd512);
    axi_wr(CH0 + 32'h18, 32'd2);
    axi_wr(CH0 + 32'h0C, 32'h2 | 32'h8 | 32'h10 | 32'h20);

    //block 1: manual start of ch0
    axi_wr(CH0 + 32'h0C, 32'h1 | 32'h2 | 32'h8 | 32'h10 | 32'h20);
    wait (dma_irq[0]);
    @(posedge clk);
    @(posedge clk);
    clr_irq;

    axi_wr(FB + 32'h00C, 256);
    axi_wr(FB, 32'h7); //PACK|CONT|START
    @(posedge clk);
    @(posedge clk);
    t0s = t_firw;
    wait (fir_done);
    @(posedge clk);
    @(posedge clk);
    t0 = t_fd;
    $display("[P4] block1 fir done, block1 start cyc=%0d", t0s);

    for (i = 2; i <= 3; i = i + 1) begin
      wait (dma_irq[0]);
      @(posedge clk);
      @(posedge clk);
      wait (dma_irq[1]);
      @(posedge clk);
      @(posedge clk);
      clr_irq;
      axi_wr(FB, 32'h7);
      wait (fir_done);
      @(posedge clk);
      @(posedge clk);
      $display("[P4] block%0d fir cycles=%0d (packed, dma overlap: %0d)",
               i, t_fd - t0, (t_fd - t0) / (i - 1));
    end

    wait (dma_irq[1]);
    @(posedge clk);
    @(posedge clk);
    clr_irq;

    //unpack final block output and check steady samples 82..255
    for (i = 0; i < 128; i = i + 1) begin
      axi_rd(OUT0 + i * 4, rd);
      pk[i] = rd;
    end
    for (i = 82; i < 256; i = i + 1) begin
      if ((i % 2) == 0) rd = pk[i / 2][15:0];
      else rd = pk[i / 2][31:16];
      if (rd[15:0] !== vexp[i][15:0]) begin
        errs = errs + 1;
        if (errs <= 10)
          $display("[MISMATCH] p4 out[%0d]=%0d exp=%0d", i, $signed(rd[15:0]), $signed(vexp[i]));
      end
    end
    $display("[P4] 3 packed blocks, 768 samples in %0d cycles -> %0d.%02d samples/cycle",
             t_fd - t0s, (768 * 100) / (t_fd - t0s) / 100, (768 * 100) / (t_fd - t0s) % 100);

    //P5: ping-pong overlap benchmark: burst16 control run, then long-burst run
    p5_run(1'b0);
    p5_run(1'b1);

    if (errs == 0) $display("==== PERF ALL PASS ====");
    else $display("==== PERF FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #5_000_000;
    $display("==== PERF WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
