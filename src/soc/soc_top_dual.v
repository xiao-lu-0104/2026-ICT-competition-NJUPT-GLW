`timescale 1ns/1ps
//dual-clock top: cpu domain (clk) = M0 + ahb2axi; data domain (clk_fast) = crossbar/sram/fir/dma/uart
//domains joined by axi_async_bridge (slave on cpu side) + 2ff irq sync
module soc_top_dual #(
  parameter         P_INIT_FILE = "none",    //board builds pass the firmware .mem path (preloaded into SRAM as BRAM INIT)
  parameter integer P_FIR_SPC   = 2          //4 = quad FIR core build (64-bit stream words), 2 = dual
)(
  input   wire  clk,
  input   wire  clk_fast,
  input   wire  reset_n,

  input   wire  uart_rxd,
  output  wire  uart_txd,

  output  wire  lockup
);

  //ahb side
  wire [31:0]haddr;
  wire [1:0]htrans;
  wire [2:0]hsize;
  wire hwrite;
  wire [31:0]hwdata;
  wire [31:0]hrdata;
  wire hready;
  wire hresp;

  //bridge master
  wire awid;
  wire awready;
  wire [31:0]awaddr;
  wire [7:0]awlen;
  wire [2:0]awsize;
  wire [1:0]awburst;
  wire awvalid;
  wire [31:0]wdata;
  wire [3:0]wstrb;
  wire wlast;
  wire wvalid;
  wire wready;
  wire bid;
  wire [1:0]bresp;
  wire bvalid;
  wire bready;
  wire arid;
  wire arready;
  wire [31:0]araddr;
  wire [7:0]arlen;
  wire [2:0]arsize;
  wire [1:0]arburst;
  wire arvalid;
  wire rid;
  wire [31:0]rdata;
  wire [1:0]rresp;
  wire rlast;
  wire rvalid;
  wire rready;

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

  //crossbar m3 (apb)
  wire [31:0]m3_awaddr, m3_wdata, m3_araddr, m3_rdata;
  wire [7:0]m3_awlen, m3_arlen;
  wire [2:0]m3_awsize, m3_arsize;
  wire [1:0]m3_awburst, m3_arburst, m3_bresp, m3_rresp;
  wire [3:0]m3_wstrb;
  wire m3_awid, m3_awvalid, m3_awready, m3_wlast, m3_wvalid, m3_wready;
  wire m3_bid, m3_bvalid, m3_bready;
  wire m3_arid, m3_arvalid, m3_arready;
  wire m3_rid, m3_rlast, m3_rvalid, m3_rready;

  //dma master
  wire [31:0]dm_awaddr, dm_wdata, dm_araddr, dm_rdata;
  wire [7:0]dm_awlen, dm_arlen;
  wire [2:0]dm_awsize, dm_arsize;
  wire [1:0]dm_awburst, dm_arburst, dm_bresp, dm_rresp;
  wire [3:0]dm_wstrb;
  wire dm_awid, dm_awvalid, dm_awready, dm_wlast, dm_wvalid, dm_wready;
  wire dm_bid, dm_bvalid, dm_bready;
  wire dm_arid, dm_arvalid, dm_arready;
  wire dm_rid, dm_rlast, dm_rvalid, dm_rready;

  //apb
  wire a_psel;
  wire a_penable;
  wire a_pwrite;
  wire [15:0]a_paddr;
  wire [31:0]a_pwdata;
  wire [3:0]a_pstrb;
  wire [31:0]a_prdata;
  wire a_pready;
  wire a_pslverr;

  wire fir_done_pulse;
  wire [5:0]dma_irq;
  wire uart_irq;
  wire [31:0]irq_bus;

  //interrupts: dma/uart live in the fast domain -> 2ff sync into the cpu domain
  (* ASYNC_REG = "TRUE" *) reg [5:0] dma_irq_q1, dma_irq_q2;
  (* ASYNC_REG = "TRUE" *) reg       uart_irq_q1, uart_irq_q2;
  always @(posedge clk) begin
    if (!reset_n) begin
      dma_irq_q1 <= 6'h0;  dma_irq_q2 <= 6'h0;
      uart_irq_q1 <= 1'b0; uart_irq_q2 <= 1'b0;
    end else begin
      dma_irq_q1 <= dma_irq;   dma_irq_q2 <= dma_irq_q1;
      uart_irq_q1 <= uart_irq; uart_irq_q2 <= uart_irq_q1;
    end
  end
  assign irq_bus[5:0] = dma_irq_q2;
  assign irq_bus[6] = uart_irq_q2;
  assign irq_bus[31:7] = 26'h0;

  m0_wrap m0_wrap_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .hrdata(hrdata),
    .hready(hready),
    .hresp(hresp),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hburst(),
    .hprot(),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hmastlock(),
    .irq(irq_bus),
    .lockup(lockup)
  );

  ahb2axi #(
    .P_IDW(1)
  ) ahb2axi_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hreadyout(hready),
    .hresp(hresp),
    .awready(awready),
    .awid(awid),
    .awaddr(awaddr),
    .awlen(awlen),
    .awsize(awsize),
    .awburst(awburst),
    .awvalid(awvalid),
    .wready(wready),
    .wdata(wdata),
    .wstrb(wstrb),
    .wlast(wlast),
    .wvalid(wvalid),
    .bid(bid),
    .bresp(bresp),
    .bvalid(bvalid),
    .bready(bready),
    .arid(arid),
    .araddr(araddr),
    .arlen(arlen),
    .arsize(arsize),
    .arburst(arburst),
    .arvalid(arvalid),
    .arready(arready),
    .rid(rid),
    .rdata(rdata),
    .rresp(rresp),
    .rlast(rlast),
    .rvalid(rvalid),
    .rready(rready)
  );

  //bridge master side wires (fast domain)
  wire x_awid, x_awvalid, x_awready;
  wire [31:0]x_awaddr;
  wire [7:0]x_awlen;
  wire [2:0]x_awsize;
  wire [1:0]x_awburst;
  wire x_wvalid, x_wready, x_wlast;
  wire [31:0]x_wdata;
  wire [3:0]x_wstrb;
  wire x_bid, x_bvalid, x_bready;
  wire [1:0]x_bresp;
  wire x_arid, x_arvalid, x_arready;
  wire [31:0]x_araddr;
  wire [7:0]x_arlen;
  wire [2:0]x_arsize;
  wire [1:0]x_arburst;
  wire x_rid, x_rvalid, x_rready, x_rlast;
  wire [31:0]x_rdata;
  wire [1:0]x_rresp;

  //async bridge: cpu domain -> data domain (five-channel async fifo)
  axi_async_bridge #(
    .P_IDW(1)
  ) axi_async_bridge_inst0 (
    .s_clk(clk),
    .s_rst_n(reset_n),
    .s_awvalid(awvalid),
    .s_awready(awready),
    .s_awaddr(awaddr),
    .s_awid(awid),
    .s_awlen(awlen),
    .s_awsize(awsize),
    .s_awburst(awburst),
    .s_wvalid(wvalid),
    .s_wready(wready),
    .s_wdata(wdata),
    .s_wstrb(wstrb),
    .s_wlast(wlast),
    .s_bvalid(bvalid),
    .s_bready(bready),
    .s_bid(bid),
    .s_bresp(bresp),
    .s_arvalid(arvalid),
    .s_arready(arready),
    .s_araddr(araddr),
    .s_arid(arid),
    .s_arlen(arlen),
    .s_arsize(arsize),
    .s_arburst(arburst),
    .s_rvalid(rvalid),
    .s_rready(rready),
    .s_rdata(rdata),
    .s_rid(rid),
    .s_rresp(rresp),
    .s_rlast(rlast),
    .m_clk(clk_fast),
    .m_rst_n(reset_n),
    .m_awvalid(x_awvalid),
    .m_awready(x_awready),
    .m_awaddr(x_awaddr),
    .m_awid(x_awid),
    .m_awlen(x_awlen),
    .m_awsize(x_awsize),
    .m_awburst(x_awburst),
    .m_wvalid(x_wvalid),
    .m_wready(x_wready),
    .m_wdata(x_wdata),
    .m_wstrb(x_wstrb),
    .m_wlast(x_wlast),
    .m_bvalid(x_bvalid),
    .m_bready(x_bready),
    .m_bid(x_bid),
    .m_bresp(x_bresp),
    .m_arvalid(x_arvalid),
    .m_arready(x_arready),
    .m_araddr(x_araddr),
    .m_arid(x_arid),
    .m_arlen(x_arlen),
    .m_arsize(x_arsize),
    .m_arburst(x_arburst),
    .m_rvalid(x_rvalid),
    .m_rready(x_rready),
    .m_rdata(x_rdata),
    .m_rid(x_rid),
    .m_rresp(x_rresp),
    .m_rlast(x_rlast)
  );

  axi_crossbar #(
    .P_IDW(1)
  ) axi_crossbar_inst0 (
    .clk(clk_fast),
    .reset_n(reset_n),
    .s0_awid(x_awid),
    .s0_awaddr(x_awaddr),
    .s0_awlen(x_awlen),
    .s0_awsize(x_awsize),
    .s0_awburst(x_awburst),
    .s0_awvalid(x_awvalid),
    .s0_awready(x_awready),
    .s0_wdata(x_wdata),
    .s0_wstrb(x_wstrb),
    .s0_wlast(x_wlast),
    .s0_wvalid(x_wvalid),
    .s0_wready(x_wready),
    .s0_bid(x_bid),
    .s0_bresp(x_bresp),
    .s0_bvalid(x_bvalid),
    .s0_bready(x_bready),
    .s0_arid(x_arid),
    .s0_araddr(x_araddr),
    .s0_arlen(x_arlen),
    .s0_arsize(x_arsize),
    .s0_arburst(x_arburst),
    .s0_arvalid(x_arvalid),
    .s0_arready(x_arready),
    .s0_rid(x_rid),
    .s0_rdata(x_rdata),
    .s0_rresp(x_rresp),
    .s0_rlast(x_rlast),
    .s0_rvalid(x_rvalid),
    .s0_rready(x_rready),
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

  axi_sram_ctrl #(
    .P_IDW(1),
    .P_SIZE(16384),
    .INIT_FILE(P_INIT_FILE)
  ) axi_sram_ctrl_inst0 (
    .clk(clk_fast),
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
    .P_FIR_SPC(P_FIR_SPC),
    .P_INPUT_SAMPLE_RATE_HZ(50_000_000),
    .P_DATA_FRAC_BITS(15),
    .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
  ) fir_wrap_inst0 (
    .clk(clk_fast),
    .reset_n(reset_n),
    .o_done(fir_done_pulse),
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
  ) dma6_inst0 (
    .clk(clk_fast),
    .reset_n(reset_n),
    .ext_trig(fir_done_pulse),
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

  axi2apb #(
    .P_IDW(1)
  ) axi2apb_inst0 (
    .clk(clk_fast),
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
    .s_rready(m3_rready),
    .psel(a_psel),
    .penable(a_penable),
    .pwrite(a_pwrite),
    .paddr(a_paddr),
    .pwdata(a_pwdata),
    .pstrb(a_pstrb),
    .prdata(a_prdata),
    .pready(a_pready),
    .pslverr(a_pslverr)
  );

  uart #(
    .P_CLK_FRE(130000000),  //115200 -> DIV=1128 (fast domain)
    .P_BAUDRATE(115200)
  ) uart_inst0 (
    .clk(clk_fast),
    .reset_n(reset_n),
    .psel(a_psel),
    .penable(a_penable),
    .pwrite(a_pwrite),
    .paddr(a_paddr),
    .pwdata(a_pwdata),
    .pstrb(a_pstrb),
    .prdata(a_prdata),
    .pready(a_pready),
    .pslverr(a_pslverr),
    .rxd(uart_rxd),
    .txd(uart_txd),
    .irq(uart_irq)
  );

endmodule
