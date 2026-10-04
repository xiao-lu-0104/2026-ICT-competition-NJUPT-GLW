`timescale 1ns/1ps
module fir_wrap #(
  parameter   integer P_IDW                  = 1,
  parameter   integer P_TAPS                 = 82,
  parameter   integer P_FIR_SPC              = 2,   //2 = dual core (32-bit stream words), 4 = quad core (64-bit stream words)
  parameter   integer P_DW                   = 32,  //AXI slave data width: 32 (legacy) or 64 (64-bit data plane); 64 requires P_FIR_SPC=4
  parameter   integer P_INPUT_SAMPLE_RATE_HZ = 1_000_000,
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
  input   wire             s_rready
);

  localparam integer NCOEF = (P_TAPS + 1) / 2;
  localparam integer LP_BYTES = P_DW / 8;   //bytes per AXI beat (4 or 8)

  localparam [2:0] F_IDLE=3'd0, F_LOAD=3'd1, F_COMMIT=3'd2, F_RUN=3'd3, F_RESET=3'd4;

  //2-page buffers; word = {sample 2j+1, sample 2j}
  reg [15:0]coeff_stage [0:40];
  (* ram_style = "distributed" *) reg [16*P_FIR_SPC-1:0]in_buf [0:511];
  (* ram_style = "distributed" *) reg [16*P_FIR_SPC-1:0]out_buf [0:511];
  reg [8:0]block_len;
  reg busy_r;
  reg done_r;
  reg done_pulse;

  //engine
  reg [2:0]f_state;
  reg [5:0]coeff_idx;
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

  //slave write
  reg sw_active, sw_bad;
  reg [31:0]sw_addr;
  reg b_valid;
  reg [1:0]b_resp_r;
  reg [P_IDW-1:0]b_id_r;

  //slave read
  reg sr_active, sr_bad;
  reg [31:0]sr_addr;
  reg [7:0]sr_left;
  reg [P_IDW-1:0]r_id_r;

  reg [31:0]rd_mux32;
  reg [P_DW-1:0]rd_mux;

  //lane-aware register interface: on a 64-bit port a 32-bit access sits in the half selected by addr[2];
  //on the legacy 32-bit port everything is lane 0
  wire [3:0]  wstrb_l = (P_DW == 64) ? (sw_addr[2] ? s_wstrb[7:4] : s_wstrb[3:0]) : s_wstrb;
  wire [31:0] wdat_l  = (P_DW == 64) ? (sw_addr[2] ? s_wdata[63:32] : s_wdata[31:0]) : s_wdata;
  wire [31:0] wmask_l = {{8{wstrb_l[3]}}, {8{wstrb_l[2]}}, {8{wstrb_l[1]}}, {8{wstrb_l[0]}}};
  integer bp;

  wire bus_wr = sw_active && s_wvalid;
  wire wr_regs = bus_wr && (sw_addr[11:8] == 4'h0);
  wire wr_ctrl = wr_regs && (sw_addr[5:2] == 4'd0);
  wire wr_stat = wr_regs && (sw_addr[5:2] == 4'd1);
  wire wr_blen = wr_regs && (sw_addr[5:2] == 4'd3);
  wire wr_coeff = bus_wr && (sw_addr[11:8] == 4'h1) && (sw_addr[7:2] <= 6'd40);
  wire wr_inbuf = bus_wr && (sw_addr[11:10] == 2'b01);
  wire wr_pg = (sw_addr[31:12] == 20'h40002);
  wire [7:0]wr_widx = (P_FIR_SPC == 4) ? sw_addr[9:3] : (pack_mode_r ? sw_addr[9:2] : sw_addr[9:3]);
  wire start_evt = wr_ctrl && wmask_l[0] && wdat_l[0];
  wire clr_done_evt = wr_stat && wmask_l[1] && wdat_l[1];

  //fir core stream ports
  wire s_axis_data_tready;
  wire [16*P_FIR_SPC-1:0]s_axis_data_tdata;
  wire m_axis_data_tvalid;
  wire [16*P_FIR_SPC-1:0]m_axis_data_tdata;
  wire s_axis_reload_tready;
  wire [15:0]s_axis_reload_tdata;
  wire s_axis_config_tready;
  wire s_axis_reload_tvalid = (f_state == F_LOAD);
  wire s_axis_reload_tlast = (coeff_idx == NCOEF - 1);
  wire s_axis_config_tvalid = (f_state == F_COMMIT);
  wire [31:0]s_axis_config_tdata = 32'h0;
  wire s_axis_config_tlast = 1'b1;
  wire [8:0]feed_words = (block_len + P_FIR_SPC - 1) >> ((P_FIR_SPC == 2) ? 1 : 2);
  wire [8:0]out_words = (block_len + P_FIR_SPC - 1) >> ((P_FIR_SPC == 2) ? 1 : 2);

  wire s_axis_data_tvalid = (f_state == F_RUN) && (feed_idx < feed_words);
  wire m_axis_data_tready = (f_state == F_RUN);

  assign s_axis_reload_tdata = coeff_stage[coeff_idx[5:0]];
  assign s_axis_data_tdata = in_buf[{cur_in_page, feed_idx[7:0]}];

  wire feed_fire = s_axis_data_tvalid && s_axis_data_tready;
  wire out_fire = m_axis_data_tvalid && m_axis_data_tready;

  //block A: bus writes
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      block_len <= 9'd0;
      cont_mode_r <= 1'b0;
      pack_mode_r <= 1'b0;
      in_page_r <= 1'b0;
      out_page_r <= 1'b0;
      start_d <= 1'b0;
    end else begin
      start_d <= start_evt;
      if (wr_blen && !busy_r) block_len <= wdat_l[8:0];
      if (wr_ctrl && wmask_l[0]) begin
        cont_mode_r <= wdat_l[1];
        pack_mode_r <= wdat_l[2];
        in_page_r <= wdat_l[3];
        out_page_r <= wdat_l[4];
      end
    end
  end

  always @(posedge clk) begin
    if (wr_coeff) coeff_stage[sw_addr[7:2]] <= wdat_l[15:0];
    if (wr_inbuf) begin
      //single write port; 64-bit port applies byte lanes in place, 32-bit port keeps half-select
      if (P_DW == 64) begin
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
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      f_state <= F_IDLE;
      coeff_idx <= 6'd0;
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
    end else begin
      done_pulse <= 1'b0;
      if (clr_done_evt) done_r <= 1'b0;

      if (f_state == F_IDLE) begin
        if (start_d && !busy_r) begin
          cur_in_page <= in_page_r;
          cur_out_page <= out_page_r;
          if (block_len == 9'd0) begin
            done_r <= 1'b1;
            done_pulse <= 1'b1;
          end else begin
            busy_r <= 1'b1;
            done_r <= 1'b0;
            feed_idx <= 9'd0;
            out_idx <= 9'd0;
            if (cont_mode_r && init_done) begin
              f_state <= F_RUN; //fast path: keep core coefficients and history
            end else begin
              coeff_idx <= 6'd0;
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
      end else if (f_state == F_LOAD) begin
        if (s_axis_reload_tready) begin
          if (coeff_idx == NCOEF - 1) f_state <= F_COMMIT;
          else coeff_idx <= coeff_idx + 6'd1;
        end
      end else if (f_state == F_COMMIT) begin
        if (s_axis_config_tready) begin
          f_state <= F_RUN;
          init_done <= 1'b1;
        end
      end else if (f_state == F_RUN) begin
        if (feed_fire) feed_idx <= feed_idx + 9'd1;
        if (out_fire) begin
          if (out_idx == out_words - 9'd1) begin
            f_state <= F_IDLE;
            busy_r <= 1'b0;
            done_r <= 1'b1;
            done_pulse <= 1'b1;
          end else begin
            out_idx <= out_idx + 9'd1;
          end
        end
      end
    end
  end

  //out buf write (no reset, ram friendly)
  always @(posedge clk) begin
    if (out_fire) out_buf[{cur_out_page, out_idx[7:0]}] <= m_axis_data_tdata;
  end

  //block C: slave write
  assign s_awready = !sw_active;
  assign s_wready = sw_active;
  assign s_bid = b_id_r;
  assign s_bresp = b_resp_r;
  assign s_bvalid = b_valid;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      sw_active <= 1'b0;
      sw_addr <= 32'h0;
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
          sw_bad <= !(((s_awaddr[31:12] == 20'h40000) && (s_awaddr[11:0] <= 12'hBFF)) ||
                      ((s_awaddr[31:12] == 20'h40002) && (s_awaddr[11:10] == 2'b01 || s_awaddr[11:10] == 2'b10)));
          b_id_r <= s_awid;
        end
      end else if (s_wvalid) begin
        //writes applied in block A
        sw_addr <= sw_addr + LP_BYTES;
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
  assign s_rdata = rd_mux;
  assign s_rresp = sr_bad ? 2'b10 : 2'b00;
  assign s_rlast = (sr_left == 8'd0);

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      sr_active <= 1'b0;
      sr_addr <= 32'h0;
      sr_left <= 8'h0;
      sr_bad <= 1'b0;
      r_id_r <= {P_IDW{1'b0}};
    end else begin
      if (!sr_active) begin
        if (s_arvalid) begin
          sr_active <= 1'b1;
          sr_addr <= s_araddr;
          sr_left <= s_arlen;
          sr_bad <= !(((s_araddr[31:12] == 20'h40000) && (s_araddr[11:0] <= 12'hBFF)) ||
                      ((s_araddr[31:12] == 20'h40002) && (s_araddr[11:10] == 2'b01 || s_araddr[11:10] == 2'b10)));
          r_id_r <= s_arid;
        end
      end else begin
        if (s_rvalid && s_rready) begin
          if (sr_left == 8'd0) begin
            sr_active <= 1'b0;
          end else begin
            sr_left <= sr_left - 8'd1;
            sr_addr <= sr_addr + LP_BYTES;
          end
        end
      end
    end
  end

  //read mux (one port per array)
  wire rd_pg = (sr_addr[31:12] == 20'h40002);
  wire [7:0]rd_widx = (P_FIR_SPC == 4) ? sr_addr[9:3] : (pack_mode_r ? sr_addr[9:2] : sr_addr[9:3]);
  wire [16*P_FIR_SPC-1:0]rd_in_wrd = in_buf [{rd_pg, rd_widx}];
  wire [16*P_FIR_SPC-1:0]rd_out_wrd = out_buf[{rd_pg, rd_widx}];

  always @(*) begin
    rd_mux32 = 32'h0;
    if (sr_addr[11:8] == 4'h0) begin
      case (sr_addr[5:2])
        4'd0: rd_mux32 = {27'b0, out_page_r, in_page_r, pack_mode_r, cont_mode_r, 1'b0};
        4'd1: rd_mux32 = {30'b0, done_r, busy_r};
        4'd2: rd_mux32 = P_TAPS;
        4'd3: rd_mux32 = {23'b0, block_len};
        default: rd_mux32 = 32'h0;
      endcase
    end else if (sr_addr[11:8] == 4'h1 && sr_addr[7:2] <= 6'd40) begin
      rd_mux32 = {16'b0, coeff_stage[sr_addr[7:2]]};
    end
  end

  always @(*) begin
    if (sr_addr[11:10] == 2'b01) begin
      //IN buffer: 64-bit port returns the full entry (byte lanes absolute); legacy port keeps half-select
      if (P_DW == 64) rd_mux = rd_in_wrd;
      else if (P_FIR_SPC == 4) rd_mux = sr_addr[2] ? rd_in_wrd[63:32] : rd_in_wrd[31:0];
      else if (pack_mode_r) rd_mux = rd_in_wrd;
      else rd_mux = {16'b0, sr_addr[2] ? rd_in_wrd[31:16] : rd_in_wrd[15:0]};
    end else if (sr_addr[11:10] == 2'b10) begin
      if (P_DW == 64) rd_mux = rd_out_wrd;
      else if (P_FIR_SPC == 4) rd_mux = sr_addr[2] ? rd_out_wrd[63:32] : rd_out_wrd[31:0];
      else if (pack_mode_r) rd_mux = rd_out_wrd;
      else rd_mux = {16'b0, sr_addr[2] ? rd_out_wrd[31:16] : rd_out_wrd[15:0]};
    end else begin
      //register/coeff space on a 64-bit port: 32-bit value sits in the half selected by the byte address
      rd_mux = (P_DW == 64) ? (sr_addr[2] ? {rd_mux32, 32'h0} : {32'h0, rd_mux32}) : rd_mux32;
    end
  end

  assign o_done = done_pulse;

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
