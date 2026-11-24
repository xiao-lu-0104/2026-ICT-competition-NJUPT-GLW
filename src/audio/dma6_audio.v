// Generated audio-only DMA boundary arithmetic candidate.
`timescale 1ns/1ps
// P02: domain reset is sampled on clk for all local transaction state.
// Shared system reset flushes masters/slaves together; hold across a clock edge.
// This prevents reset assertion asynchronously changing BRAM address/control.

module dma6_audio #(
  parameter   integer P_IDW = 1,
  parameter   integer P_MDW = 32,         //32/64/128-bit master; register interface stays 32-bit
  parameter   integer P_PREFILL_BYTES = (P_MDW >= 64) ? 128 : 64
) (
  input   wire             clk,
  input   wire             reset_n,
  input   wire             ext_trig,
  output  wire [5:0]       irq,

  //P05: scheduler virtual channel (data domain, not CPU-visible as ch0..5)
  input   wire            sc_req,
  input   wire [31:0]     sc_src,
  input   wire [31:0]     sc_dst,
  input   wire [31:0]     sc_len,
  input   wire [31:0]     sc_ctrl,
  output  wire            sc_ready,
  output  wire            sc_done,
  output  wire            sc_err,

  input   wire [P_IDW-1:0] s_awid,
  input   wire [31:0]      s_awaddr,
  input   wire [7:0]       s_awlen,
  input   wire [2:0]       s_awsize,
  input   wire [1:0]       s_awburst,
  input   wire             s_awvalid,
  output  wire             s_awready,
  input   wire [31:0]      s_wdata,
  input   wire [3:0]       s_wstrb,
  input   wire             s_wlast,
  input   wire             s_wvalid,
  output  wire             s_wready,
  output  wire [P_IDW-1:0] s_bid,
  output  wire [1:0]       s_bresp,
  output  wire             s_bvalid,
  input   wire             s_bready,

  input   wire [P_IDW-1:0] s_arid,
  input   wire [31:0]      s_araddr,
  input   wire [7:0]       s_arlen,
  input   wire [2:0]       s_arsize,
  input   wire [1:0]       s_arburst,
  input   wire             s_arvalid,
  output  wire             s_arready,
  output  wire [P_IDW-1:0] s_rid,
  output  wire [31:0]      s_rdata,
  output  wire [1:0]       s_rresp,
  output  wire             s_rlast,
  output  wire             s_rvalid,
  input   wire             s_rready,

  output  wire [P_IDW-1:0] m_awid,
  output  wire [31:0]      m_awaddr,
  output  wire [7:0]       m_awlen,
  output  wire [2:0]       m_awsize,
  output  wire [1:0]       m_awburst,
  output  wire             m_awvalid,
  input   wire             m_awready,
  output  wire [P_MDW-1:0]  m_wdata,
  output  wire [P_MDW/8-1:0] m_wstrb,
  output  wire             m_wlast,
  output  wire             m_wvalid,
  input   wire             m_wready,
  input   wire [P_IDW-1:0] m_bid,
  input   wire [1:0]       m_bresp,
  input   wire             m_bvalid,
  output  wire             m_bready,

  output  wire [P_IDW-1:0] m_arid,
  output  wire [31:0]      m_araddr,
  output  wire [7:0]       m_arlen,
  output  wire [2:0]       m_arsize,
  output  wire [1:0]       m_arburst,
  output  wire             m_arvalid,
  input   wire             m_arready,
  input   wire [P_IDW-1:0] m_rid,
  input   wire [P_MDW-1:0] m_rdata,
  input   wire [1:0]       m_rresp,
  input   wire             m_rlast,
  input   wire             m_rvalid,
  output  wire             m_rready
);

  localparam [31:0] VER=32'h0001_0006;
  localparam  integer LP_BYTES = P_MDW / 8;
  localparam  integer LP_OFSH  = $clog2(LP_BYTES);
  localparam  integer LP_LANE_BITS = (LP_OFSH > 2) ? LP_OFSH - 2 : 1;
  localparam [1:0] C_IDLE=2'd0, C_RUN=2'd1;
  localparam [2:0] R_IDLE=3'd0, R_AR=3'd1, R_DAT=3'd2, R_CALC=3'd3;
  localparam [2:0] W_IDLE=3'd0, W_AW=3'd1, W_DAT=3'd2, W_B=3'd3, W_CALC=3'd4;

  //channel_registers(block A)
  reg [31:0]ch_src [0:6];
  reg [31:0]ch_dst [0:6];
  reg [31:0]ch_len [0:6];
  reg [31:0]ch_ctrl [0:6];
  reg [31:0]ch_next [0:6];
  reg [31:0]ch_trig [0:6];
  reg [6:0]st_done, st_err, pending;
  reg ext_d;

  //engine coordinator
  reg [1:0]co_st;
  reg [2:0]e_ch;
  reg [1:0]e_bcfg;
  reg e_chain_en;
  reg [2:0]e_chain_tgt;
  reg [2:0]rr_ptr;
  reg [2:0]g_ch;
  reg g_found;
  reg grant_pulse, done_pulse, err_pulse;
  reg [2:0]grant_ch_r, pulse_ch_r;
  reg [6:0]st_busy;
  reg fin_armed;
  reg grant_bad;
  reg [2:0] e_size; //128-bit mode falls back to 8/4-byte beats for legacy buffers
  reg [LP_LANE_BITS-1:0] r_lane, w_lane;

  //read pump
  reg [2:0]rd_st;
  reg [31:0]e_rsrc, e_rcnt;
  reg [8:0]e_rb, e_rleft;
  reg [8:0] rnext_b_r;
  reg [1:0]e_rbcfg;
  reg e_rlong;
  reg rd_fin, rd_err_r;

  //write pump
  reg [2:0]wr_st;
  reg [31:0]e_wdst, e_wcnt;
  reg [8:0]e_wb, e_wleft;
  reg [8:0] wnext_b_r;
  reg [5:0] w_need_r;
  reg [1:0]e_wbcfg;
  reg e_wlong;
  reg wr_fin, wr_err_r;

  //data queue, 64 deep, one slot kept free
  (* ram_style = "distributed" *) reg [P_MDW-1:0]e_buf [0:63];
  reg [5:0]rp, wp;

  //slave_write(block C)
  reg sw_active, sw_bad;
  reg [31:0]sw_addr;
  reg b_valid;
  reg [1:0]b_resp_r;

  //slave_read(block D)
  reg sr_active, sr_bad;
  reg [31:0]sr_addr;
  reg [7:0]sr_left;

  reg [31:0]rd_mux;
  reg [5:0]irq_r;

  integer k, k2, k3;

  wire [31:0]wmask = {{8{s_wstrb[3]}}, {8{s_wstrb[2]}}, {8{s_wstrb[1]}}, {8{s_wstrb[0]}}};
  wire [31:0]wdatam = s_wdata & wmask;

  wire sw_in_range = (sw_addr[31:12] == 20'h40001);
  wire sw_global = sw_in_range && (sw_addr[11:8] == 4'h0);
  wire sw_chan = sw_in_range && (sw_addr[11:8] == 4'h1) && (sw_addr[7:5] <= 3'd5);
  //P01: performance-counter window at 0x4000_1200..0x121F (outside any channel alias)
  wire sw_pwin = sw_in_range && (sw_addr[11:8] == 4'h2);

  //---- P01: data-domain performance counters (frozen snapshot per task) ----
  //Window = grant_pulse .. done_pulse/err_pulse. R bytes: accepted GOOD responses
  //x granted AxSIZE. W bytes: Accepted WSTRB popcount (zero-strobe drain adds 0).
  //Waits: valid && !ready cycles. SNAP(0x1C,WO bit0) freezes the live set on demand.
  reg  [31:0] pc_cyc, pc_rb, pc_wb, pc_rw, pc_ww, pc_bst;
  reg  [31:0] pc_cyc_s, pc_rb_s, pc_wb_s, pc_rw_s, pc_ww_s, pc_bst_s;
  reg         pc_snap_wr;
  wire        pc_run = (st_busy != 6'd0);
  wire [7:0]  pc_rbeat_bytes = (e_size == 3'd4) ? 8'd16 : (e_size == 3'd3) ? 8'd8 : 8'd4;
  function [7:0] pc_pop8;
    input [LP_BYTES-1:0] s;
    integer b;
    begin
      pc_pop8 = 8'd0;
      for (b = 0; b < LP_BYTES; b = b + 1) pc_pop8 = pc_pop8 + {7'b0, s[b]};
    end
  endfunction
  wire        pc_rbeat = (rd_st == R_DAT) && m_rvalid && m_rready && (m_rresp == 2'b00);
  wire        pc_wbeat = (wr_st == W_DAT) && m_wvalid && m_wready;
  wire        pc_arb   = (rd_st == R_AR) && m_arvalid && m_arready;
  wire        pc_rstall = ((rd_st == R_AR) && m_arvalid && !m_arready) ||
                          ((rd_st == R_DAT) && m_rvalid && !m_rready);
  wire        pc_wstall = ((wr_st == W_AW) && m_awvalid && !m_awready) ||
                          ((wr_st == W_DAT) && m_wvalid && !m_wready);

  localparam integer LP_ALIGN = (P_MDW == 128) ? 2 : LP_OFSH;
  wire bad_cfg = (ch_len[g_ch] == 32'd0) | (ch_len[g_ch][LP_ALIGN-1:0] != 0) |
                 (ch_src[g_ch][LP_ALIGN-1:0] != 0) | (ch_dst[g_ch][LP_ALIGN-1:0] != 0) |
                 (~ch_ctrl[g_ch][4]) | (~ch_ctrl[g_ch][5]);
  wire [3:0] cfg_alignment = ch_src[grant_ch_r][3:0] |
                            ch_dst[grant_ch_r][3:0] | ch_len[grant_ch_r][3:0];
  wire [2:0] cfg_size = (P_MDW != 128) ? LP_OFSH :
                        (cfg_alignment == 4'd0) ? 3'd4 :
                        (cfg_alignment[2:0] == 3'd0) ? 3'd3 : 3'd2;

  always @(posedge clk) begin
    if (!reset_n) e_size <= LP_OFSH;
    else if (grant_pulse && !grant_bad) e_size <= cfg_size;
  end

  always @(*) begin
    g_found = 1'b0;
    g_ch = 3'd0;
    for (k = 0; k < 7; k = k + 1) begin
      k2 = rr_ptr + k;
      if (k2 > 6) k2 = k2 - 7;
      if (!g_found && pending[k2]) begin
        g_found = 1'b1;
        g_ch = k2[2:0];
      end
    end
  end

  //burst sizing: 1/4/8/16 words, long up to 256 beats
  function [8:0] calc_side;
    input [31:0]addr, rem;
    input [1:0]bcfg;
    input lng;
    input [2:0] beat_size;
    reg [8:0]side;
    reg [10:0]b_l;
    begin
      if (lng) side = 9'd256;
      else case (bcfg)
        2'd0: side = 9'd1;
        2'd1: side = 9'd4;
        2'd2: side = 9'd8;
        default: side = 9'd16;
      endcase
      if (rem < {23'b0, side}) side = rem[8:0];
      case (beat_size)
        3'd4: b_l = (13'h1000 - {1'b0, addr[11:0]}) >> 4;
        3'd3: b_l = (13'h1000 - {1'b0, addr[11:0]}) >> 3;
        default: b_l = (13'h1000 - {1'b0, addr[11:0]}) >> 2;
      endcase
      if (b_l < {2'b0, side}) side = b_l[8:0];
      if (side == 9'd0) side = 9'd1;
      calc_side = side;
    end
  endfunction

  // min(calc_side(...), limit), with limit in 1..63. The zero->one
  // correction commutes with min(limit) because the limit is nonzero.
  function [5:0] calc_prefill;
    input [31:0] addr, rem;
    input [1:0] bcfg;
    input lng;
    input [2:0] beat_size;
    input [5:0] limit;
    reg [5:0] side;
    reg [10:0] b_l;
    begin
      if (lng) side=limit;
      else case (bcfg)
        0: side=1; 1: side=4; 2: side=8; default: side=16;
      endcase
      if (side>limit) side=limit;
      if (rem[31:6]==0 && rem[5:0]<side) side=rem[5:0];
      case (beat_size)
        4: b_l=(13'h1000-{1'b0,addr[11:0]})>>4;
        3: b_l=(13'h1000-{1'b0,addr[11:0]})>>3;
        default: b_l=(13'h1000-{1'b0,addr[11:0]})>>2;
      endcase
      if (b_l[10:6]==0 && b_l[5:0]<side) side=b_l[5:0];
      calc_prefill=(side==0)?6'd1:side;
    end
  endfunction

  //master
  wire [5:0]lvl = rp - wp; //queued words
  wire [8:0] prefill_raw = P_PREFILL_BYTES >> e_size;
  wire [8:0] prefill = (prefill_raw == 0) ? 9'd1 :
                       (prefill_raw > 63) ? 9'd63 : prefill_raw;
  wire [8:0]w_need = w_need_r;
  wire [LP_LANE_BITS-1:0] lane_step = (e_size == 2) ? 1 : (e_size == 3) ? 2 : 0;
  wire [P_MDW-1:0] normalized_rdata = (P_MDW == 128) ? (m_rdata >> (32*r_lane)) : m_rdata;
  //P03 timing: the store queue is read through a registered head so the long
  //path into the destination starts at a flip-flop instead of the LUTRAM write
  //address. The queue itself keeps its free-running (reset-less) RAM form.
  reg  [P_MDW-1:0] w_head;
  reg              w_hvld;
  wire [5:0]       wp_nx = wp + 6'd1;
  wire [P_MDW-1:0] w_head_word = (P_MDW == 128) ? (w_head << (32*w_lane)) : w_head;
  wire [LP_BYTES-1:0] beat_strobes = (e_size == 2) ? 16'h000F :
                                    (e_size == 3) ? 16'h00FF : 16'hFFFF;

  assign m_arid = {P_IDW{1'b0}};
  assign m_araddr = e_rsrc;
  assign m_arlen = (e_rb - 9'd1);
  assign m_arsize = e_size;
  assign m_arburst = 2'b01;
  assign m_arvalid = (rd_st == R_AR);
  assign m_rready = (rd_st == R_DAT) && ((lvl != 6'd63) || wr_err_r);

  assign m_awid = {P_IDW{1'b1}};
  assign m_awaddr = e_wdst;
  assign m_awlen = (e_wb - 9'd1);
  assign m_awsize = e_size;
  assign m_awburst = 2'b01;
  assign m_awvalid = (wr_st == W_AW) && ({3'b0, lvl} >= w_need);
  //An accepted write burst must finish even if its source read fails. Drain
  //available data, then send zero-strobe beats; report the read error at retirement.
  assign m_wvalid = (wr_st == W_DAT) && (w_hvld || rd_err_r);
  assign m_wdata = w_hvld ? w_head_word : {P_MDW{1'b0}};
  assign m_wstrb = w_hvld ?
                   ((P_MDW == 128) ? (beat_strobes << (4*w_lane)) : {LP_BYTES{1'b1}}) :
                   {LP_BYTES{1'b0}};
  assign m_wlast = (e_wleft == 9'd1);
  assign m_bready = (wr_st == W_B);

  //slave
  assign s_awready = !sw_active;
  assign s_wready = sw_active;
  assign s_bid = {P_IDW{1'b0}};
  assign s_bresp = b_resp_r;
  assign s_bvalid = b_valid;

  assign s_arready = !sr_active;
  assign s_rid = {P_IDW{1'b0}};
  assign s_rvalid = sr_active;
  assign s_rdata = rd_mux;
  assign s_rresp = sr_bad ? 2'b10 : 2'b00;
  assign s_rlast = (sr_left == 8'd0);

  //read mux
  always @(*) begin
    rd_mux = 32'h0;
    if (sr_addr[31:12] == 20'h40001) begin
      if (sr_addr[11:8] == 4'h0) begin
        case (sr_addr[4:0])
          5'h00: rd_mux = VER;
          5'h04: rd_mux = {10'b0, st_err[5:0], 2'b0, st_done[5:0], 2'b0, st_busy[5:0]};
          default: rd_mux = 32'h0;
        endcase
      end else if (sr_addr[11:8] == 4'h2) begin
        //P01 read-only frozen snapshot of the last task (0x4000_1200+)
        case (sr_addr[4:2])
          3'd0: rd_mux = 32'h0000_0201; //perf window version
          3'd1: rd_mux = pc_cyc_s;
          3'd2: rd_mux = pc_rb_s;
          3'd3: rd_mux = pc_wb_s;
          3'd4: rd_mux = pc_rw_s;
          3'd5: rd_mux = pc_ww_s;
          3'd6: rd_mux = pc_bst_s;
          default: rd_mux = 32'h0; //0x1C is write-only SNAP
        endcase
      end else if (sr_addr[7:5] <= 3'd5) begin
        case (sr_addr[4:0])
          5'h00: rd_mux = ch_src[sr_addr[7:5]];
          5'h04: rd_mux = ch_dst[sr_addr[7:5]];
          5'h08: rd_mux = ch_len[sr_addr[7:5]];
          5'h0C: rd_mux = ch_ctrl[sr_addr[7:5]];
          5'h10: rd_mux = {29'b0, st_err[sr_addr[7:5]], st_busy[sr_addr[7:5]], st_done[sr_addr[7:5]]};
          5'h14: rd_mux = ch_next[sr_addr[7:5]];
          5'h18: rd_mux = ch_trig[sr_addr[7:5]];
          default: rd_mux = 32'h0;
        endcase
      end
    end
  end

  //irq
  reg [5:0] irq_q;
  always @(*) begin
    for (k3 = 0; k3 < 6; k3 = k3 + 1)
      irq_r[k3] = (st_done[k3] | st_err[k3]) & ch_ctrl[k3][1];
  end  //P02: register the irq lines in the data domain so the CPU-domain 2ff
  //sync never samples a combinational net (CDC-10). One clk_fast cycle delay
  //only affects interrupt latency; firmware polls STATUS, not the IRQ pin.
  always @(posedge clk) begin
    if (!reset_n) irq_q <= 6'h0;
    else          irq_q <= irq_r;
  end
  assign irq = irq_q;

  //P05: virtual channel 6 accepted like a CPU start; completion is reported to
  //the scheduler instead of the CPU IRQ vector (which stays 6 wide).
  assign sc_ready = !pending[6] && !st_busy[6];
  assign sc_done  = done_pulse && (pulse_ch_r == 3'd6);
  assign sc_err   = err_pulse  && (pulse_ch_r == 3'd6);

  //P01 counter body: clear at grant, accumulate while any channel is granted,
  //freeze on completion/error or an explicit SNAP write (write-only 0x121C).
  always @(posedge clk) begin
    if (!reset_n) begin
      pc_cyc <= 32'd0; pc_rb <= 32'd0; pc_wb <= 32'd0;
      pc_rw <= 32'd0; pc_ww <= 32'd0; pc_bst <= 32'd0;
      pc_cyc_s <= 32'd0; pc_rb_s <= 32'd0; pc_wb_s <= 32'd0;
      pc_rw_s <= 32'd0; pc_ww_s <= 32'd0; pc_bst_s <= 32'd0;
    end else begin
      if (grant_pulse) begin
        pc_cyc <= 32'd0; pc_rb <= 32'd0; pc_wb <= 32'd0;
        pc_rw <= 32'd0; pc_ww <= 32'd0; pc_bst <= 32'd0;
      end else if (pc_run) begin
        pc_cyc <= pc_cyc + 32'd1;
        if (pc_rbeat) pc_rb <= pc_rb + {24'b0, pc_rbeat_bytes};
        if (pc_wbeat) pc_wb <= pc_wb + {24'b0, pc_pop8(m_wstrb)};
        if (pc_arb) pc_bst <= pc_bst + 32'd1;
        if (pc_rstall) pc_rw <= pc_rw + 32'd1;
        if (pc_wstall) pc_ww <= pc_ww + 32'd1;
      end
      if (done_pulse || err_pulse || pc_snap_wr) begin
        pc_cyc_s <= pc_cyc; pc_rb_s <= pc_rb; pc_wb_s <= pc_wb;
        pc_rw_s <= pc_rw; pc_ww_s <= pc_ww; pc_bst_s <= pc_bst;
      end
    end
  end

  //blockA
  always @(posedge clk) begin
    if (!reset_n) begin
      for (k = 0; k < 7; k = k + 1) begin
        ch_src[k] <= 32'h0;
        ch_dst[k] <= 32'h0;
        ch_len[k] <= 32'h0;
        ch_ctrl[k] <= 32'h0;
        ch_next[k] <= 32'h0;
        ch_trig[k] <= 32'h0;
      end
      st_done <= 7'h0;
      st_err <= 7'h0;
      pending <= 7'h0;
      ext_d <= 1'b0;
    end else begin
      ext_d <= ext_trig;
      pc_snap_wr <= 1'b0;

      if (grant_pulse) begin
        pending[grant_ch_r] <= 1'b0;
        st_done[grant_ch_r] <= 1'b0;
        st_err[grant_ch_r] <= 1'b0;
      end

      if (done_pulse) begin
        st_done[pulse_ch_r] <= 1'b1;
        if (e_chain_en) pending[e_chain_tgt] <= 1'b1;
      end

      if (err_pulse) st_err[pulse_ch_r] <= 1'b1;

      if (ext_trig && !ext_d) begin
        for (k = 0; k < 6; k = k + 1)
          if ((ch_trig[k][1:0] == 2'd2) && !st_busy[k])
            pending[k] <= 1'b1;
      end

      if (sc_req && sc_ready) begin
        ch_src[6]  <= sc_src;
        ch_dst[6]  <= sc_dst;
        ch_len[6]  <= sc_len;
        ch_ctrl[6] <= sc_ctrl;
        ch_next[6] <= 32'h0;
        ch_trig[6] <= 32'h0;
        pending[6] <= 1'b1;
      end

      if (sw_active && s_wvalid) begin
        if (sw_global) begin
        end else if (sw_pwin) begin
          //0x1C SNAP: WO bit0 freezes the live counters into the read snapshot
          if ((sw_addr[4:2] == 3'd7) && wmask[0] && s_wdata[0]) pc_snap_wr <= 1'b1;
        end else if (sw_chan) begin
          case (sw_addr[4:0])
            5'h00: ch_src[sw_addr[7:5]] <= (ch_src[sw_addr[7:5]] & ~wmask) | wdatam;
            5'h04: ch_dst[sw_addr[7:5]] <= (ch_dst[sw_addr[7:5]] & ~wmask) | wdatam;
            5'h08: ch_len[sw_addr[7:5]] <= (ch_len[sw_addr[7:5]] & ~wmask) | wdatam;
            5'h0C: begin
              ch_ctrl[sw_addr[7:5]] <= (ch_ctrl[sw_addr[7:5]] & ~wmask) | (wdatam & ~32'h1);
              if (wmask[0] & s_wdata[0]) begin
                if (!st_busy[sw_addr[7:5]]) pending[sw_addr[7:5]] <= 1'b1; //software_start
              end
            end
            5'h10: begin //W1C
              if (wmask[0] & s_wdata[0]) st_done[sw_addr[7:5]] <= 1'b0;
              if (wmask[2] & s_wdata[2]) st_err[sw_addr[7:5]] <= 1'b0;
            end
            5'h14: ch_next[sw_addr[7:5]] <= (ch_next[sw_addr[7:5]] & ~wmask) | wdatam;
            5'h18: ch_trig[sw_addr[7:5]] <= (ch_trig[sw_addr[7:5]] & ~wmask) | wdatam;
            default: ;
          endcase
        end
      end
    end
  end

  //engine coordinator
  always @(posedge clk) begin
    if (!reset_n) begin
      co_st <= C_IDLE;
      e_ch <= 3'd0;
      e_bcfg <= 2'd0;
      e_chain_en <= 1'b0;
      e_chain_tgt <= 3'd0;
      rr_ptr <= 3'd0;
      grant_pulse <= 1'b0;
      done_pulse <= 1'b0;
      err_pulse <= 1'b0;
      grant_ch_r <= 3'd0;
      pulse_ch_r <= 3'd0;
      st_busy <= 6'h0;
      fin_armed <= 1'b0;
      grant_bad <= 1'b0;
    end else begin
      grant_pulse <= 1'b0;
      done_pulse <= 1'b0;
      err_pulse <= 1'b0;

      case (co_st)
        C_IDLE: begin
          if (g_found) begin
            rr_ptr <= g_ch + 3'd1;
            grant_pulse <= 1'b1;
            grant_ch_r <= g_ch;
            grant_bad <= bad_cfg;
            if (bad_cfg) begin
              err_pulse <= 1'b1;
              pulse_ch_r <= g_ch;
            end else begin
              st_busy[g_ch] <= 1'b1;
              e_ch <= g_ch;
              e_bcfg <= ch_ctrl[g_ch][3:2];
              e_chain_en <= ch_next[g_ch][3];
              e_chain_tgt <= ch_next[g_ch][2:0];
              fin_armed <= 1'b0;
              co_st <= C_RUN;
            end
          end
        end

        C_RUN: begin
          if (!fin_armed) begin
            if (!rd_fin && !wr_fin) fin_armed <= 1'b1; //pumps took the grant
          end else if (rd_fin && wr_fin) begin
            st_busy[e_ch] <= 1'b0;
            pulse_ch_r <= e_ch;
            if (rd_err_r || wr_err_r) err_pulse <= 1'b1;
            else done_pulse <= 1'b1;
            co_st <= C_IDLE;
          end
        end

        default: co_st <= C_IDLE;
      endcase
    end
  end

  wire rdot_err = rd_err_r || (m_rvalid && m_rready && (m_rresp != 2'b00));
  wire wdot_err = wr_err_r || (m_bvalid && (m_bresp != 2'b00));
  wire [12:0] rburst_bytes = (e_size == 4) ? {e_rb,4'b0} :
                             (e_size == 3) ? {1'b0,e_rb,3'b0} : {2'b0,e_rb,2'b0};
  wire [12:0] wburst_bytes = (e_size == 4) ? {e_wb,4'b0} :
                             (e_size == 3) ? {1'b0,e_wb,3'b0} : {2'b0,e_wb,2'b0};
  wire [31:0]rnxt_src = e_rsrc + rburst_bytes;
  wire [31:0]rnxt_rem = e_rcnt - {23'b0, e_rb};
  //loop-back sizing: algebraically equal to calc_side(rnxt_src,rnxt_rem,e_rbcfg,e_rlong)
  //reshaped so the 32b subtract stays off the critical path: rem<side0 <=> cnt < rb+side0
  wire [8:0]  rnom   = e_rlong ? 9'd256 : (e_rbcfg == 2'd0) ? 9'd1 : (e_rbcfg == 2'd1) ? 9'd4 : (e_rbcfg == 2'd2) ? 9'd8 : 9'd16;
  wire [9:0]  rlim   = {1'b0, e_rb} + {1'b0, rnom};
  wire        rshort = (e_rcnt[31:10] == 22'd0) && (e_rcnt[9:0] < rlim);
  wire [8:0]  rside  = rshort ? (e_rcnt[8:0] - e_rb) : rnom;
  wire [10:0] rpage = (e_size==4) ? 11'd256 : (e_size==3) ? 11'd512 : 11'd1024;
  wire [10:0] rpage_left = (e_size==4) ? (11'd256-{3'b0,e_rsrc[11:4]}) :
                                  (e_size==3) ? (11'd512-{2'b0,e_rsrc[11:3]}) :
                                               (11'd1024-{1'b0,e_rsrc[11:2]});
  wire [10:0] rpage_after = rpage_left - {2'b0,e_rb};
  wire [10:0] rb_l = (rpage_after==0) ? rpage : rpage_after;
  wire [8:0]  rnxt_b0= (rb_l < {2'b0, rside}) ? rb_l[8:0] : rside;
  wire [8:0]  rnxt_b = (rnxt_b0 == 9'd0) ? 9'd1 : rnxt_b0;
  wire [31:0]wnxt_dst = e_wdst + wburst_bytes;
  wire [31:0]wnxt_rem = e_wcnt - {23'b0, e_wb};
  wire [8:0]  wnom   = e_wlong ? 9'd256 : (e_wbcfg == 2'd0) ? 9'd1 : (e_wbcfg == 2'd1) ? 9'd4 : (e_wbcfg == 2'd2) ? 9'd8 : 9'd16;
  wire [9:0]  wlim   = {1'b0, e_wb} + {1'b0, wnom};
  wire        wshort = (e_wcnt[31:10] == 22'd0) && (e_wcnt[9:0] < wlim);
  wire [8:0]  wside  = wshort ? (e_wcnt[8:0] - e_wb) : wnom;
  wire [10:0] wpage = (e_size==4) ? 11'd256 : (e_size==3) ? 11'd512 : 11'd1024;
  wire [10:0] wpage_left = (e_size==4) ? (11'd256-{3'b0,e_wdst[11:4]}) :
                                  (e_size==3) ? (11'd512-{2'b0,e_wdst[11:3]}) :
                                               (11'd1024-{1'b0,e_wdst[11:2]});
  wire [10:0] wpage_after = wpage_left - {2'b0,e_wb};
  wire [10:0] wb_l = (wpage_after==0) ? wpage : wpage_after;
  wire [8:0]  wnxt_b0= (wb_l < {2'b0, wside}) ? wb_l[8:0] : wside;
  wire [8:0]  wnxt_b = (wnxt_b0 == 9'd0) ? 9'd1 : wnxt_b0;

  //Address phases provide a full cycle to prepare the next burst while the
  //current payload is moving. Keep boundary arithmetic off the last-beat path.
  always @(posedge clk) begin
    if (!reset_n) begin rnext_b_r <= 1; wnext_b_r <= 1; end
    else begin
      if (rd_st == R_AR) rnext_b_r <= rnxt_b;
      if (wr_st == W_AW) wnext_b_r <= wnxt_b;
    end
  end

  //read pump
  always @(posedge clk) begin
    if (!reset_n) begin
      rd_st <= R_IDLE;
      e_rsrc <= 32'h0;
      e_rcnt <= 32'h0;
      e_rb <= 9'd1;
      e_rleft <= 9'd0;
      e_rbcfg <= 2'd0;
      e_rlong <= 1'b0;
      rd_fin <= 1'b0;
      rd_err_r <= 1'b0;
      rp <= 6'd0;
      r_lane <= 0;
    end else begin
      if (grant_pulse) begin
        if (grant_bad) begin
          rd_st <= R_IDLE;
          rd_fin <= 1'b0;
        end else begin
          rd_st <= R_CALC;   //split stage: burst sizing computed from the freshly latched regs
          e_rsrc <= ch_src[grant_ch_r];
          e_rcnt <= ch_len[grant_ch_r] >> cfg_size;
          r_lane <= ch_src[grant_ch_r] >> 2;
          e_rbcfg <= ch_ctrl[grant_ch_r][3:2];
          e_rlong <= ch_ctrl[grant_ch_r][6];
          rd_fin <= 1'b0;
          rd_err_r <= 1'b0;
          rp <= 6'd0;
        end
      end else if (rd_st == R_CALC) begin
        e_rb <= calc_side(e_rsrc, e_rcnt, e_rbcfg, e_rlong, e_size);
        e_rleft <= calc_side(e_rsrc, e_rcnt, e_rbcfg, e_rlong, e_size);
        rd_st <= R_AR;
      end else if (rd_st == R_AR) begin
        //ARVALID cannot be withdrawn after a write error. Complete the
        //already offered transaction, discarding its R beats if necessary.
        if (m_arready) begin
          rd_st <= R_DAT;
        end
      end else if (rd_st == R_DAT) begin
        if (m_rvalid && m_rready) begin
          if (!wr_err_r) rp <= rp + 6'd1;
          r_lane <= r_lane + lane_step;
          if (e_rleft == 9'd1) begin
            if (e_rcnt == {23'b0, e_rb}) begin
              rd_st <= R_IDLE;
              rd_fin <= 1'b1;
              if (rdot_err || wr_err_r) rd_err_r <= 1'b1;
            end else if (rdot_err || wr_err_r) begin
              rd_fin <= 1'b1;
              rd_err_r <= 1'b1;
              rd_st <= R_IDLE;
            end else begin
              e_rsrc <= rnxt_src;
              e_rcnt <= rnxt_rem;
              e_rb <= rnext_b_r;
              e_rleft <= rnext_b_r;
              rd_st <= R_AR;
            end
          end else begin
            e_rleft <= e_rleft - 9'd1;
          end
        end
      end
    end
  end

  //queue write (no reset, ram friendly)
  always @(posedge clk) begin
    if (m_rvalid && m_rready && !wr_err_r)
      e_buf[rp[5:0]] <= normalized_rdata;
  end

  //store queue output register (first-word-fall-through, full 1 beat/cycle
  //throughput). One extra cycle of latency at an empty-to-non-empty transition.
  always @(posedge clk) begin
    if (!reset_n) begin
      w_hvld <= 1'b0;
      w_head <= {P_MDW{1'b0}};
    end else if (grant_pulse) begin
      w_hvld <= 1'b0;
    end else if (w_hvld) begin
      if (m_wvalid && m_wready) begin
        w_head <= e_buf[wp_nx];
        w_hvld <= (lvl > 6'd1);
      end
    end else if (lvl != 6'd0) begin
      w_head <= e_buf[wp[5:0]];
      w_hvld <= 1'b1;
    end
  end

  //write pump
  always @(posedge clk) begin
    if (!reset_n) begin
      wr_st <= W_IDLE;
      e_wdst <= 32'h0;
      e_wcnt <= 32'h0;
      e_wb <= 9'd1;
      e_wleft <= 9'd0;
      e_wbcfg <= 2'd0;
      e_wlong <= 1'b0;
      wr_fin <= 1'b0;
      wr_err_r <= 1'b0;
      wp <= 6'd0;
      w_lane <= 0;
      w_need_r <= 1;
    end else begin
      if (grant_pulse) begin
        if (grant_bad) begin
          wr_st <= W_IDLE;
          wr_fin <= 1'b0;
        end else begin
          wr_st <= W_CALC;   //split stage: burst sizing computed from the freshly latched regs
          e_wdst <= ch_dst[grant_ch_r];
          e_wcnt <= ch_len[grant_ch_r] >> cfg_size;
          w_lane <= ch_dst[grant_ch_r] >> 2;
          e_wbcfg <= ch_ctrl[grant_ch_r][3:2];
          e_wlong <= ch_ctrl[grant_ch_r][6];
          wr_fin <= 1'b0;
          wr_err_r <= 1'b0;
          wp <= 6'd0;
        end
      end else if (wr_st == W_CALC) begin
        e_wb <= calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size);
        e_wleft <= calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size);
        w_need_r <= calc_prefill(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size, prefill[5:0]);
        wr_st <= W_AW;
      end else if (wr_st == W_AW) begin
        if ({3'b0, lvl} >= w_need) begin
          if (m_awready) begin
            wr_st <= W_DAT;
          end
        end else if (rd_err_r) begin
          wr_fin <= 1'b1;
          wr_err_r <= 1'b1;
          wr_st <= W_IDLE;
        end
      end else if (wr_st == W_DAT) begin
        if (m_wvalid && m_wready) begin
          if (lvl != 0) wp <= wp + 6'd1;
          w_lane <= w_lane + lane_step;
          if (e_wleft == 9'd1) begin
            wr_st <= W_B;
          end else begin
            e_wleft <= e_wleft - 9'd1;
          end
        end
      end else if (wr_st == W_B) begin
        if (m_bvalid) begin
          if (e_wcnt == {23'b0, e_wb}) begin
            wr_fin <= 1'b1;
            wr_st <= W_IDLE;
            if (wdot_err || rd_err_r) wr_err_r <= 1'b1;
          end else if (wdot_err || rd_err_r) begin
            wr_fin <= 1'b1;
            wr_err_r <= 1'b1;
            wr_st <= W_IDLE;
          end else begin
            e_wcnt <= wnxt_rem;
            e_wdst <= wnxt_dst;
            e_wb <= wnext_b_r;
            e_wleft <= wnext_b_r;
            w_need_r <= (wnext_b_r > prefill) ? prefill : wnext_b_r;
            wr_st <= W_AW;
          end
        end
      end
    end
  end

  //blockC
  always @(posedge clk) begin
    if (!reset_n) begin
      sw_active <= 1'b0;
      sw_addr <= 32'h0;
      sw_bad <= 1'b0;
      b_valid <= 1'b0;
      b_resp_r <= 2'b00;
    end else begin
      if (b_valid && s_bready) b_valid <= 1'b0;
      if (!sw_active) begin
        if (s_awvalid) begin
          sw_active <= 1'b1;
          sw_addr <= s_awaddr;
          sw_bad <= ~(s_awaddr[31:12] == 20'h40001);
        end
      end else if (s_wvalid) begin
        sw_addr <= sw_addr + 32'd4;
        if (s_wlast) begin
          sw_active <= 1'b0;
          b_valid <= 1'b1;
          b_resp_r <= sw_bad ? 2'b10 : 2'b00;
        end
      end
    end
  end

  //blockD
  always @(posedge clk) begin
    if (!reset_n) begin
      sr_active <= 1'b0;
      sr_addr <= 32'h0;
      sr_left <= 8'h0;
      sr_bad <= 1'b0;
    end else begin
      if (!sr_active) begin
        if (s_arvalid) begin
          sr_active <= 1'b1;
          sr_addr <= s_araddr;
          sr_left <= s_arlen;
          sr_bad <= ~(s_araddr[31:12] == 20'h40001);
        end
      end else begin
        if (s_rvalid && s_rready) begin
          if (sr_left == 8'd0) begin
            sr_active <= 1'b0;
          end else begin
            sr_left <= sr_left - 8'd1;
            sr_addr <= sr_addr + 32'd4;
          end
        end
      end
    end
  end

endmodule
