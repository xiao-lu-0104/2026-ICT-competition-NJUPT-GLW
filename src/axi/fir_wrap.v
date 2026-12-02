`timescale 1ns/1ps
// P02: local transaction/page state resets synchronously with the data clock.
// System reset flushes all endpoints; reset covers a valid clock edge.

module fir_wrap #(
  parameter   integer P_IDW                  = 1,
  parameter   integer P_TAPS                 = 82,
  parameter   integer P_FIR_SPC              = 2,   //2 = dual core (32-bit stream words), 4 = quad core (64-bit stream words)
  parameter   integer P_DW                   = 32,  //32/64/128-bit AXI; wide builds keep the four-lane FIR
  parameter   integer P_INPUT_SAMPLE_RATE_HZ = 1_000_000,
  parameter   integer P_SCHED_EN = 0,       //P05 block scheduler (0 = disabled)
  parameter   integer P_DATA_FRAC_BITS       = 15,
  parameter   integer P_COEFF_FRAC_BITS      = 15,
  parameter   integer P_OUTPUT_FRAC_BITS     = 15
) (
  input   wire             clk,
  input   wire             reset_n,
  output  wire             o_done,

  input   wire [P_IDW-1:0] s_awid,
  input   wire [31:0]      s_awaddr,
  input   wire [7:0]       s_awlen,
  input   wire [2:0]       s_awsize,
  input   wire [1:0]       s_awburst,
  input   wire             s_awvalid,
  output  wire             s_awready,
  input   wire [P_DW-1:0]  s_wdata,
  input   wire [P_DW/8-1:0]s_wstrb,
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
  output  wire [P_DW-1:0]  s_rdata,
  output  wire [1:0]       s_rresp,
  output  wire             s_rlast,
  output  wire             s_rvalid,
  input   wire             s_rready,

  //P05 block scheduler: DMA virtual-channel handshake (data domain)
  output  wire             sc_req,
  output  wire [31:0]      sc_src,
  output  wire [31:0]      sc_dst,
  output  wire [31:0]      sc_len,
  output  wire [31:0]      sc_ctrl,
  input   wire             sc_ready,
  input   wire             sc_done,
  input   wire             sc_err
);

  localparam integer NCOEF = (P_TAPS + 1) / 2;
  localparam integer LP_BYTES = P_DW / 8;   //bytes per AXI beat (4 or 8)
  localparam integer LP_OFF = $clog2(LP_BYTES);

  localparam [2:0] F_IDLE=3'd0, F_LOAD=3'd1, F_COMMIT=3'd2, F_RUN=3'd3, F_RESET=3'd4, F_HCLR=3'd5, F_DRAIN=3'd6;

  //2-page buffers; word = {sample 2j+1, sample 2j}
  reg [15:0]coeff_stage [0:P_TAPS-1];
  reg general_mode_r;
  wire [6:0] load_count = general_mode_r ? P_TAPS : NCOEF;
  (* ram_style = "distributed" *) reg [16*P_FIR_SPC-1:0]in_buf [0:511];
  (* ram_style = "distributed" *) reg [16*P_FIR_SPC-1:0]out_buf [0:511];
  //128-bit bus: two independent 64-bit banks. Each core beat accesses one
  //bank; a bus beat accesses both. Two pages retain the existing 1KB windows.
  (* ram_style = "distributed" *) reg [63:0] in_even [0:127];
  (* ram_style = "distributed" *) reg [63:0] in_odd  [0:127];
  (* ram_style = "block" *) reg [63:0] out_even[0:127];
  (* ram_style = "block" *) reg [63:0] out_odd [0:127];
  reg [8:0]block_len;
  reg busy_r;
  reg done_r;
  reg done_pulse;

  //engine
  reg [2:0]f_state;
  reg [6:0]coeff_idx;
  reg [8:0]feed_idx;
  reg [8:0]out_idx;
  reg core_rst_r;
  reg [1:0]rst_cnt;
  reg cont_mode_r;
  reg pack_mode_r;
  reg in_page_r;
  reg out_page_r;
  reg cur_in_page;
  reg cur_out_page;
  reg init_done;
  reg start_d; //1-cycle delayed start (page/mode latch)
  //P04: history_clear keeps the committed coefficient bank; coeff_dirty
  //forces a full RESET->LOAD->COMMIT (power-on and after any coefficient write)
  reg hist_clr_r;
  reg coeff_dirty;
  reg [31:0] coeff_ver;
  //P05 scheduler hooks
  reg        sch_start_d;
  wire [31:0] sc_rdata;
  wire       sch_start, sch_blen_wr, sch_cont, sch_in_page, sch_out_page;
  wire [8:0] sch_blen;

  //slave write
  reg sw_active, sw_bad;
  reg [31:0]sw_addr;
  reg [2:0] sw_size;
  wire [LP_OFF:0] sw_step = {{LP_OFF{1'b0}},1'b1} << sw_size;
  reg b_valid;
  reg [1:0]b_resp_r;
  reg [P_IDW-1:0]b_id_r;

  //slave read
  reg sr_active, sr_bad;
  reg [31:0]sr_addr;
  reg [2:0] sr_size;
  wire [LP_OFF:0] sr_step = {{LP_OFF{1'b0}},1'b1} << sr_size;
  reg [7:0]sr_left;
  reg [P_IDW-1:0]r_id_r;

  reg [31:0]rd_mux32;
  reg [P_DW-1:0]rd_mux;
  reg [P_DW-1:0]read_data_r;
  reg [63:0] read_out_even_r, read_out_odd_r;
  reg read_output_r;

  //lane-aware register interface: on a 64-bit port a 32-bit access sits in the half selected by addr[2];
  //on the legacy 32-bit port everything is lane 0
  wire [3:0]  wstrb_l = s_wstrb >> ((P_DW > 32) ? 4*(sw_addr[LP_OFF-1:0] >> 2) : 0);
  wire [31:0] wdat_l  = s_wdata >> ((P_DW > 32) ? 32*(sw_addr[LP_OFF-1:0] >> 2) : 0);
  wire [31:0] wmask_l = {{8{wstrb_l[3]}}, {8{wstrb_l[2]}}, {8{wstrb_l[1]}}, {8{wstrb_l[0]}}};
  integer bp;

  wire bus_wr = sw_active && s_wvalid && !sw_bad;
  wire wr_regs = bus_wr && (sw_addr[11:8] == 4'h0);
  wire wr_ctrl = wr_regs && (sw_addr[7:2] == 6'd0);
  wire wr_stat = wr_regs && (sw_addr[7:2] == 6'd1);
  wire wr_blen = wr_regs && (sw_addr[7:2] == 6'd3);
  // Keep the legacy 41-tap window; the complete independent bank is at
  // +0xC00..+0xD44, clear of audio (+0x200) and scheduler (+0x300).
  wire addr_coeff_legacy = (sw_addr[11:8] == 4'h1) && (sw_addr[7:2] < NCOEF);
  wire addr_coeff_full = (sw_addr[11:9] == 3'b110) && (sw_addr[8:2] < P_TAPS);
  wire wr_coeff = bus_wr && (addr_coeff_legacy || addr_coeff_full);
  wire [6:0] wr_coeff_index = addr_coeff_full ? sw_addr[8:2] : {1'b0,sw_addr[7:2]};
  wire wr_inbuf = bus_wr && (sw_addr[11:10] == 2'b01);
  wire wr_pg = (sw_addr[31:12] == 20'h40002);
  wire [7:0]wr_widx = (P_FIR_SPC == 4) ? sw_addr[9:3] : (pack_mode_r ? sw_addr[9:2] : sw_addr[9:3]);
  wire start_evt = wr_ctrl && wmask_l[0] && wdat_l[0];
  wire clr_done_evt = wr_stat && wmask_l[1] && wdat_l[1];
  wire wr_psnap = wr_regs && (sw_addr[7:2] == 6'd6); //0x18 WO: freeze counters

  //---- P01: block performance counters (data domain, frozen per block) ----
  //Window = accepted start .. done_pulse. INW/OUTW count consumed samples,
  //INWAIT = input valid&&!ready cycles (backpressure from the core side),
  //OUTBP = output valid&&!ready cycles (backpressure from the reader).
  reg [31:0] fc_cyc_s, fc_run_s, fc_inw_s, fc_outw_s, fc_iw_s, fc_ob_s, fc_blen_s;
  reg [31:0] fc_cyc, fc_run, fc_inw, fc_outw, fc_iw, fc_ob;
  reg        fc_snap_wr;
  // Strict overlap window: after the first output transfer, through the
  // last input transfer. All MAC clocks count, including the second
  // arithmetic phase in general mode. Input fill/output drain are excluded.
  reg steady_seen;
  reg [31:0] steady_cycles, steady_samples;
  reg [31:0] steady_cycles_s, steady_samples_s;

  //fir core stream ports
  wire s_axis_data_tready;
  wire [16*P_FIR_SPC-1:0]s_axis_data_tdata;
  wire m_axis_data_tvalid;
  wire [16*P_FIR_SPC-1:0]m_axis_data_tdata;
  wire s_axis_reload_tready;
  wire [15:0]s_axis_reload_tdata;
  wire s_axis_config_tready;
  wire s_axis_reload_tvalid = (f_state == F_LOAD);
  wire s_axis_reload_tlast = (coeff_idx == load_count - 1);
  wire s_axis_config_tvalid = (f_state == F_COMMIT);
  wire [31:0]s_axis_config_tdata = {31'd0,general_mode_r};
  wire s_axis_config_tlast = 1'b1;
  wire [8:0]feed_words = (block_len + P_FIR_SPC - 1) >> ((P_FIR_SPC == 2) ? 1 : 2);
  wire [8:0]out_words = (block_len + P_FIR_SPC - 1) >> ((P_FIR_SPC == 2) ? 1 : 2);

  wire s_axis_data_tvalid = (f_state == F_RUN) && (feed_idx < feed_words);
  wire m_axis_data_tready = (f_state == F_RUN);

  assign s_axis_reload_tdata = coeff_stage[coeff_idx];
  assign s_axis_data_tdata = (P_DW == 128) ?
      (feed_idx[0] ? in_odd[{cur_in_page, feed_idx[6:1]}] :
                     in_even[{cur_in_page, feed_idx[6:1]}]) :
      in_buf[{cur_in_page, feed_idx[7:0]}];

  wire feed_fire = s_axis_data_tvalid && s_axis_data_tready;
  wire out_fire = m_axis_data_tvalid && m_axis_data_tready;

  //block A: bus writes
  always @(posedge clk) begin
    if (!reset_n) begin
      block_len <= 9'd0;
      cont_mode_r <= 1'b0;
      pack_mode_r <= 1'b0;
      in_page_r <= 1'b0;
      out_page_r <= 1'b0;
      start_d <= 1'b0;
      sch_start_d <= 1'b0;
      general_mode_r <= 1'b0;
      fc_snap_wr <= 1'b0;
    end else begin
      start_d <= start_evt;
      sch_start_d <= sch_start;
      fc_snap_wr <= 1'b0;
      if (wr_psnap) fc_snap_wr <= 1'b1;
      if (sch_blen_wr && !busy_r) block_len <= sch_blen;
      if (wr_blen && !busy_r) block_len <= wdat_l[8:0];
      if (wr_ctrl && wmask_l[0]) begin
        if (!busy_r && P_FIR_SPC == 4) general_mode_r <= wdat_l[5];
        cont_mode_r <= wdat_l[1];
        pack_mode_r <= wdat_l[2];
        in_page_r <= wdat_l[3];
        out_page_r <= wdat_l[4];
      end
    end
  end

  always @(posedge clk) begin
    if (wr_coeff) begin
      if (wstrb_l[0]) coeff_stage[wr_coeff_index][7:0] <= wdat_l[7:0];
      if (wstrb_l[1]) coeff_stage[wr_coeff_index][15:8] <= wdat_l[15:8];
    end
    if (wr_inbuf) begin
      //single write port; 64-bit port applies byte lanes in place, 32-bit port keeps half-select
      if (P_DW == 128) begin
        for (bp = 0; bp < 8; bp = bp + 1) begin
          if (s_wstrb[bp]) in_even[{wr_pg, sw_addr[9:4]}][8*bp +: 8] <= s_wdata[8*bp +: 8];
          if (s_wstrb[bp+8]) in_odd[{wr_pg, sw_addr[9:4]}][8*bp +: 8] <= s_wdata[64+8*bp +: 8];
        end
      end else if (P_DW == 64) begin
        for (bp = 0; bp < 8; bp = bp + 1)
          if (s_wstrb[bp]) in_buf[{wr_pg, wr_widx}][8*bp +: 8] <= s_wdata[8*bp +: 8];
      end else if (P_FIR_SPC == 4) begin
        //quad mode: two 32-bit writes fill one 64-bit entry (4 samples)
        if (sw_addr[2] == 1'b0)
          in_buf[{wr_pg, wr_widx}][31:0]  <= s_wdata;
        if (sw_addr[2] == 1'b1)
          in_buf[{wr_pg, wr_widx}][63:32] <= s_wdata;
      end else begin
        if (pack_mode_r || (sw_addr[2] == 1'b0))
          in_buf[{wr_pg, wr_widx}][15:0] <= s_wdata[15:0];
        if (pack_mode_r || (sw_addr[2] == 1'b1))
          in_buf[{wr_pg, wr_widx}][31:16] <= pack_mode_r ? s_wdata[31:16] : s_wdata[15:0];
      end
    end
  end

  //block B: engine
  always @(posedge clk) begin
    if (!reset_n) begin
      f_state <= F_IDLE;
      coeff_idx <= 7'd0;
      feed_idx <= 9'd0;
      out_idx <= 9'd0;
      core_rst_r <= 1'b0;
      rst_cnt <= 2'd0;
      busy_r <= 1'b0;
      done_r <= 1'b0;
      done_pulse <= 1'b0;
      init_done <= 1'b0;
      cur_in_page <= 1'b0;
      cur_out_page <= 1'b0;
      hist_clr_r <= 1'b0;
      coeff_dirty <= 1'b1;   //power-on: banks unknown, first block must load
      coeff_ver <= 32'd0;
    end else begin
      done_pulse <= 1'b0;
      hist_clr_r <= 1'b0;
      if (clr_done_evt) done_r <= 1'b0;
      if (wr_coeff) coeff_dirty <= 1'b1;   //any coefficient write invalidates
      if (wr_ctrl && wmask_l[0] && !busy_r && P_FIR_SPC == 4 &&
          (wdat_l[5] != general_mode_r)) coeff_dirty <= 1'b1;

      if (f_state == F_IDLE) begin
        if ((start_d || sch_start_d) && !busy_r) begin
          cur_in_page <= sch_start_d ? sch_in_page : in_page_r;
          cur_out_page <= sch_start_d ? sch_out_page : out_page_r;
          if (block_len == 9'd0) begin
            done_r <= 1'b1;
            done_pulse <= 1'b1;
          end else begin
            busy_r <= 1'b1;
            done_r <= 1'b0;
            feed_idx <= 9'd0;
            out_idx <= 9'd0;
            if ((sch_start_d ? sch_cont : cont_mode_r) && init_done && !coeff_dirty) begin
              f_state <= F_RUN; //fast path: keep core coefficients and history
            end else if (init_done && !coeff_dirty) begin
              //P04: independent block, coefficients already committed ->
              //clear history/pipeline only (saves the 41+1 reload/commit cycles)
              hist_clr_r <= 1'b1;
              f_state <= F_HCLR;
            end else begin
              coeff_idx <= 7'd0;
              core_rst_r <= 1'b1;
              rst_cnt <= 2'd0;
              f_state <= F_RESET;
            end
          end
        end
      end else if (f_state == F_RESET) begin
        //clear core history
        if (rst_cnt == 2'd2) begin
          core_rst_r <= 1'b0;
          f_state <= F_LOAD;
        end else begin
          rst_cnt <= rst_cnt + 2'd1;
        end
      end else if (f_state == F_HCLR) begin
        f_state <= F_RUN; //history already cleared by the one-cycle pulse
      end else if (f_state == F_LOAD) begin
        if (s_axis_reload_tready) begin
          if (coeff_idx == load_count - 1) f_state <= F_COMMIT;
          else coeff_idx <= coeff_idx + 7'd1;
        end
      end else if (f_state == F_COMMIT) begin
        if (s_axis_config_tready) begin
          f_state <= F_RUN;
          init_done <= 1'b1;
          coeff_dirty <= 1'b0;
          coeff_ver <= coeff_ver + 32'd1;
        end
      end else if (f_state == F_RUN) begin
        if (feed_fire) feed_idx <= feed_idx + 9'd1;
        if (out_fire) begin
          if (out_idx == out_words - 9'd1) begin
            if (P_DW == 128) f_state <= F_DRAIN;
            else begin
              f_state <= F_IDLE;
              busy_r <= 1'b0;
              done_r <= 1'b1;
              done_pulse <= 1'b1;
            end
          end else begin
            out_idx <= out_idx + 9'd1;
          end
        end
      end else if (f_state == F_DRAIN) begin
        // Last buffered write commits on this edge, before DONE is published.
        f_state <= F_IDLE;
        busy_r <= 1'b0;
        done_r <= 1'b1;
        done_pulse <= 1'b1;
      end
    end
  end

  //P01 counter body (see declarations above)
  always @(posedge clk) begin
    if (!reset_n) begin
      fc_cyc <= 32'd0; fc_run <= 32'd0; fc_inw <= 32'd0;
      fc_outw <= 32'd0; fc_iw <= 32'd0; fc_ob <= 32'd0;
      fc_cyc_s <= 32'd0; fc_run_s <= 32'd0; fc_inw_s <= 32'd0;
      fc_outw_s <= 32'd0; fc_iw_s <= 32'd0; fc_ob_s <= 32'd0; fc_blen_s <= 32'd0;
      steady_seen <= 1'b0;
      steady_cycles <= 0; steady_samples <= 0;
      steady_cycles_s <= 0; steady_samples_s <= 0;
    end else begin
      if ((start_d || sch_start_d) && !busy_r) begin
        fc_cyc <= 32'd0; fc_run <= 32'd0; fc_inw <= 32'd0;
        fc_outw <= 32'd0; fc_iw <= 32'd0; fc_ob <= 32'd0;
        steady_seen <= 1'b0;
        steady_cycles <= 0; steady_samples <= 0;
      end else if (busy_r) begin
        // P01 remains START -> final out_fire, excluding RAM commit drain.
        if (f_state != F_DRAIN) fc_cyc <= fc_cyc + 32'd1;
        if (f_state == F_RUN) fc_run <= fc_run + 32'd1;
        if (feed_fire) fc_inw <= fc_inw + 32'd1;
        if (out_fire) fc_outw <= fc_outw + 32'd1;
        if (s_axis_data_tvalid && !s_axis_data_tready) fc_iw <= fc_iw + 32'd1;
        if (m_axis_data_tvalid && !m_axis_data_tready) fc_ob <= fc_ob + 32'd1;
        if (s_axis_data_tvalid) begin
          if (steady_seen) steady_cycles <= steady_cycles + 1;
          if (out_fire) begin
            steady_seen <= 1'b1;
            if (steady_seen) steady_samples <= steady_samples + P_FIR_SPC;
          end
        end
      end
      if (done_pulse || fc_snap_wr) begin
        fc_cyc_s <= fc_cyc; fc_run_s <= fc_run;
        fc_inw_s <= fc_inw; fc_outw_s <= fc_outw;
        fc_iw_s <= fc_iw; fc_ob_s <= fc_ob;
        fc_blen_s <= {23'b0, block_len};
        steady_cycles_s <= steady_cycles;
        steady_samples_s <= steady_samples;
      end
    end
  end

  // RAM write enables come only from clocked state, never asynchronous reset.
  generate
    if (P_DW == 128) begin : g_output_commit
      reg valid_r;
      reg [7:0] addr_r;
      reg [16*P_FIR_SPC-1:0] data_r;
      always @(posedge clk) begin
        if (!reset_n) valid_r <= 1'b0;
        else valid_r <= out_fire;
        if (out_fire) begin
          addr_r <= {cur_out_page, out_idx[6:0]};
          data_r <= m_axis_data_tdata;
        end
      end
      always @(posedge clk) begin
        if (valid_r) begin
          if (addr_r[0]) out_odd[addr_r[7:1]] <= data_r;
          else out_even[addr_r[7:1]] <= data_r;
        end
      end
    end else begin : g_output_direct
      always @(posedge clk)
        if (out_fire) out_buf[{cur_out_page, out_idx[7:0]}] <= m_axis_data_tdata;
    end
  endgenerate

  //block C: slave write
  assign s_awready = !sw_active;
  assign s_wready = sw_active;
  assign s_bid = b_id_r;
  assign s_bresp = b_resp_r;
  assign s_bvalid = b_valid;

  always @(posedge clk) begin
    if (!reset_n) begin
      sw_active <= 1'b0;
      sw_addr <= 32'h0;
      sw_size <= LP_OFF;
      sw_bad <= 1'b0;
      b_valid <= 1'b0;
      b_resp_r <= 2'b00;
      b_id_r <= {P_IDW{1'b0}};
    end else begin
      if (b_valid && s_bready) b_valid <= 1'b0;
      if (!sw_active) begin
        if (s_awvalid) begin
          sw_active <= 1'b1;
          sw_addr <= s_awaddr;
          sw_size <= s_awsize;
          //P04: coefficient writes while the engine owns the banks are rejected
          //with SLVERR instead of silently landing in a half-written shadow.
          sw_bad <= !(((s_awaddr[31:12] == 20'h40000) &&
                       ((s_awaddr[11:0] <= 12'hBFF) ||
                        ((s_awaddr[11:9] == 3'b110) && (s_awaddr[8:2] < P_TAPS)))) ||
                      ((s_awaddr[31:12] == 20'h40002) && (s_awaddr[11:10] == 2'b01 || s_awaddr[11:10] == 2'b10))) ||
                    (busy_r && (s_awaddr[31:12] == 20'h40000) &&
                     (((s_awaddr[11:8] == 4'h1) && (s_awaddr[7:2] < NCOEF)) ||
                      ((s_awaddr[11:9] == 3'b110) && (s_awaddr[8:2] < P_TAPS))));
          b_id_r <= s_awid;
        end
      end else if (s_wvalid) begin
        //writes applied in block A
        sw_addr <= sw_addr + sw_step;
        if (s_wlast) begin
          sw_active <= 1'b0;
          b_valid <= 1'b1;
          b_resp_r <= sw_bad ? 2'b10 : 2'b00;
        end
      end
    end
  end

  //block D: slave read
  assign s_arready = !sr_active;
  assign s_rid = r_id_r;
  assign s_rvalid = sr_active;
  assign s_rdata = (P_DW == 128 && read_output_r) ?
                   {read_out_odd_r, read_out_even_r} : read_data_r;
  assign s_rresp = sr_bad ? 2'b10 : 2'b00;
  assign s_rlast = (sr_left == 8'd0);

  always @(posedge clk) begin
    if (!reset_n) begin
      sr_active <= 1'b0;
      sr_addr <= 32'h0;
      sr_size <= LP_OFF;
      sr_left <= 8'h0;
      sr_bad <= 1'b0;
      r_id_r <= {P_IDW{1'b0}};
    end else begin
      if (!sr_active) begin
        if (s_arvalid) begin
          sr_active <= 1'b1;
          sr_addr <= s_araddr;
          sr_size <= s_arsize;
          sr_left <= s_arlen;
          sr_bad <= !(((s_araddr[31:12] == 20'h40000) &&
                       ((s_araddr[11:0] <= 12'hBFF) ||
                        ((s_araddr[11:9] == 3'b110) && (s_araddr[8:2] < P_TAPS)))) ||
                      ((s_araddr[31:12] == 20'h40002) && (s_araddr[11:10] == 2'b01 || s_araddr[11:10] == 2'b10)));
          r_id_r <= s_arid;
        end
      end else begin
        if (s_rvalid && s_rready) begin
          if (sr_left == 8'd0) begin
            sr_active <= 1'b0;
          end else begin
            sr_left <= sr_left - 8'd1;
            sr_addr <= sr_addr + sr_step;
          end
        end
      end
    end
  end

  //read mux (one port per array)
  //Prefetch the first word at AR, then each following word only when the
  //previous R beat is accepted. Response data (including status) holds on stalls.
  wire [31:0] read_addr = sr_active ? sr_addr + sr_step : s_araddr;
  wire read_load = sr_active ? (s_rready && sr_left != 0) : s_arvalid;
  wire rd_pg = (read_addr[31:12] == 20'h40002);
  wire [7:0]rd_widx = (P_FIR_SPC == 4) ? read_addr[9:3] : (pack_mode_r ? read_addr[9:2] : read_addr[9:3]);
  wire [16*P_FIR_SPC-1:0]rd_in_wrd = in_buf [{rd_pg, rd_widx}];
  wire [16*P_FIR_SPC-1:0]rd_out_wrd = out_buf[{rd_pg, rd_widx}];

  always @(*) begin
    rd_mux32 = 32'h0;
    if (read_addr[11:8] == 4'h0) begin
      case (read_addr[7:2])
        4'd0: rd_mux32 = {26'b0, general_mode_r, out_page_r, in_page_r, pack_mode_r, cont_mode_r, 1'b0};
        4'd1: rd_mux32 = {30'b0, done_r, busy_r};
        4'd2: rd_mux32 = P_TAPS;
        4'd3: rd_mux32 = {23'b0, block_len};
        4'd4: rd_mux32 = coeff_ver;       //0x10 committed coefficient version
        4'd5: rd_mux32 = {31'b0, coeff_dirty}; //0x14 1 = banks need reload
        4'd6: rd_mux32 = 32'h0; //0x18 is write-only SNAP
        4'd7: rd_mux32 = 32'h0000_0201; //0x1C perf window version
        4'd8: rd_mux32 = fc_cyc_s;      //0x20 full block cycles
        4'd9: rd_mux32 = fc_run_s;      //0x24 cycles in F_RUN
        4'd10: rd_mux32 = fc_inw_s;     //0x28 consumed input samples
        4'd11: rd_mux32 = fc_outw_s;    //0x2C produced output samples
        4'd12: rd_mux32 = fc_iw_s;      //0x30 input wait cycles
        4'd13: rd_mux32 = fc_ob_s;      //0x34 output backpressure cycles
        4'd14: rd_mux32 = fc_blen_s;    //0x38 BLEN captured at start
        6'd16: rd_mux32 = steady_cycles_s; //0x40 MAC clocks in input/output overlap
        6'd17: rd_mux32 = steady_samples_s; //0x44 valid samples in the same window
        default: rd_mux32 = 32'h0;
      endcase
    end else if (read_addr[11:8] == 4'h1 && read_addr[7:2] <= 6'd40) begin
      rd_mux32 = {16'b0, coeff_stage[read_addr[7:2]]};
    end else if (read_addr[11:8] == 4'h3) begin
      rd_mux32 = sc_rdata;   //P05 block scheduler registers (0x300..0x31C)
    end else if (read_addr[11:9] == 3'b110 && read_addr[8:2] < P_TAPS) begin
      rd_mux32 = {16'b0, coeff_stage[read_addr[8:2]]};
    end
  end

  always @(*) begin
    if (read_addr[11:10] == 2'b01) begin
      //IN buffer: 64-bit port returns the full entry (byte lanes absolute); legacy port keeps half-select
      if (P_DW == 128) rd_mux = {in_odd[{rd_pg, read_addr[9:4]}], in_even[{rd_pg, read_addr[9:4]}]};
      else if (P_DW == 64) rd_mux = rd_in_wrd;
      else if (P_FIR_SPC == 4) rd_mux = read_addr[2] ? rd_in_wrd[63:32] : rd_in_wrd[31:0];
      else if (pack_mode_r) rd_mux = rd_in_wrd;
      else rd_mux = {16'b0, read_addr[2] ? rd_in_wrd[31:16] : rd_in_wrd[15:0]};
    end else if (read_addr[11:10] == 2'b10) begin
      if (P_DW == 128) rd_mux = 0; //wide output is read directly into the two BRAM output registers
      else if (P_DW == 64) rd_mux = rd_out_wrd;
      else if (P_FIR_SPC == 4) rd_mux = read_addr[2] ? rd_out_wrd[63:32] : rd_out_wrd[31:0];
      else if (pack_mode_r) rd_mux = rd_out_wrd;
      else rd_mux = {16'b0, read_addr[2] ? rd_out_wrd[31:16] : rd_out_wrd[15:0]};
    end else begin
      //register/coeff space on a 64-bit port: 32-bit value sits in the half selected by the byte address
      rd_mux = {{(P_DW-32){1'b0}}, rd_mux32} <<
               ((P_DW > 32) ? 32*(read_addr[LP_OFF-1:0] >> 2) : 0);
    end
  end

  always @(posedge clk) begin
    if (read_load) begin
      read_data_r <= rd_mux;
      read_output_r <= (read_addr[11:10] == 2'b10);
      if (P_DW == 128) begin
        read_out_even_r <= out_even[{rd_pg, read_addr[9:4]}];
        read_out_odd_r <= out_odd[{rd_pg, read_addr[9:4]}];
      end
    end
  end

  assign o_done = done_pulse;

  //P05 block scheduler: registers at 0x300..0x31C, drives DMA virtual channel 6
  //Configuration writes are pipelined locally to cut the DMA-prefill -> AXI
  //arbitration -> scheduler register path. Each accepted beat is applied once.
  generate
    if (P_SCHED_EN != 0) begin : g_sched
      reg config_write;
      reg [31:0] config_addr, config_data;
      reg [3:0] config_strobes;
      always @(posedge clk) begin
        if (!reset_n) begin
          config_write <= 1'b0;
          config_addr <= 32'd0;
          config_data <= 32'd0;
          config_strobes <= 4'd0;
        end else begin
          config_write <= bus_wr && (sw_addr[11:8] == 4'h3);
          config_addr <= sw_addr;
          config_data <= wdat_l;
          config_strobes <= wstrb_l;
        end
      end
      fir_sched #(.P_SPC(P_FIR_SPC)) u_sched (
        .clk(clk),
        .reset_n(reset_n),
        .bus_wr(config_write),
        .bus_addr(config_addr),
        .bus_raddr(read_addr),
        .bus_wdata(config_data),
        .bus_wstrb(config_strobes),
        .bus_rdata(sc_rdata),
        .fir_start(sch_start),
        .fir_blen(sch_blen),
        .fir_blen_wr(sch_blen_wr),
        .fir_cont(sch_cont),
        .fir_in_page(sch_in_page),
        .fir_out_page(sch_out_page),
        .fir_busy(busy_r),
        .fir_done(done_pulse),
        .dma_req(sc_req),
        .dma_src(sc_src),
        .dma_dst(sc_dst),
        .dma_len(sc_len),
        .dma_ctrl(sc_ctrl),
        .dma_ready(sc_ready),
        .dma_done(sc_done),
        .dma_err(sc_err)
      );
    end else begin : g_no_sched
      assign sc_rdata    = 32'h0;
      assign sch_start   = 1'b0;
      assign sch_blen    = 9'd0;
      assign sch_blen_wr = 1'b0;
      assign sch_cont    = 1'b0;
      assign sch_in_page = 1'b0;
      assign sch_out_page= 1'b0;
      assign sc_req      = 1'b0;
      assign sc_src      = 32'h0;
      assign sc_dst      = 32'h0;
      assign sc_len      = 32'h0;
      assign sc_ctrl     = 32'h0;
    end
  endgenerate

  //fir core
  filt_fir #(
    .P_NUMERIC_MODE(0),
    .P_SAMPLES_PER_CLK(P_FIR_SPC),
    .P_TAPS(P_TAPS),
    .P_DATA_WIDTH(16),
    .P_COEFF_WIDTH(16),
    .P_OUTPUT_WIDTH(16),
    .P_DATA_FRAC_BITS(P_DATA_FRAC_BITS),
    .P_COEFF_FRAC_BITS(P_COEFF_FRAC_BITS),
    .P_OUTPUT_FRAC_BITS(P_OUTPUT_FRAC_BITS),
    .P_CLOCK_FREQUENCY_HZ(50_000_000),
    .P_INPUT_SAMPLE_RATE_HZ(P_INPUT_SAMPLE_RATE_HZ)
  ) u_fir (
    .iw_clk(clk),
    .iw_rst(~reset_n | core_rst_r),
    .iw_hist_clr(hist_clr_r),
    .s_axis_data_tvalid(s_axis_data_tvalid),
    .s_axis_data_tready(s_axis_data_tready),
    .s_axis_data_tdata(s_axis_data_tdata),
    .m_axis_data_tvalid(m_axis_data_tvalid),
    .m_axis_data_tready(m_axis_data_tready),
    .m_axis_data_tdata(m_axis_data_tdata),
    .s_axis_reload_tvalid(s_axis_reload_tvalid),
    .s_axis_reload_tready(s_axis_reload_tready),
    .s_axis_reload_tdata(s_axis_reload_tdata),
    .s_axis_reload_tlast(s_axis_reload_tlast),
    .s_axis_config_tvalid(s_axis_config_tvalid),
    .s_axis_config_tready(s_axis_config_tready),
    .s_axis_config_tdata(s_axis_config_tdata),
    .s_axis_config_tlast(s_axis_config_tlast),
    .event_s_reload_tlast_missing(),
    .event_s_reload_tlast_unexpected(),
    .event_s_config_tlast_missing(),
    .event_config_invalid(),
    .data_convert_overflow(),
    .coeff_convert_overflow(),
    .data_convert_invalid(),
    .coeff_convert_invalid()
  );

endmodule
