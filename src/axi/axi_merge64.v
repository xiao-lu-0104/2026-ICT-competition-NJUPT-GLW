`timescale 1ns/1ps
// P02: domain reset is sampled on clk for all local transaction state.
// Shared system reset flushes masters/slaves together; hold across a clock edge.
// This prevents reset assertion asynchronously changing BRAM address/control.

//axi_merge64: 2-master to 1-slave AXI merge for the 64-bit data plane.
//  port A: 32-bit master (CPU-side traffic; single-beat transactions only,
//          matching ahb2axi which always issues awlen/arlen = 0). Each 4-byte
//          access is re-issued to the 64-bit slave as one 4-byte transfer with
//          the data/strobes placed in the lane selected by addr[2].
//  port B: 64-bit master (DMA) passed through natively, full bursts supported.
//  port S: 64-bit slave (SRAM64 / FIR64).
//Arbitration: combinational grant (mutually exclusive), ownership latched for
//the duration of one completed transaction; a long B burst holds ownership
//until its final B/R beat so multi-beat routing stays coherent. Round-robin
//preference toggles after every completed transaction on each channel.

//P_DW defaults to 64 for existing instantiations; 128 selects four CPU word lanes.
module axi_merge64 #(
  parameter integer P_IDW = 1,
  parameter integer P_DW = 64
) (
  input   wire             clk,
  input   wire             reset_n,

  //A: 32-bit master
  input   wire [P_IDW-1:0] a_awid,
  input   wire [31:0]      a_awaddr,
  input   wire [7:0]       a_awlen,
  input   wire [2:0]       a_awsize,
  input   wire [1:0]       a_awburst,
  input   wire             a_awvalid,
  output  wire             a_awready,
  input   wire [31:0]      a_wdata,
  input   wire [3:0]       a_wstrb,
  input   wire             a_wlast,
  input   wire             a_wvalid,
  output  wire             a_wready,
  output  wire [P_IDW-1:0] a_bid,
  output  wire [1:0]       a_bresp,
  output  wire             a_bvalid,
  input   wire             a_bready,
  input   wire [P_IDW-1:0] a_arid,
  input   wire [31:0]      a_araddr,
  input   wire [7:0]       a_arlen,
  input   wire [2:0]       a_arsize,
  input   wire [1:0]       a_arburst,
  input   wire             a_arvalid,
  output  wire             a_arready,
  output  wire [P_IDW-1:0] a_rid,
  output  wire [31:0]      a_rdata,
  output  wire [1:0]       a_rresp,
  output  wire             a_rlast,
  output  wire             a_rvalid,
  input   wire             a_rready,

  //B: 64-bit master
  input   wire [P_IDW-1:0] b_awid,
  input   wire [31:0]      b_awaddr,
  input   wire [7:0]       b_awlen,
  input   wire [2:0]       b_awsize,
  input   wire [1:0]       b_awburst,
  input   wire             b_awvalid,
  output  wire             b_awready,
  input   wire [P_DW-1:0]  b_wdata,
  input   wire [P_DW/8-1:0] b_wstrb,
  input   wire             b_wlast,
  input   wire             b_wvalid,
  output  wire             b_wready,
  output  wire [P_IDW-1:0] b_bid,
  output  wire [1:0]       b_bresp,
  output  wire             b_bvalid,
  input   wire             b_bready,
  input   wire [P_IDW-1:0] b_arid,
  input   wire [31:0]      b_araddr,
  input   wire [7:0]       b_arlen,
  input   wire [2:0]       b_arsize,
  input   wire [1:0]       b_arburst,
  input   wire             b_arvalid,
  output  wire             b_arready,
  output  wire [P_IDW-1:0] b_rid,
  output  wire [P_DW-1:0]  b_rdata,
  output  wire [1:0]       b_rresp,
  output  wire             b_rlast,
  output  wire             b_rvalid,
  input   wire             b_rready,

  //S: 64-bit slave
  output  wire [P_IDW-1:0] s_awid,
  output  wire [31:0]      s_awaddr,
  output  wire [7:0]       s_awlen,
  output  wire [2:0]       s_awsize,
  output  wire [1:0]       s_awburst,
  output  wire             s_awvalid,
  input   wire             s_awready,
  output  wire [P_DW-1:0]  s_wdata,
  output  wire [P_DW/8-1:0] s_wstrb,
  output  wire             s_wlast,
  output  wire             s_wvalid,
  input   wire             s_wready,
  input   wire [P_IDW-1:0] s_bid,
  input   wire [1:0]       s_bresp,
  input   wire             s_bvalid,
  output  wire             s_bready,
  output  wire [P_IDW-1:0] s_arid,
  output  wire [31:0]      s_araddr,
  output  wire [7:0]       s_arlen,
  output  wire [2:0]       s_arsize,
  output  wire [1:0]       s_arburst,
  output  wire             s_arvalid,
  input   wire             s_arready,
  input   wire [P_IDW-1:0] s_rid,
  input   wire [P_DW-1:0]  s_rdata,
  input   wire [1:0]       s_rresp,
  input   wire             s_rlast,
  input   wire             s_rvalid,
  output  wire             s_rready
);

  //---- A-path state ----
  localparam integer LP_OFF = $clog2(P_DW/8);
  localparam [2:0] AW_IDLE=3'd0, AW_DATA=3'd1, AW_ISSUE=3'd2, AW_B=3'd3, AW_RSP=3'd4;
  localparam [1:0] AR_IDLE=2'd0, AR_ISSUE=2'd1, AR_WAIT=2'd2, AR_RSP=2'd3;
  reg [2:0] aw_st;
  reg [1:0] ar_st;
  reg [P_IDW-1:0] a_awid_r, a_arid_r;
  reg [31:0] a_awaddr_r, a_araddr_r, a_wdata_r, a_rdata_r;
  reg [3:0]  a_wstrb_r;
  reg [1:0]  a_bresp_r2, a_rresp_r2;
  reg a_awdone, a_wdone, a_ardone;
  reg a_wack;               //A-side W beat consumed (covers same-edge AW+W handshake)

  //---- ownership ----
  reg wr_busy, wr_is_b, wr_rr;
  reg rd_busy, rd_is_b, rd_rr;
  reg b_awdone, b_ardone;   //B's current burst address accepted

  //hot path: AW+W (or AR) both present while this port is idle and wins arbitration:
  //issue to the slave in the SAME cycle using the live bus signals, skipping the latch step
  //(further latency cut for the CPU side; falls back to the latch path whenever B contends)
  wire b_wr_want = b_awvalid && !b_awdone;
  wire b_rd_want = b_arvalid && !b_ardone;
  wire a_wr_hot = (aw_st == AW_IDLE) && a_awvalid && a_wvalid && !wr_busy && (!b_wr_want || !wr_rr);
  wire a_rd_hot = (ar_st == AR_IDLE) && a_arvalid && !rd_busy && (!b_rd_want || !rd_rr);

  wire a_wr_want = (aw_st == AW_ISSUE) || a_wr_hot;
  wire a_rd_want = (ar_st == AR_ISSUE) || a_rd_hot;

  //wr_rr / rd_rr act as "prefer B next" flags: the side that just won yields priority
  wire wr_grant_a = a_wr_want && !wr_busy && (!b_wr_want || !wr_rr);
  wire wr_grant_b = b_wr_want && !wr_busy && (!a_wr_want ||  wr_rr);
  wire rd_grant_a = a_rd_want && !rd_busy && (!b_rd_want || !rd_rr);
  wire rd_grant_b = b_rd_want && !rd_busy && (!a_rd_want ||  rd_rr);

  wire s_own_a  = wr_busy && !wr_is_b;
  wire s_own_b  = wr_busy &&  wr_is_b;
  wire sr_own_a = rd_busy && !rd_is_b;
  wire sr_own_b = rd_busy &&  rd_is_b;

  //immediate ownership view: the winner drives the S bus in the award cycle itself
  //("combinational pass-through"), saving the registered-grant latency on the
  //latency-critical CPU single-beat accesses
  wire s_own_a_now  = s_own_a  || wr_grant_a;
  wire s_own_b_now  = s_own_b  || wr_grant_b;
  wire sr_own_a_now = sr_own_a || rd_grant_a;
  wire sr_own_b_now = sr_own_b || rd_grant_b;

  //---- A-side outputs ----
  assign a_awready = (aw_st == AW_IDLE);
  assign a_wready  = a_wr_hot ? 1'b1 : (!a_wack && (aw_st != AW_IDLE));
  assign a_bid     = a_awid_r;
  assign a_bresp   = a_bresp_r2;
  assign a_bvalid  = (aw_st == AW_RSP);
  assign a_arready = (ar_st == AR_IDLE);
  assign a_rid     = a_arid_r;
  assign a_rdata   = a_rdata_r;
  assign a_rresp   = a_rresp_r2;
  assign a_rlast   = 1'b1;
  assign a_rvalid  = (ar_st == AR_RSP);

  //---- B-side outputs (owned passthrough, immediate view) ----
  assign b_awready = s_own_b_now && s_awready;
  assign b_wready  = s_own_b && s_wready;
  assign b_bid     = s_bid;
  assign b_bresp   = s_bresp;
  //Responses belong to an already accepted transaction. Using same-cycle
  //grants here creates a long AW arbitration -> B -> DMA control path.
  assign b_bvalid  = s_own_b && s_bvalid;
  assign b_arready = sr_own_b_now && s_arready;
  assign b_rid     = s_rid;
  assign b_rdata   = s_rdata;
  assign b_rresp   = s_rresp;
  assign b_rlast   = s_rlast;
  assign b_rvalid  = sr_own_b && s_rvalid;

  //---- S-side mux ----
  //effective A-side signals: live in the hot cycle, cached otherwise
  wire [P_IDW-1:0] a_awid_e   = a_wr_hot ? a_awid   : a_awid_r;
  wire [31:0]      a_awaddr_e = a_wr_hot ? a_awaddr : a_awaddr_r;
  wire [P_IDW-1:0] a_arid_e   = a_rd_hot ? a_arid   : a_arid_r;
  wire [31:0]      a_araddr_e = a_rd_hot ? a_araddr : a_araddr_r;

  assign s_awid    = s_own_b_now ? b_awid    : a_awid_e;
  assign s_awaddr  = s_own_b_now ? b_awaddr  : a_awaddr_e;
  assign s_awlen   = s_own_b_now ? b_awlen   : 8'd0;
  assign s_awsize  = s_own_b_now ? b_awsize  : 3'b010;
  assign s_awburst = s_own_b_now ? b_awburst : 2'b01;
  assign s_awvalid = s_own_b_now ? (b_awvalid && !b_awdone) : (s_own_a_now && (a_wr_hot || !a_awdone));
  //A's W beat is valid only after ownership and AW have been registered.
  //Its cached address/data are already available, including hot AW/W capture.
  wire [P_DW-1:0] cpu_wdata = {{(P_DW-32){1'b0}}, a_wdata_r} << (32*a_awaddr_r[LP_OFF-1:2]);
  wire [P_DW/8-1:0] cpu_wstrb = {{(P_DW/8-4){1'b0}}, a_wstrb_r} << (4*a_awaddr_r[LP_OFF-1:2]);
  //Latch the owner before selecting the wide payload. AW still takes the
  //immediate arbitration path; payload and responses do not depend on that path.
  assign s_wdata   = s_own_b ? b_wdata : cpu_wdata;
  assign s_wstrb   = s_own_b ? b_wstrb : cpu_wstrb;
  assign s_wlast   = s_own_b ? b_wlast : 1'b1;
  assign s_wvalid  = s_own_b ? b_wvalid : (s_own_a && a_awdone && !a_wdone);
  assign s_bready  = s_own_b ? b_bready : (s_own_a && !a_wr_hot && a_awdone && a_wdone);

  assign s_arid    = sr_own_b_now ? b_arid    : a_arid_e;
  assign s_araddr  = sr_own_b_now ? b_araddr  : a_araddr_e;
  assign s_arlen   = sr_own_b_now ? b_arlen   : 8'd0;
  assign s_arsize  = sr_own_b_now ? b_arsize  : 3'b010;
  assign s_arburst = sr_own_b_now ? b_arburst : 2'b01;
  assign s_arvalid = sr_own_b_now ? (b_arvalid && !b_ardone) : (sr_own_a_now && (a_rd_hot || !a_ardone));
  assign s_rready  = sr_own_b ? b_rready : (sr_own_a && a_ardone);

  //---- write path ----
  always @(posedge clk) begin
    if (!reset_n) begin
      aw_st <= AW_IDLE;
      a_awid_r <= {P_IDW{1'b0}};
      a_awaddr_r <= 32'h0;
      a_wdata_r <= 32'h0;
      a_wstrb_r <= 4'h0;
      a_bresp_r2 <= 2'b00;
      a_awdone <= 1'b0;
      a_wdone <= 1'b0;
      a_wack <= 1'b0;
      wr_busy <= 1'b0;
      wr_is_b <= 1'b0;
      wr_rr <= 1'b0;
      b_awdone <= 1'b0;
    end else begin
      //grants (mutually exclusive, only when the bus is free)
      if (wr_grant_a) begin
        wr_busy <= 1'b1; wr_is_b <= 1'b0; wr_rr <= 1'b1;
      end else if (wr_grant_b) begin
        wr_busy <= 1'b1; wr_is_b <= 1'b1; wr_rr <= 1'b0;
      end
      //B transaction completion
      if (s_own_b && s_bvalid && b_bready) begin
        wr_busy <= 1'b0; wr_is_b <= 1'b0; b_awdone <= 1'b0;
      end

      //handshake bookkeeping (immediate ownership view: catches award-cycle handshakes)
      if (s_own_a_now && s_awvalid && s_awready) a_awdone <= 1'b1;
      if (s_own_a_now && a_awdone && s_wvalid && s_wready) a_wdone <= 1'b1;
      if (s_own_b_now && s_awvalid && s_awready) b_awdone <= 1'b1;
      if (a_wvalid && a_wready) a_wack <= 1'b1;   //A-side W consumed (possibly same edge as AW)

      case (aw_st)
        AW_IDLE: begin
          if (a_wr_hot) begin
            //hot: AW+W both present and the bus is ours this cycle; issue immediately
            a_awid_r <= a_awid;
            a_awaddr_r <= a_awaddr;
            a_wdata_r <= a_wdata;
            a_wstrb_r <= a_wstrb;
            a_awdone <= s_awvalid && s_awready;   //may already handshake this cycle
            a_wdone  <= 1'b0;
            a_wack   <= 1'b1;                     //W consumed this very cycle
            aw_st <= AW_ISSUE;
          end else if (a_awvalid) begin
            a_awid_r <= a_awid;
            a_awaddr_r <= a_awaddr;
            a_wack   <= 1'b0;
            aw_st <= AW_DATA;
          end
        end
        AW_DATA: begin
          if (a_wvalid) begin
            a_wdata_r <= a_wdata;
            a_wstrb_r <= a_wstrb;
            a_awdone <= 1'b0;
            a_wdone <= 1'b0;
            aw_st <= AW_ISSUE;
          end
        end
        AW_ISSUE: begin
          if (s_own_a_now && a_awdone && a_wdone) begin
            if (s_bvalid) begin          //slave already responding: complete right here
              a_bresp_r2 <= s_bresp;
              aw_st <= AW_RSP;
              wr_busy <= 1'b0;
              wr_is_b <= 1'b0;
            end else begin
              aw_st <= AW_B;
            end
          end
        end
        AW_B: begin
          if (s_own_a_now && s_bvalid && s_bready) begin
            a_bresp_r2 <= s_bresp;
            aw_st <= AW_RSP;
            wr_busy <= 1'b0;
            wr_is_b <= 1'b0;
          end
        end
        AW_RSP: begin
          if (a_bvalid && a_bready) aw_st <= AW_IDLE;
        end
        default: aw_st <= AW_IDLE;
      endcase
    end
  end

  //---- read path ----
  always @(posedge clk) begin
    if (!reset_n) begin
      ar_st <= AR_IDLE;
      a_arid_r <= {P_IDW{1'b0}};
      a_araddr_r <= 32'h0;
      a_rdata_r <= 32'h0;
      a_rresp_r2 <= 2'b00;
      a_ardone <= 1'b0;
      rd_busy <= 1'b0;
      rd_is_b <= 1'b0;
      rd_rr <= 1'b0;
      b_ardone <= 1'b0;
    end else begin
      if (rd_grant_a) begin
        rd_busy <= 1'b1; rd_is_b <= 1'b0; rd_rr <= 1'b1;
      end else if (rd_grant_b) begin
        rd_busy <= 1'b1; rd_is_b <= 1'b1; rd_rr <= 1'b0;
      end
      //B read burst completion
      if (sr_own_b && s_rvalid && b_rready && s_rlast) begin
        rd_busy <= 1'b0; rd_is_b <= 1'b0; b_ardone <= 1'b0;
      end

      if (sr_own_b_now && s_arvalid && s_arready) b_ardone <= 1'b1;
      if (sr_own_a_now && s_arvalid && s_arready) a_ardone <= 1'b1;

      case (ar_st)
        AR_IDLE: begin
          if (a_rd_hot) begin
            //hot: AR present and the bus is ours this cycle; issue immediately
            a_arid_r <= a_arid;
            a_araddr_r <= a_araddr;
            a_ardone <= s_arvalid && s_arready;   //may already handshake this cycle
            ar_st <= AR_ISSUE;
          end else if (a_arvalid) begin
            a_arid_r <= a_arid;
            a_araddr_r <= a_araddr;
            a_ardone <= 1'b0;
            ar_st <= AR_ISSUE;
          end
        end
        AR_ISSUE: begin
          if (sr_own_a_now && a_ardone && s_rvalid && s_rready) begin
            a_rdata_r <= s_rdata >> (32*a_araddr_r[LP_OFF-1:2]);
            a_rresp_r2 <= s_rresp;
            ar_st <= AR_RSP;
            rd_busy <= 1'b0;
            rd_is_b <= 1'b0;
          end else if (sr_own_a && a_ardone) begin
            ar_st <= AR_WAIT;
          end
        end
        AR_WAIT: begin
          if (sr_own_a_now && s_rvalid && s_rready) begin
            a_rdata_r <= s_rdata >> (32*a_araddr_r[LP_OFF-1:2]);
            a_rresp_r2 <= s_rresp;
            ar_st <= AR_RSP;
            rd_busy <= 1'b0;
            rd_is_b <= 1'b0;
          end
        end
        AR_RSP: begin
          if (a_rvalid && a_rready) ar_st <= AR_IDLE;
        end
        default: ar_st <= AR_IDLE;
      endcase
    end
  end

endmodule
