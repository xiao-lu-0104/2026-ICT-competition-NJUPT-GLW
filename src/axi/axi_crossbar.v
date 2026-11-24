`timescale 1ns/1ps
// P02: domain reset is sampled on clk for all local transaction state.
// Shared system reset flushes masters/slaves together; hold across a clock edge.
// This prevents reset assertion asynchronously changing BRAM address/control.

module axi_crossbar #(
  parameter   integer P_IDW = 1
) (
  input   wire             clk,
  input   wire             reset_n,

  //s0
  input   wire [P_IDW-1:0] s0_awid,
  input   wire [31:0]      s0_awaddr,
  input   wire [7:0]       s0_awlen,
  input   wire [2:0]       s0_awsize,
  input   wire [1:0]       s0_awburst,
  input   wire             s0_awvalid,
  output  wire             s0_awready,
  input   wire [31:0]      s0_wdata,
  input   wire [3:0]       s0_wstrb,
  input   wire             s0_wlast,
  input   wire             s0_wvalid,
  output  wire             s0_wready,
  output  wire [P_IDW-1:0] s0_bid,
  output  wire [1:0]       s0_bresp,
  output  wire             s0_bvalid,
  input   wire             s0_bready,
  input   wire [P_IDW-1:0] s0_arid,
  input   wire [31:0]      s0_araddr,
  input   wire [7:0]       s0_arlen,
  input   wire [2:0]       s0_arsize,
  input   wire [1:0]       s0_arburst,
  input   wire             s0_arvalid,
  output  wire             s0_arready,
  output  wire [P_IDW-1:0] s0_rid,
  output  wire [31:0]      s0_rdata,
  output  wire [1:0]       s0_rresp,
  output  wire             s0_rlast,
  output  wire             s0_rvalid,
  input   wire             s0_rready,

  //s1
  input   wire [P_IDW-1:0] s1_awid,
  input   wire [31:0]      s1_awaddr,
  input   wire [7:0]       s1_awlen,
  input   wire [2:0]       s1_awsize,
  input   wire [1:0]       s1_awburst,
  input   wire             s1_awvalid,
  output  wire             s1_awready,
  input   wire [31:0]      s1_wdata,
  input   wire [3:0]       s1_wstrb,
  input   wire             s1_wlast,
  input   wire             s1_wvalid,
  output  wire             s1_wready,
  output  wire [P_IDW-1:0] s1_bid,
  output  wire [1:0]       s1_bresp,
  output  wire             s1_bvalid,
  input   wire             s1_bready,
  input   wire [P_IDW-1:0] s1_arid,
  input   wire [31:0]      s1_araddr,
  input   wire [7:0]       s1_arlen,
  input   wire [2:0]       s1_arsize,
  input   wire [1:0]       s1_arburst,
  input   wire             s1_arvalid,
  output  wire             s1_arready,
  output  wire [P_IDW-1:0] s1_rid,
  output  wire [31:0]      s1_rdata,
  output  wire [1:0]       s1_rresp,
  output  wire             s1_rlast,
  output  wire             s1_rvalid,
  input   wire             s1_rready,

  //m0
  output  wire [P_IDW-1:0] m0_awid,
  output  wire [31:0]      m0_awaddr,
  output  wire [7:0]       m0_awlen,
  output  wire [2:0]       m0_awsize,
  output  wire [1:0]       m0_awburst,
  output  wire             m0_awvalid,
  input   wire             m0_awready,
  output  wire [31:0]      m0_wdata,
  output  wire [3:0]       m0_wstrb,
  output  wire             m0_wlast,
  output  wire             m0_wvalid,
  input   wire             m0_wready,
  input   wire [P_IDW-1:0] m0_bid,
  input   wire [1:0]       m0_bresp,
  input   wire             m0_bvalid,
  output  wire             m0_bready,
  output  wire [P_IDW-1:0] m0_arid,
  output  wire [31:0]      m0_araddr,
  output  wire [7:0]       m0_arlen,
  output  wire [2:0]       m0_arsize,
  output  wire [1:0]       m0_arburst,
  output  wire             m0_arvalid,
  input   wire             m0_arready,
  input   wire [P_IDW-1:0] m0_rid,
  input   wire [31:0]      m0_rdata,
  input   wire [1:0]       m0_rresp,
  input   wire             m0_rlast,
  input   wire             m0_rvalid,
  output  wire             m0_rready,

  //m1
  output  wire [P_IDW-1:0] m1_awid,
  output  wire [31:0]      m1_awaddr,
  output  wire [7:0]       m1_awlen,
  output  wire [2:0]       m1_awsize,
  output  wire [1:0]       m1_awburst,
  output  wire             m1_awvalid,
  input   wire             m1_awready,
  output  wire [31:0]      m1_wdata,
  output  wire [3:0]       m1_wstrb,
  output  wire             m1_wlast,
  output  wire             m1_wvalid,
  input   wire             m1_wready,
  input   wire [P_IDW-1:0] m1_bid,
  input   wire [1:0]       m1_bresp,
  input   wire             m1_bvalid,
  output  wire             m1_bready,
  output  wire [P_IDW-1:0] m1_arid,
  output  wire [31:0]      m1_araddr,
  output  wire [7:0]       m1_arlen,
  output  wire [2:0]       m1_arsize,
  output  wire [1:0]       m1_arburst,
  output  wire             m1_arvalid,
  input   wire             m1_arready,
  input   wire [P_IDW-1:0] m1_rid,
  input   wire [31:0]      m1_rdata,
  input   wire [1:0]       m1_rresp,
  input   wire             m1_rlast,
  input   wire             m1_rvalid,
  output  wire             m1_rready,

  //m2
  output  wire [P_IDW-1:0] m2_awid,
  output  wire [31:0]      m2_awaddr,
  output  wire [7:0]       m2_awlen,
  output  wire [2:0]       m2_awsize,
  output  wire [1:0]       m2_awburst,
  output  wire             m2_awvalid,
  input   wire             m2_awready,
  output  wire [31:0]      m2_wdata,
  output  wire [3:0]       m2_wstrb,
  output  wire             m2_wlast,
  output  wire             m2_wvalid,
  input   wire             m2_wready,
  input   wire [P_IDW-1:0] m2_bid,
  input   wire [1:0]       m2_bresp,
  input   wire             m2_bvalid,
  output  wire             m2_bready,
  output  wire [P_IDW-1:0] m2_arid,
  output  wire [31:0]      m2_araddr,
  output  wire [7:0]       m2_arlen,
  output  wire [2:0]       m2_arsize,
  output  wire [1:0]       m2_arburst,
  output  wire             m2_arvalid,
  input   wire             m2_arready,
  input   wire [P_IDW-1:0] m2_rid,
  input   wire [31:0]      m2_rdata,
  input   wire [1:0]       m2_rresp,
  input   wire             m2_rlast,
  input   wire             m2_rvalid,
  output  wire             m2_rready,

  //m3
  output  wire [P_IDW-1:0] m3_awid,
  output  wire [31:0]      m3_awaddr,
  output  wire [7:0]       m3_awlen,
  output  wire [2:0]       m3_awsize,
  output  wire [1:0]       m3_awburst,
  output  wire             m3_awvalid,
  input   wire             m3_awready,
  output  wire [31:0]      m3_wdata,
  output  wire [3:0]       m3_wstrb,
  output  wire             m3_wlast,
  output  wire             m3_wvalid,
  input   wire             m3_wready,
  input   wire [P_IDW-1:0] m3_bid,
  input   wire [1:0]       m3_bresp,
  input   wire             m3_bvalid,
  output  wire             m3_bready,
  output  wire [P_IDW-1:0] m3_arid,
  output  wire [31:0]      m3_araddr,
  output  wire [7:0]       m3_arlen,
  output  wire [2:0]       m3_arsize,
  output  wire [1:0]       m3_arburst,
  output  wire             m3_arvalid,
  input   wire             m3_arready,
  input   wire [P_IDW-1:0] m3_rid,
  input   wire [31:0]      m3_rdata,
  input   wire [1:0]       m3_rresp,
  input   wire             m3_rlast,
  input   wire             m3_rvalid,
  output  wire             m3_rready
);

  //decode
  function [1:0] dec;
    input [31:0]a;
    begin
      if (a[31:16] == 16'h0000) dec = 2'd0; //sram
      else if (a[31:12] == 20'h40000) dec = 2'd1; //fir page0 window
      else if (a[31:12] == 20'h40002) dec = 2'd1; //fir page1 window
      else if (a[31:12] == 20'h40001) dec = 2'd2; //dma
      else dec = 2'd3; //apb/default
    end
  endfunction

  wire [1:0]s0_awdec = dec(s0_awaddr);
  wire [1:0]s1_awdec = dec(s1_awaddr);
  wire [1:0]s0_ardec = dec(s0_araddr);
  wire [1:0]s1_ardec = dec(s1_araddr);

  //slave handshakes
  wire m_bvalid [0:3];
  wire m_bready [0:3];
  wire m_rvalid [0:3];
  wire m_rready [0:3];
  wire m_rlast [0:3];

  //write arb
  reg [1:0]wr_owner [0:3]; //0=idle 1=s0 2=s1
  reg wr_rr [0:3];

  wire s0_aw_req = s0_awvalid;
  wire s1_aw_req = s1_awvalid;

  integer k;
  always @(posedge clk) begin
    if (!reset_n) begin
      for (k = 0; k < 4; k = k + 1) begin
        wr_owner[k] <= 2'd0;
        wr_rr[k] <= 1'b0;
      end
    end
    else begin
      for (k = 0; k < 4; k = k + 1) begin
        //release
        if (wr_owner[k] != 2'd0 && m_bvalid[k] && m_bready[k]) begin
          wr_owner[k] <= 2'd0;
        end
        //grant
        else if (wr_owner[k] == 2'd0) begin
          if (s0_aw_req && s0_awdec == k[1:0] && s1_aw_req && s1_awdec == k[1:0]) begin
            wr_owner[k] <= wr_rr[k] ? 2'd1 : 2'd2;
            wr_rr[k] <= ~wr_rr[k];
          end
          else if (s0_aw_req && s0_awdec == k[1:0]) wr_owner[k] <= 2'd1;
          else if (s1_aw_req && s1_awdec == k[1:0]) wr_owner[k] <= 2'd2;
        end
      end
    end
  end

  //read arb
  reg [1:0]rd_owner [0:3];
  reg rd_rr [0:3];

  wire s0_ar_req = s0_arvalid;
  wire s1_ar_req = s1_arvalid;

  always @(posedge clk) begin
    if (!reset_n) begin
      for (k = 0; k < 4; k = k + 1) begin
        rd_owner[k] <= 2'd0;
        rd_rr[k] <= 1'b0;
      end
    end
    else begin
      for (k = 0; k < 4; k = k + 1) begin
        //release
        if (rd_owner[k] != 2'd0 && m_rvalid[k] && m_rready[k] && m_rlast[k]) begin
          rd_owner[k] <= 2'd0;
        end
        //grant
        else if (rd_owner[k] == 2'd0) begin
          if (s0_ar_req && s0_ardec == k[1:0] && s1_ar_req && s1_ardec == k[1:0]) begin
            rd_owner[k] <= rd_rr[k] ? 2'd1 : 2'd2;
            rd_rr[k] <= ~rd_rr[k];
          end
          else if (s0_ar_req && s0_ardec == k[1:0]) rd_owner[k] <= 2'd1;
          else if (s1_ar_req && s1_ardec == k[1:0]) rd_owner[k] <= 2'd2;
        end
      end
    end
  end

  //master sel
  wire s0_wr_sel = (wr_owner[0] == 2'd1) || (wr_owner[1] == 2'd1) || (wr_owner[2] == 2'd1) || (wr_owner[3] == 2'd1);
  wire s1_wr_sel = (wr_owner[0] == 2'd2) || (wr_owner[1] == 2'd2) || (wr_owner[2] == 2'd2) || (wr_owner[3] == 2'd2);
  wire s0_rd_sel = (rd_owner[0] == 2'd1) || (rd_owner[1] == 2'd1) || (rd_owner[2] == 2'd1) || (rd_owner[3] == 2'd1);
  wire s1_rd_sel = (rd_owner[0] == 2'd2) || (rd_owner[1] == 2'd2) || (rd_owner[2] == 2'd2) || (rd_owner[3] == 2'd2);

  //aw mux
  wire [P_IDW-1:0]m_awid [0:3];
  wire [31:0]m_awaddr [0:3];
  wire [7:0]m_awlen [0:3];
  wire [2:0]m_awsize [0:3];
  wire [1:0]m_awburst [0:3];
  wire m_awvalid [0:3];
  wire m_awready [0:3];

  wire [P_IDW-1:0]s0_awid_sel = s0_awid;
  wire [31:0]s0_awaddr_sel = s0_awaddr;
  wire [7:0]s0_awlen_sel = s0_awlen;
  wire [2:0]s0_awsize_sel = s0_awsize;
  wire [1:0]s0_awburst_sel = s0_awburst;
  wire [P_IDW-1:0]s1_awid_sel = s1_awid;
  wire [31:0]s1_awaddr_sel = s1_awaddr;
  wire [7:0]s1_awlen_sel = s1_awlen;
  wire [2:0]s1_awsize_sel = s1_awsize;
  wire [1:0]s1_awburst_sel = s1_awburst;

  genvar g;
  generate
    for (g = 0; g < 4; g = g + 1) begin
      assign m_awid[g] = (wr_owner[g] == 2'd1) ? s0_awid_sel : s1_awid_sel;
      assign m_awaddr[g] = (wr_owner[g] == 2'd1) ? s0_awaddr_sel : s1_awaddr_sel;
      assign m_awlen[g] = (wr_owner[g] == 2'd1) ? s0_awlen_sel : s1_awlen_sel;
      assign m_awsize[g] = (wr_owner[g] == 2'd1) ? s0_awsize_sel : s1_awsize_sel;
      assign m_awburst[g] = (wr_owner[g] == 2'd1) ? s0_awburst_sel : s1_awburst_sel;
      assign m_awvalid[g] = (wr_owner[g] == 2'd1) ? s0_awvalid :
                            (wr_owner[g] == 2'd2) ? s1_awvalid : 1'b0;
    end
  endgenerate

  //awready
  assign s0_awready = s0_wr_sel ? m_awready[(wr_owner[0] == 2'd1) ? 0 : (wr_owner[1] == 2'd1) ? 1 : (wr_owner[2] == 2'd1) ? 2 : 3] : 1'b0;
  assign s1_awready = s1_wr_sel ? m_awready[(wr_owner[0] == 2'd2) ? 0 : (wr_owner[1] == 2'd2) ? 1 : (wr_owner[2] == 2'd2) ? 2 : 3] : 1'b0;

  //w mux
  wire [31:0]m_wdata [0:3];
  wire [3:0]m_wstrb [0:3];
  wire m_wlast [0:3];
  wire m_wvalid [0:3];
  wire m_wready [0:3];

  generate
    for (g = 0; g < 4; g = g + 1) begin
      assign m_wdata[g] = (wr_owner[g] == 2'd1) ? s0_wdata : s1_wdata;
      assign m_wstrb[g] = (wr_owner[g] == 2'd1) ? s0_wstrb : s1_wstrb;
      assign m_wlast[g] = (wr_owner[g] == 2'd1) ? s0_wlast : s1_wlast;
      assign m_wvalid[g] = (wr_owner[g] == 2'd1) ? s0_wvalid :
                           (wr_owner[g] == 2'd2) ? s1_wvalid : 1'b0;
    end
  endgenerate

  //wready
  assign s0_wready = s0_wr_sel ? m_wready[(wr_owner[0] == 2'd1) ? 0 : (wr_owner[1] == 2'd1) ? 1 : (wr_owner[2] == 2'd1) ? 2 : 3] : 1'b0;
  assign s1_wready = s1_wr_sel ? m_wready[(wr_owner[0] == 2'd2) ? 0 : (wr_owner[1] == 2'd2) ? 1 : (wr_owner[2] == 2'd2) ? 2 : 3] : 1'b0;

  //b route
  wire [P_IDW-1:0]m_bid [0:3];
  wire [1:0]m_bresp [0:3];

  assign m_bready[0] = (wr_owner[0] == 2'd1) ? s0_bready : (wr_owner[0] == 2'd2) ? s1_bready : 1'b0;
  assign m_bready[1] = (wr_owner[1] == 2'd1) ? s0_bready : (wr_owner[1] == 2'd2) ? s1_bready : 1'b0;
  assign m_bready[2] = (wr_owner[2] == 2'd1) ? s0_bready : (wr_owner[2] == 2'd2) ? s1_bready : 1'b0;
  assign m_bready[3] = (wr_owner[3] == 2'd1) ? s0_bready : (wr_owner[3] == 2'd2) ? s1_bready : 1'b0;

  wire s0_b_hit = (wr_owner[0] == 2'd1 && m_bvalid[0]) || (wr_owner[1] == 2'd1 && m_bvalid[1]) ||
                  (wr_owner[2] == 2'd1 && m_bvalid[2]) || (wr_owner[3] == 2'd1 && m_bvalid[3]);
  wire s1_b_hit = (wr_owner[0] == 2'd2 && m_bvalid[0]) || (wr_owner[1] == 2'd2 && m_bvalid[1]) ||
                  (wr_owner[2] == 2'd2 && m_bvalid[2]) || (wr_owner[3] == 2'd2 && m_bvalid[3]);

  assign s0_bvalid = s0_b_hit;
  assign s1_bvalid = s1_b_hit;
  assign s0_bid = (wr_owner[0] == 2'd1) ? m_bid[0] : (wr_owner[1] == 2'd1) ? m_bid[1] :
                  (wr_owner[2] == 2'd1) ? m_bid[2] : m_bid[3];
  assign s1_bid = (wr_owner[0] == 2'd2) ? m_bid[0] : (wr_owner[1] == 2'd2) ? m_bid[1] :
                  (wr_owner[2] == 2'd2) ? m_bid[2] : m_bid[3];
  assign s0_bresp = (wr_owner[0] == 2'd1) ? m_bresp[0] : (wr_owner[1] == 2'd1) ? m_bresp[1] :
                    (wr_owner[2] == 2'd1) ? m_bresp[2] : m_bresp[3];
  assign s1_bresp = (wr_owner[0] == 2'd2) ? m_bresp[0] : (wr_owner[1] == 2'd2) ? m_bresp[1] :
                    (wr_owner[2] == 2'd2) ? m_bresp[2] : m_bresp[3];

  //ar mux
  wire [P_IDW-1:0]m_arid [0:3];
  wire [31:0]m_araddr [0:3];
  wire [7:0]m_arlen [0:3];
  wire [2:0]m_arsize [0:3];
  wire [1:0]m_arburst [0:3];
  wire m_arvalid [0:3];
  wire m_arready [0:3];

  generate
    for (g = 0; g < 4; g = g + 1) begin
      assign m_arid[g] = (rd_owner[g] == 2'd1) ? s0_arid : s1_arid;
      assign m_araddr[g] = (rd_owner[g] == 2'd1) ? s0_araddr : s1_araddr;
      assign m_arlen[g] = (rd_owner[g] == 2'd1) ? s0_arlen : s1_arlen;
      assign m_arsize[g] = (rd_owner[g] == 2'd1) ? s0_arsize : s1_arsize;
      assign m_arburst[g] = (rd_owner[g] == 2'd1) ? s0_arburst : s1_arburst;
      assign m_arvalid[g] = (rd_owner[g] == 2'd1) ? s0_arvalid :
                            (rd_owner[g] == 2'd2) ? s1_arvalid : 1'b0;
    end
  endgenerate

  //arready
  assign s0_arready = s0_rd_sel ? m_arready[(rd_owner[0] == 2'd1) ? 0 : (rd_owner[1] == 2'd1) ? 1 : (rd_owner[2] == 2'd1) ? 2 : 3] : 1'b0;
  assign s1_arready = s1_rd_sel ? m_arready[(rd_owner[0] == 2'd2) ? 0 : (rd_owner[1] == 2'd2) ? 1 : (rd_owner[2] == 2'd2) ? 2 : 3] : 1'b0;

  //r route
  wire [P_IDW-1:0]m_rid [0:3];
  wire [31:0]m_rdata [0:3];
  wire [1:0]m_rresp [0:3];

  assign m_rready[0] = (rd_owner[0] == 2'd1) ? s0_rready : (rd_owner[0] == 2'd2) ? s1_rready : 1'b0;
  assign m_rready[1] = (rd_owner[1] == 2'd1) ? s0_rready : (rd_owner[1] == 2'd2) ? s1_rready : 1'b0;
  assign m_rready[2] = (rd_owner[2] == 2'd1) ? s0_rready : (rd_owner[2] == 2'd2) ? s1_rready : 1'b0;
  assign m_rready[3] = (rd_owner[3] == 2'd1) ? s0_rready : (rd_owner[3] == 2'd2) ? s1_rready : 1'b0;

  wire s0_r_hit = (rd_owner[0] == 2'd1 && m_rvalid[0]) || (rd_owner[1] == 2'd1 && m_rvalid[1]) ||
                  (rd_owner[2] == 2'd1 && m_rvalid[2]) || (rd_owner[3] == 2'd1 && m_rvalid[3]);
  wire s1_r_hit = (rd_owner[0] == 2'd2 && m_rvalid[0]) || (rd_owner[1] == 2'd2 && m_rvalid[1]) ||
                  (rd_owner[2] == 2'd2 && m_rvalid[2]) || (rd_owner[3] == 2'd2 && m_rvalid[3]);

  assign s0_rvalid = s0_r_hit;
  assign s1_rvalid = s1_r_hit;
  assign s0_rid = (rd_owner[0] == 2'd1) ? m_rid[0] : (rd_owner[1] == 2'd1) ? m_rid[1] :
                  (rd_owner[2] == 2'd1) ? m_rid[2] : m_rid[3];
  assign s1_rid = (rd_owner[0] == 2'd2) ? m_rid[0] : (rd_owner[1] == 2'd2) ? m_rid[1] :
                  (rd_owner[2] == 2'd2) ? m_rid[2] : m_rid[3];
  assign s0_rdata = (rd_owner[0] == 2'd1) ? m_rdata[0] : (rd_owner[1] == 2'd1) ? m_rdata[1] :
                    (rd_owner[2] == 2'd1) ? m_rdata[2] : m_rdata[3];
  assign s1_rdata = (rd_owner[0] == 2'd2) ? m_rdata[0] : (rd_owner[1] == 2'd2) ? m_rdata[1] :
                    (rd_owner[2] == 2'd2) ? m_rdata[2] : m_rdata[3];
  assign s0_rresp = (rd_owner[0] == 2'd1) ? m_rresp[0] : (rd_owner[1] == 2'd1) ? m_rresp[1] :
                    (rd_owner[2] == 2'd1) ? m_rresp[2] : m_rresp[3];
  assign s1_rresp = (rd_owner[0] == 2'd2) ? m_rresp[0] : (rd_owner[1] == 2'd2) ? m_rresp[1] :
                    (rd_owner[2] == 2'd2) ? m_rresp[2] : m_rresp[3];
  assign s0_rlast = (rd_owner[0] == 2'd1) ? m_rlast[0] : (rd_owner[1] == 2'd1) ? m_rlast[1] :
                    (rd_owner[2] == 2'd1) ? m_rlast[2] : m_rlast[3];
  assign s1_rlast = (rd_owner[0] == 2'd2) ? m_rlast[0] : (rd_owner[1] == 2'd2) ? m_rlast[1] :
                    (rd_owner[2] == 2'd2) ? m_rlast[2] : m_rlast[3];

  //m0
  assign m0_awid = m_awid[0];
  assign m0_awaddr = m_awaddr[0];
  assign m0_awlen = m_awlen[0];
  assign m0_awsize = m_awsize[0];
  assign m0_awburst = m_awburst[0];
  assign m0_awvalid = m_awvalid[0];
  assign m_awready[0] = m0_awready;
  assign m0_wdata = m_wdata[0];
  assign m0_wstrb = m_wstrb[0];
  assign m0_wlast = m_wlast[0];
  assign m0_wvalid = m_wvalid[0];
  assign m_wready[0] = m0_wready;
  assign m_bid[0] = m0_bid;
  assign m_bresp[0] = m0_bresp;
  assign m_bvalid[0] = m0_bvalid;
  assign m0_bready = m_bready[0];
  assign m0_arid = m_arid[0];
  assign m0_araddr = m_araddr[0];
  assign m0_arlen = m_arlen[0];
  assign m0_arsize = m_arsize[0];
  assign m0_arburst = m_arburst[0];
  assign m0_arvalid = m_arvalid[0];
  assign m_arready[0] = m0_arready;
  assign m_rid[0] = m0_rid;
  assign m_rdata[0] = m0_rdata;
  assign m_rresp[0] = m0_rresp;
  assign m_rlast[0] = m0_rlast;
  assign m_rvalid[0] = m0_rvalid;
  assign m0_rready = m_rready[0];

  //m1
  assign m1_awid = m_awid[1];
  assign m1_awaddr = m_awaddr[1];
  assign m1_awlen = m_awlen[1];
  assign m1_awsize = m_awsize[1];
  assign m1_awburst = m_awburst[1];
  assign m1_awvalid = m_awvalid[1];
  assign m_awready[1] = m1_awready;
  assign m1_wdata = m_wdata[1];
  assign m1_wstrb = m_wstrb[1];
  assign m1_wlast = m_wlast[1];
  assign m1_wvalid = m_wvalid[1];
  assign m_wready[1] = m1_wready;
  assign m_bid[1] = m1_bid;
  assign m_bresp[1] = m1_bresp;
  assign m_bvalid[1] = m1_bvalid;
  assign m1_bready = m_bready[1];
  assign m1_arid = m_arid[1];
  assign m1_araddr = m_araddr[1];
  assign m1_arlen = m_arlen[1];
  assign m1_arsize = m_arsize[1];
  assign m1_arburst = m_arburst[1];
  assign m1_arvalid = m_arvalid[1];
  assign m_arready[1] = m1_arready;
  assign m_rid[1] = m1_rid;
  assign m_rdata[1] = m1_rdata;
  assign m_rresp[1] = m1_rresp;
  assign m_rlast[1] = m1_rlast;
  assign m_rvalid[1] = m1_rvalid;
  assign m1_rready = m_rready[1];

  //m2
  assign m2_awid = m_awid[2];
  assign m2_awaddr = m_awaddr[2];
  assign m2_awlen = m_awlen[2];
  assign m2_awsize = m_awsize[2];
  assign m2_awburst = m_awburst[2];
  assign m2_awvalid = m_awvalid[2];
  assign m_awready[2] = m2_awready;
  assign m2_wdata = m_wdata[2];
  assign m2_wstrb = m_wstrb[2];
  assign m2_wlast = m_wlast[2];
  assign m2_wvalid = m_wvalid[2];
  assign m_wready[2] = m2_wready;
  assign m_bid[2] = m2_bid;
  assign m_bresp[2] = m2_bresp;
  assign m_bvalid[2] = m2_bvalid;
  assign m2_bready = m_bready[2];
  assign m2_arid = m_arid[2];
  assign m2_araddr = m_araddr[2];
  assign m2_arlen = m_arlen[2];
  assign m2_arsize = m_arsize[2];
  assign m2_arburst = m_arburst[2];
  assign m2_arvalid = m_arvalid[2];
  assign m_arready[2] = m2_arready;
  assign m_rid[2] = m2_rid;
  assign m_rdata[2] = m2_rdata;
  assign m_rresp[2] = m2_rresp;
  assign m_rlast[2] = m2_rlast;
  assign m_rvalid[2] = m2_rvalid;
  assign m2_rready = m_rready[2];

  //m3
  assign m3_awid = m_awid[3];
  assign m3_awaddr = m_awaddr[3];
  assign m3_awlen = m_awlen[3];
  assign m3_awsize = m_awsize[3];
  assign m3_awburst = m_awburst[3];
  assign m3_awvalid = m_awvalid[3];
  assign m_awready[3] = m3_awready;
  assign m3_wdata = m_wdata[3];
  assign m3_wstrb = m_wstrb[3];
  assign m3_wlast = m_wlast[3];
  assign m3_wvalid = m_wvalid[3];
  assign m_wready[3] = m3_wready;
  assign m_bid[3] = m3_bid;
  assign m_bresp[3] = m3_bresp;
  assign m_bvalid[3] = m3_bvalid;
  assign m3_bready = m_bready[3];
  assign m3_arid = m_arid[3];
  assign m3_araddr = m_araddr[3];
  assign m3_arlen = m_arlen[3];
  assign m3_arsize = m_arsize[3];
  assign m3_arburst = m_arburst[3];
  assign m3_arvalid = m_arvalid[3];
  assign m_arready[3] = m3_arready;
  assign m_rid[3] = m3_rid;
  assign m_rdata[3] = m3_rdata;
  assign m_rresp[3] = m3_rresp;
  assign m_rlast[3] = m3_rlast;
  assign m_rvalid[3] = m3_rvalid;
  assign m3_rready = m_rready[3];

endmodule
