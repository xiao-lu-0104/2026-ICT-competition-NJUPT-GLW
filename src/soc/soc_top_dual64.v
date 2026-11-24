`timescale 1ns/1ps
//dual-clock top, 64-bit data plane: cpu domain (clk) = M0 + ahb2axi (32b, unchanged);
//data domain (clk_fast) = 32b crossbar (CPU traffic only) + axi_merge64 x2 (CPU 32b / DMA 64b)
//+ 64b SRAM + 64b FIR; the 64b DMA master bypasses the crossbar via an address demux.
//domains joined by axi_async_bridge (32b, unchanged) + 2ff irq sync.
module soc_top_dual64 #(
  parameter         P_INIT_FILE   = "none",    //board builds pass the firmware .mem path (64b lines)
  parameter integer P_FIR_SPC     = 4,         //4 = quad FIR core (64-bit stream words); this top requires 4
  parameter integer P_CLK_FAST_HZ = 130_000_000, //uart divisor follows the actual fast-domain clock
  parameter integer P_DATA_DW     = 64,          //64/128, CPU and register traffic remain 32-bit
  parameter integer P_SCHED_EN    = 0            //P05 block scheduler (0 = disabled)
)(
  input   wire  clk,
  input   wire  clk_fast,
  input   wire  reset_n,

  input   wire  uart_rxd,
  output  wire  uart_txd,

  output  wire  lockup
);
  //---- P02: per-domain reset, asynchronous assert / synchronous release ----
  //reset_n comes from the board button and asserts asynchronously in both
  //domains; the RELEASE is re-synchronised per clock so recovery/removal are
  //met and no flop leaves reset in the middle of its clock edge.
  (* ASYNC_REG = "TRUE" *) reg rst_cpu_s1, rst_cpu_s2;
  (* ASYNC_REG = "TRUE" *) reg rst_dat_s1, rst_dat_s2;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin rst_cpu_s1 <= 1'b0; rst_cpu_s2 <= 1'b0; end
    else begin rst_cpu_s1 <= 1'b1; rst_cpu_s2 <= rst_cpu_s1; end
  end
  always @(posedge clk_fast or negedge reset_n) begin
    if (!reset_n) begin rst_dat_s1 <= 1'b0; rst_dat_s2 <= 1'b0; end
    else begin rst_dat_s1 <= 1'b1; rst_dat_s2 <= rst_dat_s1; end
  end
  wire rst_n_cpu = rst_cpu_s2;
  wire rst_n_dat = rst_dat_s2;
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

  //dma master (64-bit)
  wire [31:0]dm_awaddr, dm_araddr;
  wire [P_DATA_DW-1:0]dm_wdata, dm_rdata;
  wire [7:0]dm_awlen, dm_arlen;
  wire [P_DATA_DW/8-1:0]dm_wstrb;
  wire [2:0]dm_awsize, dm_arsize;
  wire [1:0]dm_awburst, dm_arburst, dm_bresp, dm_rresp;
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

  //P05 block scheduler <-> DMA virtual channel
  wire        sc_req;
  wire [31:0] sc_src, sc_dst, sc_len, sc_ctrl;
  wire        sc_ready, sc_done, sc_err;

  //interrupts: dma/uart live in the fast domain -> 2ff sync into the cpu domain.
  //dma6 registers its irq in the source domain and uart presents a registered
  //flag, so the first sync stage never samples a combinational net (CDC-10).
  (* ASYNC_REG = "TRUE" *) reg [5:0] dma_irq_q1, dma_irq_q2;
  (* ASYNC_REG = "TRUE" *) reg       uart_irq_q1, uart_irq_q2;
  always @(posedge clk) begin
    if (!rst_n_cpu) begin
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
    .reset_n(rst_n_cpu),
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
    .reset_n(rst_n_cpu),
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
    .s_rst_n(rst_n_cpu),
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
    .m_rst_n(rst_n_dat),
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
    .reset_n(rst_n_dat),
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
    .s1_awid(1'b0),
    .s1_awaddr(32'h0),
    .s1_awlen(8'd0),
    .s1_awsize(3'b010),
    .s1_awburst(2'b01),
    .s1_awvalid(1'b0),
    .s1_awready(),
    .s1_wdata(32'h0),
    .s1_wstrb(4'h0),
    .s1_wlast(1'b0),
    .s1_wvalid(1'b0),
    .s1_wready(),
    .s1_bid(),
    .s1_bresp(),
    .s1_bvalid(),
    .s1_bready(1'b0),
    .s1_arid(1'b0),
    .s1_araddr(32'h0),
    .s1_arlen(8'd0),
    .s1_arsize(3'b010),
    .s1_arburst(2'b01),
    .s1_arvalid(1'b0),
    .s1_arready(),
    .s1_rid(),
    .s1_rdata(),
    .s1_rresp(),
    .s1_rlast(),
    .s1_rvalid(),
    .s1_rready(1'b0),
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

  //---- 64-bit data plane ----------------------------------------------------
  //crossbar m0/m1 (32b, CPU traffic) feed the A ports of two merges; the 64b DMA
  //feeds the B ports through an address demux (SRAM 0x0000_xxxx / FIR 0x4000_0xxx
  //or 0x4000_2xxx / anything else -> immediate SLVERR so a stray DMA cannot hang).
  wire dm_aw_sel_sram = (dm_awaddr[31:16] == 16'h0000);
  wire dm_aw_sel_fir  = (dm_awaddr[31:12] == 20'h40000) || (dm_awaddr[31:12] == 20'h40002);
  wire dm_ar_sel_sram = (dm_araddr[31:16] == 16'h0000);
  wire dm_ar_sel_fir  = (dm_araddr[31:12] == 20'h40000) || (dm_araddr[31:12] == 20'h40002);

  reg dm_w_fir_q, dm_w_sram_q, dm_w_busy;
  reg dm_r_fir_q, dm_r_sram_q, dm_r_busy;
  reg dm_werr_act, dm_werr_b;
  reg dm_rerr_act;

  // P02: DMA route ownership must not move BRAM addresses between clocks.
  always @(posedge clk_fast) begin
    if (!rst_n_dat) begin
      dm_w_fir_q <= 1'b0; dm_w_sram_q <= 1'b0; dm_w_busy <= 1'b0;
      dm_r_fir_q <= 1'b0; dm_r_sram_q <= 1'b0; dm_r_busy <= 1'b0;
      dm_werr_act <= 1'b0; dm_werr_b <= 1'b0; dm_rerr_act <= 1'b0;
    end else begin
      if (dm_awvalid && dm_awready && !dm_w_busy) begin
        dm_w_fir_q <= dm_aw_sel_fir; dm_w_sram_q <= dm_aw_sel_sram; dm_w_busy <= 1'b1;
        dm_werr_act <= !(dm_aw_sel_fir || dm_aw_sel_sram);
      end
      if (dm_w_busy && dm_bvalid && dm_bready) dm_w_busy <= 1'b0;
      if (dm_werr_act && dm_wvalid && dm_wready && dm_wlast) begin
        dm_werr_act <= 1'b0; dm_werr_b <= 1'b1;
      end
      if (dm_werr_b && dm_bready) dm_werr_b <= 1'b0;
      if (dm_arvalid && dm_arready && !dm_r_busy) begin
        dm_r_fir_q <= dm_ar_sel_fir; dm_r_sram_q <= dm_ar_sel_sram; dm_r_busy <= 1'b1;
        dm_rerr_act <= !(dm_ar_sel_fir || dm_ar_sel_sram);
      end
      if (dm_r_busy && dm_rvalid && dm_rready && dm_rlast) dm_r_busy <= 1'b0;   //must be the LAST beat (rlast)
      if (dm_rerr_act && dm_rvalid && dm_rready) dm_rerr_act <= 1'b0;
    end
  end

  //merge b-side wires (DMA)
  wire mb0_awvalid, mb0_awready, mb0_bvalid, mb0_bready, mb0_wvalid, mb0_wready, mb0_wlast, mb0_arvalid, mb0_arready, mb0_rvalid, mb0_rready, mb0_rlast;
  wire [P_DATA_DW-1:0] mb0_wdata, mb0_rdata;
  wire [7:0] mb0_awlen, mb0_arlen;
  wire [P_DATA_DW/8-1:0] mb0_wstrb;
  wire [31:0] mb0_awaddr, mb0_araddr;
  wire [2:0]  mb0_awsize, mb0_arsize;
  wire [1:0]  mb0_awburst, mb0_arburst, mb0_bresp, mb0_rresp;
  wire [0:0]  mb0_awid, mb0_bid, mb0_arid, mb0_rid;
  wire mb1_awvalid, mb1_awready, mb1_bvalid, mb1_bready, mb1_wvalid, mb1_wready, mb1_wlast, mb1_arvalid, mb1_arready, mb1_rvalid, mb1_rready, mb1_rlast;
  wire [P_DATA_DW-1:0] mb1_wdata, mb1_rdata;
  wire [7:0] mb1_awlen, mb1_arlen;
  wire [P_DATA_DW/8-1:0] mb1_wstrb;
  wire [31:0] mb1_awaddr, mb1_araddr;
  wire [2:0]  mb1_awsize, mb1_arsize;
  wire [1:0]  mb1_awburst, mb1_arburst, mb1_bresp, mb1_rresp;
  wire [0:0]  mb1_awid, mb1_bid, mb1_arid, mb1_rid;

  //DMA -> merge b-side routing
  assign mb0_awvalid = dm_awvalid && !dm_w_busy && dm_aw_sel_sram;
  assign mb0_awid    = dm_awid;
  assign mb0_awaddr  = dm_awaddr;
  assign mb0_awlen   = dm_awlen;
  assign mb0_awsize  = dm_awsize;
  assign mb0_awburst = dm_awburst;
  assign mb0_wvalid  = dm_wvalid && dm_w_busy && dm_w_sram_q;
  assign mb0_wdata   = dm_wdata;
  assign mb0_wstrb   = dm_wstrb;
  assign mb0_wlast   = dm_wlast;
  assign mb0_bready  = dm_bready && dm_w_sram_q;
  assign mb0_arvalid = dm_arvalid && !dm_r_busy && dm_ar_sel_sram;
  assign mb0_arid    = dm_arid;
  assign mb0_araddr  = dm_araddr;
  assign mb0_arlen   = dm_arlen;
  assign mb0_arsize  = dm_arsize;
  assign mb0_arburst = dm_arburst;
  assign mb0_rready  = dm_rready && dm_r_busy && dm_r_sram_q;

  assign mb1_awvalid = dm_awvalid && !dm_w_busy && dm_aw_sel_fir;
  assign mb1_awid    = dm_awid;
  assign mb1_awaddr  = dm_awaddr;
  assign mb1_awlen   = dm_awlen;
  assign mb1_awsize  = dm_awsize;
  assign mb1_awburst = dm_awburst;
  assign mb1_wvalid  = dm_wvalid && dm_w_busy && dm_w_fir_q;
  assign mb1_wdata   = dm_wdata;
  assign mb1_wstrb   = dm_wstrb;
  assign mb1_wlast   = dm_wlast;
  assign mb1_bready  = dm_bready && dm_w_fir_q;
  assign mb1_arvalid = dm_arvalid && !dm_r_busy && dm_ar_sel_fir;
  assign mb1_arid    = dm_arid;
  assign mb1_araddr  = dm_araddr;
  assign mb1_arlen   = dm_arlen;
  assign mb1_arsize  = dm_arsize;
  assign mb1_arburst = dm_arburst;
  assign mb1_rready  = dm_rready && dm_r_busy && dm_r_fir_q;

  //responses back to the DMA
  assign dm_awready = dm_aw_sel_sram ? mb0_awready : dm_aw_sel_fir ? mb1_awready : 1'b1;
  assign dm_arready = dm_ar_sel_sram ? mb0_arready : dm_ar_sel_fir ? mb1_arready : 1'b1;
  assign dm_wready  = dm_werr_act ? 1'b1 :
                      dm_w_busy ? (dm_w_sram_q ? mb0_wready : mb1_wready) : 1'b0;
  assign dm_bvalid  = dm_werr_b ? 1'b1 :
                      dm_w_busy ? (dm_w_sram_q ? mb0_bvalid : mb1_bvalid) : 1'b0;
  assign dm_bresp   = dm_werr_b ? 2'b10 : (dm_w_sram_q ? mb0_bresp : mb1_bresp);
  assign dm_bid     = dm_w_sram_q ? mb0_bid : mb1_bid;
  assign dm_rvalid  = dm_rerr_act ? 1'b1 :
                      dm_r_busy ? (dm_r_sram_q ? mb0_rvalid : mb1_rvalid) : 1'b0;
  assign dm_rdata   = dm_r_sram_q ? mb0_rdata : mb1_rdata;
  assign dm_rid     = dm_r_sram_q ? mb0_rid : mb1_rid;
  assign dm_rresp   = dm_rerr_act ? 2'b10 : (dm_r_sram_q ? mb0_rresp : mb1_rresp);
  assign dm_rlast   = dm_rerr_act ? 1'b1 : (dm_r_sram_q ? mb0_rlast : mb1_rlast);

  //merge s-side wires (64b to SRAM / FIR)
  wire sm0_awvalid, sm0_awready, sm0_bvalid, sm0_bready, sm0_wvalid, sm0_wready, sm0_wlast, sm0_arvalid, sm0_arready, sm0_rvalid, sm0_rready, sm0_rlast;
  wire [P_DATA_DW-1:0] sm0_wdata, sm0_rdata;
  wire [7:0] sm0_awlen, sm0_arlen;
  wire [P_DATA_DW/8-1:0] sm0_wstrb;
  wire [31:0] sm0_awaddr, sm0_araddr;
  wire [2:0]  sm0_awsize, sm0_arsize;
  wire [1:0]  sm0_awburst, sm0_arburst, sm0_bresp, sm0_rresp;
  wire [0:0]  sm0_awid, sm0_bid, sm0_arid, sm0_rid;
  wire sm1_awvalid, sm1_awready, sm1_bvalid, sm1_bready, sm1_wvalid, sm1_wready, sm1_wlast, sm1_arvalid, sm1_arready, sm1_rvalid, sm1_rready, sm1_rlast;
  wire [P_DATA_DW-1:0] sm1_wdata, sm1_rdata;
  wire [7:0] sm1_awlen, sm1_arlen;
  wire [P_DATA_DW/8-1:0] sm1_wstrb;
  wire [31:0] sm1_awaddr, sm1_araddr;
  wire [2:0]  sm1_awsize, sm1_arsize;
  wire [1:0]  sm1_awburst, sm1_arburst, sm1_bresp, sm1_rresp;
  wire [0:0]  sm1_awid, sm1_bid, sm1_arid, sm1_rid;

  axi_merge64 #(.P_IDW(1), .P_DW(P_DATA_DW)) axi_merge64_sram (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
    .a_awid(m0_awid), .a_awaddr(m0_awaddr), .a_awlen(m0_awlen), .a_awsize(m0_awsize), .a_awburst(m0_awburst),
    .a_awvalid(m0_awvalid), .a_awready(m0_awready),
    .a_wdata(m0_wdata), .a_wstrb(m0_wstrb), .a_wlast(m0_wlast), .a_wvalid(m0_wvalid), .a_wready(m0_wready),
    .a_bid(m0_bid), .a_bresp(m0_bresp), .a_bvalid(m0_bvalid), .a_bready(m0_bready),
    .a_arid(m0_arid), .a_araddr(m0_araddr), .a_arlen(m0_arlen), .a_arsize(m0_arsize), .a_arburst(m0_arburst),
    .a_arvalid(m0_arvalid), .a_arready(m0_arready),
    .a_rid(m0_rid), .a_rdata(m0_rdata), .a_rresp(m0_rresp), .a_rlast(m0_rlast), .a_rvalid(m0_rvalid), .a_rready(m0_rready),
    .b_awid(mb0_awid), .b_awaddr(mb0_awaddr), .b_awlen(mb0_awlen), .b_awsize(mb0_awsize), .b_awburst(mb0_awburst),
    .b_awvalid(mb0_awvalid), .b_awready(mb0_awready),
    .b_wdata(mb0_wdata), .b_wstrb(mb0_wstrb), .b_wlast(mb0_wlast), .b_wvalid(mb0_wvalid), .b_wready(mb0_wready),
    .b_bid(mb0_bid), .b_bresp(mb0_bresp), .b_bvalid(mb0_bvalid), .b_bready(mb0_bready),
    .b_arid(mb0_arid), .b_araddr(mb0_araddr), .b_arlen(mb0_arlen), .b_arsize(mb0_arsize), .b_arburst(mb0_arburst),
    .b_arvalid(mb0_arvalid), .b_arready(mb0_arready),
    .b_rid(mb0_rid), .b_rdata(mb0_rdata), .b_rresp(mb0_rresp), .b_rlast(mb0_rlast), .b_rvalid(mb0_rvalid), .b_rready(mb0_rready),
    .s_awid(sm0_awid), .s_awaddr(sm0_awaddr), .s_awlen(sm0_awlen), .s_awsize(sm0_awsize), .s_awburst(sm0_awburst),
    .s_awvalid(sm0_awvalid), .s_awready(sm0_awready),
    .s_wdata(sm0_wdata), .s_wstrb(sm0_wstrb), .s_wlast(sm0_wlast), .s_wvalid(sm0_wvalid), .s_wready(sm0_wready),
    .s_bid(sm0_bid), .s_bresp(sm0_bresp), .s_bvalid(sm0_bvalid), .s_bready(sm0_bready),
    .s_arid(sm0_arid), .s_araddr(sm0_araddr), .s_arlen(sm0_arlen), .s_arsize(sm0_arsize), .s_arburst(sm0_arburst),
    .s_arvalid(sm0_arvalid), .s_arready(sm0_arready),
    .s_rid(sm0_rid), .s_rdata(sm0_rdata), .s_rresp(sm0_rresp), .s_rlast(sm0_rlast), .s_rvalid(sm0_rvalid), .s_rready(sm0_rready)
  );

  axi_merge64 #(.P_IDW(1), .P_DW(P_DATA_DW)) axi_merge64_fir (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
    .a_awid(m1_awid), .a_awaddr(m1_awaddr), .a_awlen(m1_awlen), .a_awsize(m1_awsize), .a_awburst(m1_awburst),
    .a_awvalid(m1_awvalid), .a_awready(m1_awready),
    .a_wdata(m1_wdata), .a_wstrb(m1_wstrb), .a_wlast(m1_wlast), .a_wvalid(m1_wvalid), .a_wready(m1_wready),
    .a_bid(m1_bid), .a_bresp(m1_bresp), .a_bvalid(m1_bvalid), .a_bready(m1_bready),
    .a_arid(m1_arid), .a_araddr(m1_araddr), .a_arlen(m1_arlen), .a_arsize(m1_arsize), .a_arburst(m1_arburst),
    .a_arvalid(m1_arvalid), .a_arready(m1_arready),
    .a_rid(m1_rid), .a_rdata(m1_rdata), .a_rresp(m1_rresp), .a_rlast(m1_rlast), .a_rvalid(m1_rvalid), .a_rready(m1_rready),
    .b_awid(mb1_awid), .b_awaddr(mb1_awaddr), .b_awlen(mb1_awlen), .b_awsize(mb1_awsize), .b_awburst(mb1_awburst),
    .b_awvalid(mb1_awvalid), .b_awready(mb1_awready),
    .b_wdata(mb1_wdata), .b_wstrb(mb1_wstrb), .b_wlast(mb1_wlast), .b_wvalid(mb1_wvalid), .b_wready(mb1_wready),
    .b_bid(mb1_bid), .b_bresp(mb1_bresp), .b_bvalid(mb1_bvalid), .b_bready(mb1_bready),
    .b_arid(mb1_arid), .b_araddr(mb1_araddr), .b_arlen(mb1_arlen), .b_arsize(mb1_arsize), .b_arburst(mb1_arburst),
    .b_arvalid(mb1_arvalid), .b_arready(mb1_arready),
    .b_rid(mb1_rid), .b_rdata(mb1_rdata), .b_rresp(mb1_rresp), .b_rlast(mb1_rlast), .b_rvalid(mb1_rvalid), .b_rready(mb1_rready),
    .s_awid(sm1_awid), .s_awaddr(sm1_awaddr), .s_awlen(sm1_awlen), .s_awsize(sm1_awsize), .s_awburst(sm1_awburst),
    .s_awvalid(sm1_awvalid), .s_awready(sm1_awready),
    .s_wdata(sm1_wdata), .s_wstrb(sm1_wstrb), .s_wlast(sm1_wlast), .s_wvalid(sm1_wvalid), .s_wready(sm1_wready),
    .s_bid(sm1_bid), .s_bresp(sm1_bresp), .s_bvalid(sm1_bvalid), .s_bready(sm1_bready),
    .s_arid(sm1_arid), .s_araddr(sm1_araddr), .s_arlen(sm1_arlen), .s_arsize(sm1_arsize), .s_arburst(sm1_arburst),
    .s_arvalid(sm1_arvalid), .s_arready(sm1_arready),
    .s_rid(sm1_rid), .s_rdata(sm1_rdata), .s_rresp(sm1_rresp), .s_rlast(sm1_rlast), .s_rvalid(sm1_rvalid), .s_rready(sm1_rready)
  );

  axi_sram_ctrl #(
    .P_IDW(1),
    .P_DW(P_DATA_DW),
    .P_SIZE(65536/(P_DATA_DW/8)),
    .INIT_FILE(P_INIT_FILE)
  ) axi_sram_ctrl_inst0 (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
    .s_awid(sm0_awid),
    .s_awaddr(sm0_awaddr),
    .s_awlen(sm0_awlen),
    .s_awsize(sm0_awsize),
    .s_awburst(sm0_awburst),
    .s_awvalid(sm0_awvalid),
    .s_awready(sm0_awready),
    .s_wdata(sm0_wdata),
    .s_wstrb(sm0_wstrb),
    .s_wlast(sm0_wlast),
    .s_wvalid(sm0_wvalid),
    .s_wready(sm0_wready),
    .s_bid(sm0_bid),
    .s_bresp(sm0_bresp),
    .s_bvalid(sm0_bvalid),
    .s_bready(sm0_bready),
    .s_arid(sm0_arid),
    .s_araddr(sm0_araddr),
    .s_arlen(sm0_arlen),
    .s_arsize(sm0_arsize),
    .s_arburst(sm0_arburst),
    .s_arvalid(sm0_arvalid),
    .s_arready(sm0_arready),
    .s_rid(sm0_rid),
    .s_rdata(sm0_rdata),
    .s_rresp(sm0_rresp),
    .s_rlast(sm0_rlast),
    .s_rvalid(sm0_rvalid),
    .s_rready(sm0_rready)
  );

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
    .P_FIR_SPC(P_FIR_SPC),
    .P_SCHED_EN(P_SCHED_EN),
    .P_DW(P_DATA_DW),
    .P_INPUT_SAMPLE_RATE_HZ(50_000_000),
    .P_DATA_FRAC_BITS(15),
    .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
  ) fir_wrap_inst0 (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
    .o_done(fir_done_pulse),
    .s_awid(sm1_awid),
    .s_awaddr(sm1_awaddr),
    .s_awlen(sm1_awlen),
    .s_awsize(sm1_awsize),
    .s_awburst(sm1_awburst),
    .s_awvalid(sm1_awvalid),
    .s_awready(sm1_awready),
    .s_wdata(sm1_wdata),
    .s_wstrb(sm1_wstrb),
    .s_wlast(sm1_wlast),
    .s_wvalid(sm1_wvalid),
    .s_wready(sm1_wready),
    .s_bid(sm1_bid),
    .s_bresp(sm1_bresp),
    .s_bvalid(sm1_bvalid),
    .s_bready(sm1_bready),
    .s_arid(sm1_arid),
    .s_araddr(sm1_araddr),
    .s_arlen(sm1_arlen),
    .s_arsize(sm1_arsize),
    .s_arburst(sm1_arburst),
    .s_arvalid(sm1_arvalid),
    .s_arready(sm1_arready),
    .s_rid(sm1_rid),
    .s_rdata(sm1_rdata),
    .s_rresp(sm1_rresp),
    .s_rlast(sm1_rlast),
    .s_rvalid(sm1_rvalid),
    .s_rready(sm1_rready),
    .sc_req(sc_req),
    .sc_src(sc_src),
    .sc_dst(sc_dst),
    .sc_len(sc_len),
    .sc_ctrl(sc_ctrl),
    .sc_ready(sc_ready),
    .sc_done(sc_done),
    .sc_err(sc_err)
  );

  dma6 #(
    .P_IDW(1),
    .P_MDW(P_DATA_DW)
  ) dma6_inst0 (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
    .ext_trig(fir_done_pulse),
    .irq(dma_irq),
    .sc_req(sc_req),
    .sc_src(sc_src),
    .sc_dst(sc_dst),
    .sc_len(sc_len),
    .sc_ctrl(sc_ctrl),
    .sc_ready(sc_ready),
    .sc_done(sc_done),
    .sc_err(sc_err),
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
    .reset_n(rst_n_dat),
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
    .P_CLK_FRE(P_CLK_FAST_HZ),  //115200 -> DIV=1128 @130MHz, 1093 @126MHz (fast domain)
    .P_BAUDRATE(115200)
  ) uart_inst0 (
    .clk(clk_fast),
    .reset_n(rst_n_dat),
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
