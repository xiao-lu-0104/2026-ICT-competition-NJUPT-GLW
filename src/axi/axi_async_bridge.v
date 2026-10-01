`timescale 1ns/1ps
//axi4 async bridge: five-channel async fifo crossing (aw/w/b/ar/r)
//s_ side = slave port (local domain, s_clk)   m_ side = master port (remote domain, m_clk)
//m_ side presents the same transaction stream to a remote crossbar/slave set
module axi_async_bridge #(
  parameter integer P_IDW      = 1,
  parameter integer P_AW_ABITS = 3,          //8 command slots
  parameter integer P_W_ABITS  = 4,          //16 data beats
  parameter integer P_B_ABITS  = 3,
  parameter integer P_AR_ABITS = 3,
  parameter integer P_R_ABITS  = 4
)(
  //slave side (s_clk domain)
  input  wire             s_clk,
  input  wire             s_rst_n,
  input  wire             s_awvalid,
  output wire             s_awready,
  input  wire [31:0]      s_awaddr,
  input  wire [P_IDW-1:0] s_awid,
  input  wire [7:0]       s_awlen,
  input  wire [2:0]       s_awsize,
  input  wire [1:0]       s_awburst,
  input  wire             s_wvalid,
  output wire             s_wready,
  input  wire [31:0]      s_wdata,
  input  wire [3:0]       s_wstrb,
  input  wire             s_wlast,
  output wire             s_bvalid,
  input  wire             s_bready,
  output wire [P_IDW-1:0] s_bid,
  output wire [1:0]       s_bresp,
  input  wire             s_arvalid,
  output wire             s_arready,
  input  wire [31:0]      s_araddr,
  input  wire [P_IDW-1:0] s_arid,
  input  wire [7:0]       s_arlen,
  input  wire [2:0]       s_arsize,
  input  wire [1:0]       s_arburst,
  output wire             s_rvalid,
  input  wire             s_rready,
  output wire [31:0]      s_rdata,
  output wire [P_IDW-1:0] s_rid,
  output wire [1:0]       s_rresp,
  output wire             s_rlast,
  //master side (m_clk domain)
  input  wire             m_clk,
  input  wire             m_rst_n,
  output wire             m_awvalid,
  input  wire             m_awready,
  output wire [31:0]      m_awaddr,
  output wire [P_IDW-1:0] m_awid,
  output wire [7:0]       m_awlen,
  output wire [2:0]       m_awsize,
  output wire [1:0]       m_awburst,
  output wire             m_wvalid,
  input  wire             m_wready,
  output wire [31:0]      m_wdata,
  output wire [3:0]       m_wstrb,
  output wire             m_wlast,
  input  wire             m_bvalid,
  output wire             m_bready,
  input  wire [P_IDW-1:0] m_bid,
  input  wire [1:0]       m_bresp,
  output wire             m_arvalid,
  input  wire             m_arready,
  output wire [31:0]      m_araddr,
  output wire [P_IDW-1:0] m_arid,
  output wire [7:0]       m_arlen,
  output wire [2:0]       m_arsize,
  output wire [1:0]       m_arburst,
  input  wire             m_rvalid,
  output wire             m_rready,
  input  wire [31:0]      m_rdata,
  input  wire [P_IDW-1:0] m_rid,
  input  wire [1:0]       m_rresp,
  input  wire             m_rlast
);

  localparam integer LP_AWW = 45 + P_IDW;    //{addr32,id,len8,size3,burst2}
  localparam integer LP_RW  = 35 + P_IDW;    //{data32,id,resp2,last}

  //fifo data: separate push/pop nets per channel
  wire [LP_AWW-1:0] aw_push_d, aw_pop_d;
  wire [36:0]       w_push_d,  w_pop_d;
  wire [P_IDW+1:0]  b_push_d,  b_pop_d;
  wire [LP_AWW-1:0] ar_push_d, ar_pop_d;
  wire [LP_RW-1:0]  r_push_d,  r_pop_d;

  wire aw_full, aw_empty, w_full, w_empty, b_full, b_empty, ar_full, ar_empty, r_full, r_empty;

  //w-open gate: data beats only drain after their aw has been accepted downstream
  reg [3:0] m_aw_acc, m_w_lst;
  always @(posedge m_clk) begin
    if (!m_rst_n) begin
      m_aw_acc <= 4'd0;
      m_w_lst  <= 4'd0;
    end else begin
      if (m_awvalid && m_awready) m_aw_acc <= m_aw_acc + 4'd1;
      if (m_wvalid && m_wready && m_wlast) m_w_lst <= m_w_lst + 4'd1;
    end
  end

  //aw channel: s -> m
  assign s_awready = !aw_full;
  assign m_awvalid = !aw_empty;
  assign aw_push_d = {s_awaddr, s_awid, s_awlen, s_awsize, s_awburst};
  assign {m_awaddr, m_awid, m_awlen, m_awsize, m_awburst} = aw_pop_d;
  async_fifo #(.P_WIDTH(LP_AWW), .P_ABITS(P_AW_ABITS)) u_aw (
    .w_clk(s_clk), .w_rst_n(s_rst_n),
    .w_push(s_awvalid && s_awready), .w_full(aw_full), .w_data(aw_push_d),
    .r_clk(m_clk), .r_rst_n(m_rst_n),
    .r_pop(m_awvalid && m_awready), .r_empty(aw_empty), .r_data(aw_pop_d)
  );

  //w channel: s -> m
  assign s_wready = !w_full;
  assign m_wvalid = !w_empty && (m_aw_acc != m_w_lst);
  assign w_push_d = {s_wdata, s_wstrb, s_wlast};
  assign {m_wdata, m_wstrb, m_wlast} = w_pop_d;
  async_fifo #(.P_WIDTH(37), .P_ABITS(P_W_ABITS)) u_w (
    .w_clk(s_clk), .w_rst_n(s_rst_n),
    .w_push(s_wvalid && s_wready), .w_full(w_full), .w_data(w_push_d),
    .r_clk(m_clk), .r_rst_n(m_rst_n),
    .r_pop(m_wvalid && m_wready), .r_empty(w_empty), .r_data(w_pop_d)
  );

  //b channel: m -> s
  assign m_bready = !b_full;
  assign s_bvalid = !b_empty;
  assign b_push_d = {m_bid, m_bresp};
  assign {s_bid, s_bresp} = b_pop_d;
  async_fifo #(.P_WIDTH(P_IDW+2), .P_ABITS(P_B_ABITS)) u_b (
    .w_clk(m_clk), .w_rst_n(m_rst_n),
    .w_push(m_bvalid && m_bready), .w_full(b_full), .w_data(b_push_d),
    .r_clk(s_clk), .r_rst_n(s_rst_n),
    .r_pop(s_bvalid && s_bready), .r_empty(b_empty), .r_data(b_pop_d)
  );

  //ar channel: s -> m
  assign s_arready = !ar_full;
  assign m_arvalid = !ar_empty;
  assign ar_push_d = {s_araddr, s_arid, s_arlen, s_arsize, s_arburst};
  assign {m_araddr, m_arid, m_arlen, m_arsize, m_arburst} = ar_pop_d;
  async_fifo #(.P_WIDTH(LP_AWW), .P_ABITS(P_AR_ABITS)) u_ar (
    .w_clk(s_clk), .w_rst_n(s_rst_n),
    .w_push(s_arvalid && s_arready), .w_full(ar_full), .w_data(ar_push_d),
    .r_clk(m_clk), .r_rst_n(m_rst_n),
    .r_pop(m_arvalid && m_arready), .r_empty(ar_empty), .r_data(ar_pop_d)
  );

  //r channel: m -> s
  assign m_rready = !r_full;
  assign s_rvalid = !r_empty;
  assign r_push_d = {m_rdata, m_rid, m_rresp, m_rlast};
  assign {s_rdata, s_rid, s_rresp, s_rlast} = r_pop_d;
  async_fifo #(.P_WIDTH(LP_RW), .P_ABITS(P_R_ABITS)) u_r (
    .w_clk(m_clk), .w_rst_n(m_rst_n),
    .w_push(m_rvalid && m_rready), .w_full(r_full), .w_data(r_push_d),
    .r_clk(s_clk), .r_rst_n(s_rst_n),
    .r_pop(s_rvalid && s_rready), .r_empty(r_empty), .r_data(r_pop_d)
  );

endmodule
