`timescale 1ns/1ps
module dma6 #(
  parameter   integer P_IDW = 1,
  parameter   integer P_MDW = 32          //master data width: 32 (legacy) or 64 (64-bit data plane); slave stays 32-bit
) (
  input   wire             clk,
  input   wire             reset_n,
  input   wire             ext_trig,
  output  wire [5:0]       irq,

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
  localparam  integer LP_BYTES = P_MDW / 8;               //4 or 8: bytes per beat
  localparam  integer LP_OFSH  = (P_MDW == 64) ? 3 : 2;   //addr bits below one beat (=shift for beats)
  localparam [1:0] C_IDLE=2'd0, C_RUN=2'd1;
  localparam [2:0] R_IDLE=3'd0, R_AR=3'd1, R_DAT=3'd2, R_CALC=3'd3;
  localparam [2:0] W_IDLE=3'd0, W_AW=3'd1, W_DAT=3'd2, W_B=3'd3, W_CALC=3'd4;

  //channel_registers(block A)
  reg [31:0]ch_src [0:5];
  reg [31:0]ch_dst [0:5];
  reg [31:0]ch_len [0:5];
  reg [31:0]ch_ctrl [0:5];
  reg [31:0]ch_next [0:5];
  reg [31:0]ch_trig [0:5];
  reg [5:0]st_done, st_err, pending;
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
  reg [5:0]st_busy;
  reg fin_armed;
  reg grant_bad;

  //read pump
  reg [2:0]rd_st;
  reg [31:0]e_rsrc, e_rcnt;
  reg [8:0]e_rb, e_rleft;
  reg [1:0]e_rbcfg;
  reg e_rlong;
  reg rd_fin, rd_err_r;

  //write pump
  reg [2:0]wr_st;
  reg [31:0]e_wdst, e_wcnt;
  reg [8:0]e_wb, e_wleft;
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

  wire bad_cfg = (ch_len[g_ch] == 32'd0) | (ch_len[g_ch][LP_OFSH-1:0] != 0) |
                 (ch_src[g_ch][LP_OFSH-1:0] != 0) | (ch_dst[g_ch][LP_OFSH-1:0] != 0) |
                 (~ch_ctrl[g_ch][4]) | (~ch_ctrl[g_ch][5]);

  always @(*) begin
    g_found = 1'b0;
    g_ch = 3'd0;
    for (k = 0; k < 6; k = k + 1) begin
      k2 = rr_ptr + k;
      if (k2 > 5) k2 = k2 - 6;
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
      b_l = (32'h1000 - (addr & 32'hFFF)) >> LP_OFSH;
      if (b_l < {2'b0, side}) side = b_l[8:0];
      if (side == 9'd0) side = 9'd1;
      calc_side = side;
    end
  endfunction

  //master
  wire [5:0]lvl = rp - wp; //queued words
  wire [8:0]w_need = (e_wb > 9'd16) ? 9'd16 : e_wb; //pre-fill before AW

  assign m_arid = {P_IDW{1'b0}};
  assign m_araddr = e_rsrc;
  assign m_arlen = (e_rb - 9'd1);
  assign m_arsize = (P_MDW == 64) ? 3'b011 : 3'b010;
  assign m_arburst = 2'b01;
  assign m_arvalid = (rd_st == R_AR);
  assign m_rready = (rd_st == R_DAT) && (lvl != 6'd63);

  assign m_awid = {P_IDW{1'b1}};
  assign m_awaddr = e_wdst;
  assign m_awlen = (e_wb - 9'd1);
  assign m_awsize = (P_MDW == 64) ? 3'b011 : 3'b010;
  assign m_awburst = 2'b01;
  assign m_awvalid = (wr_st == W_AW) && ({3'b0, lvl} >= w_need);
  assign m_wvalid = (wr_st == W_DAT) && (lvl != 6'd0);
  assign m_wdata = e_buf[wp[5:0]];
  assign m_wstrb = {(P_MDW/8){1'b1}};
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
          5'h04: rd_mux = {10'b0, st_err, 2'b0, st_done, 2'b0, st_busy};
          default: rd_mux = 32'h0;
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
  always @(*) begin
    for (k3 = 0; k3 < 6; k3 = k3 + 1)
      irq_r[k3] = (st_done[k3] | st_err[k3]) & ch_ctrl[k3][1];
  end
  assign irq = irq_r;

  //blockA
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      for (k = 0; k < 6; k = k + 1) begin
        ch_src[k] <= 32'h0;
        ch_dst[k] <= 32'h0;
        ch_len[k] <= 32'h0;
        ch_ctrl[k] <= 32'h0;
        ch_next[k] <= 32'h0;
        ch_trig[k] <= 32'h0;
      end
      st_done <= 6'h0;
      st_err <= 6'h0;
      pending <= 6'h0;
      ext_d <= 1'b0;
    end else begin
      ext_d <= ext_trig;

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

      if (sw_active && s_wvalid) begin
        if (sw_global) begin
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
  always @(posedge clk or negedge reset_n) begin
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
  wire [31:0]rnxt_src = e_rsrc + {e_rb, {LP_OFSH{1'b0}}};
  wire [31:0]rnxt_rem = e_rcnt - {23'b0, e_rb};
  //loop-back sizing: algebraically equal to calc_side(rnxt_src,rnxt_rem,e_rbcfg,e_rlong)
  //reshaped so the 32b subtract stays off the critical path: rem<side0 <=> cnt < rb+side0
  wire [8:0]  rnom   = e_rlong ? 9'd256 : (e_rbcfg == 2'd0) ? 9'd1 : (e_rbcfg == 2'd1) ? 9'd4 : (e_rbcfg == 2'd2) ? 9'd8 : 9'd16;
  wire [9:0]  rlim   = {1'b0, e_rb} + {1'b0, rnom};
  wire        rshort = (e_rcnt[31:10] == 22'd0) && (e_rcnt[9:0] < rlim);
  wire [8:0]  rside  = rshort ? (e_rcnt[8:0] - e_rb) : rnom;
  wire [12:0] radd_l = {1'b0, e_rsrc[11:0]} + {1'b0, e_rb, {LP_OFSH{1'b0}}};
  wire [10:0] rb_l   = (13'h1000 - {1'b0, radd_l[11:0]}) >> LP_OFSH;
  wire [8:0]  rnxt_b0= (rb_l < {2'b0, rside}) ? rb_l[8:0] : rside;
  wire [8:0]  rnxt_b = (rnxt_b0 == 9'd0) ? 9'd1 : rnxt_b0;
  wire [31:0]wnxt_dst = e_wdst + {e_wb, {LP_OFSH{1'b0}}};
  wire [31:0]wnxt_rem = e_wcnt - {23'b0, e_wb};
  wire [8:0]  wnom   = e_wlong ? 9'd256 : (e_wbcfg == 2'd0) ? 9'd1 : (e_wbcfg == 2'd1) ? 9'd4 : (e_wbcfg == 2'd2) ? 9'd8 : 9'd16;
  wire [9:0]  wlim   = {1'b0, e_wb} + {1'b0, wnom};
  wire        wshort = (e_wcnt[31:10] == 22'd0) && (e_wcnt[9:0] < wlim);
  wire [8:0]  wside  = wshort ? (e_wcnt[8:0] - e_wb) : wnom;
  wire [12:0] wadd_l = {1'b0, e_wdst[11:0]} + {1'b0, e_wb, {LP_OFSH{1'b0}}};
  wire [10:0] wb_l   = (13'h1000 - {1'b0, wadd_l[11:0]}) >> LP_OFSH;
  wire [8:0]  wnxt_b0= (wb_l < {2'b0, wside}) ? wb_l[8:0] : wside;
  wire [8:0]  wnxt_b = (wnxt_b0 == 9'd0) ? 9'd1 : wnxt_b0;

  //read pump
  always @(posedge clk or negedge reset_n) begin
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
    end else begin
      if (grant_pulse) begin
        if (grant_bad) begin
          rd_st <= R_IDLE;
          rd_fin <= 1'b0;
        end else begin
          rd_st <= R_CALC;   //split stage: burst sizing computed from the freshly latched regs
          e_rsrc <= ch_src[grant_ch_r];
          e_rcnt <= ch_len[grant_ch_r] >> LP_OFSH;
          e_rbcfg <= ch_ctrl[grant_ch_r][3:2];
          e_rlong <= ch_ctrl[grant_ch_r][6];
          rd_fin <= 1'b0;
          rd_err_r <= 1'b0;
          rp <= 6'd0;
        end
      end else if (rd_st == R_CALC) begin
        e_rb <= calc_side(e_rsrc, e_rcnt, e_rbcfg, e_rlong);
        e_rleft <= calc_side(e_rsrc, e_rcnt, e_rbcfg, e_rlong);
        rd_st <= R_AR;
      end else if (rd_st == R_AR) begin
        if (wr_err_r) begin
          rd_fin <= 1'b1;
          rd_err_r <= 1'b1;
          rd_st <= R_IDLE;
        end else if (m_arready) begin
          rd_st <= R_DAT;
        end
      end else if (rd_st == R_DAT) begin
        if (m_rvalid && m_rready) begin
          rp <= rp + 6'd1;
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
              e_rb <= rnxt_b;
              e_rleft <= rnxt_b;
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
    if (m_rvalid && m_rready)
      e_buf[rp[5:0]] <= m_rdata;
  end

  //write pump
  always @(posedge clk or negedge reset_n) begin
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
    end else begin
      if (grant_pulse) begin
        if (grant_bad) begin
          wr_st <= W_IDLE;
          wr_fin <= 1'b0;
        end else begin
          wr_st <= W_CALC;   //split stage: burst sizing computed from the freshly latched regs
          e_wdst <= ch_dst[grant_ch_r];
          e_wcnt <= ch_len[grant_ch_r] >> LP_OFSH;
          e_wbcfg <= ch_ctrl[grant_ch_r][3:2];
          e_wlong <= ch_ctrl[grant_ch_r][6];
          wr_fin <= 1'b0;
          wr_err_r <= 1'b0;
          wp <= 6'd0;
        end
      end else if (wr_st == W_CALC) begin
        e_wb <= calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong);
        e_wleft <= calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong);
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
          wp <= wp + 6'd1;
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
            e_wb <= wnxt_b;
            e_wleft <= wnxt_b;
            wr_st <= W_AW;
          end
        end
      end
    end
  end

  //blockC
  always @(posedge clk or negedge reset_n) begin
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
  always @(posedge clk or negedge reset_n) begin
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
