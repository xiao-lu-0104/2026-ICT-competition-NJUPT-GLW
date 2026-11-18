`timescale 1ns/1ps
//P05 scheduler unit test: fir_wrap(P_SCHED_EN=1) + behavioural DMA on the B port.
//The responder emulates dma6's native 16B bursts (the path already proven by
//tb_fir128_dma), so a 2-block CONT run finishes in microseconds.
//Coefficients: tap0 = 1, rest 0 -> expected y[0]=1 and y[81]=1 (fold symmetry).
module tb_sched_unit;

  localparam [31:0] FB  = 32'h4000_0000;
  localparam integer BLEN  = 504;
  localparam integer BEATS = BLEN / 8;   //63 native 16B beats per block
  localparam integer NB    = 4;

  reg clk, reset_n;
  integer errs, i, b, n, k;
  reg [15:0] mem_dst [0:NB*BLEN-1];

  initial clk = 0;
  always #10 clk = ~clk;
  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  //---------- CPU-side 32-bit BFM (A port) ----------
  reg  [0:0]  a_awid;  reg [31:0] a_awaddr; reg [7:0] a_awlen; reg [2:0] a_awsize; reg [1:0] a_awburst;
  reg  a_awvalid; wire a_awready;
  reg  [31:0] a_wdata; reg [3:0] a_wstrb; reg a_wlast, a_wvalid; wire a_wready;
  wire [0:0] a_bid; wire [1:0] a_bresp; wire a_bvalid; reg a_bready;
  reg  [0:0]  a_arid;  reg [31:0] a_araddr; reg [7:0] a_arlen; reg [2:0] a_arsize; reg [1:0] a_arburst;
  reg  a_arvalid; wire a_arready;
  wire [0:0] a_rid; wire [31:0] a_rdata; wire [1:0] a_rresp; wire a_rlast, a_rvalid; reg a_rready;

  //---------- DMA-style 128-bit BFM (B port) ----------
  reg  [0:0]  b_awid;  reg [31:0] b_awaddr; reg [7:0] b_awlen; reg [2:0] b_awsize; reg [1:0] b_awburst;
  reg  b_awvalid; wire b_awready;
  reg  [127:0] b_wdata; reg [15:0] b_wstrb; reg b_wlast, b_wvalid; wire b_wready;
  wire [0:0] b_bid; wire [1:0] b_bresp; wire b_bvalid; reg b_bready;
  reg  [0:0]  b_arid;  reg [31:0] b_araddr; reg [7:0] b_arlen; reg [2:0] b_arsize; reg [1:0] b_arburst;
  reg  b_arvalid; wire b_arready;
  wire [0:0] b_rid; wire [127:0] b_rdata; wire [1:0] b_rresp; wire b_rlast, b_rvalid; reg b_rready;

  wire fm_awvalid, fm_awready, fm_wvalid, fm_wready, fm_wlast, fm_bvalid, fm_bready;
  wire fm_arvalid, fm_arready, fm_rvalid, fm_rready, fm_rlast;
  wire [31:0] fm_awaddr, fm_araddr;
  wire [127:0] fm_wdata, fm_rdata;
  wire [15:0] fm_wstrb;
  wire [7:0] fm_awlen, fm_arlen;
  wire [2:0] fm_awsize, fm_arsize;
  wire [1:0] fm_awburst, fm_arburst, fm_bresp, fm_rresp;
  wire fm_awid, fm_bid, fm_arid, fm_rid;

  axi_merge64 #(.P_IDW(1), .P_DW(128)) merge (
    .clk(clk), .reset_n(reset_n),
    .a_awid(a_awid), .a_awaddr(a_awaddr), .a_awlen(a_awlen), .a_awsize(a_awsize), .a_awburst(a_awburst),
    .a_awvalid(a_awvalid), .a_awready(a_awready),
    .a_wdata(a_wdata), .a_wstrb(a_wstrb), .a_wlast(a_wlast), .a_wvalid(a_wvalid), .a_wready(a_wready),
    .a_bid(a_bid), .a_bresp(a_bresp), .a_bvalid(a_bvalid), .a_bready(a_bready),
    .a_arid(a_arid), .a_araddr(a_araddr), .a_arlen(a_arlen), .a_arsize(a_arsize), .a_arburst(a_arburst),
    .a_arvalid(a_arvalid), .a_arready(a_arready),
    .a_rid(a_rid), .a_rdata(a_rdata), .a_rresp(a_rresp), .a_rlast(a_rlast), .a_rvalid(a_rvalid), .a_rready(a_rready),
    .b_awid(b_awid), .b_awaddr(b_awaddr), .b_awlen(b_awlen), .b_awsize(b_awsize), .b_awburst(b_awburst),
    .b_awvalid(b_awvalid), .b_awready(b_awready),
    .b_wdata(b_wdata), .b_wstrb(b_wstrb), .b_wlast(b_wlast), .b_wvalid(b_wvalid), .b_wready(b_wready),
    .b_bid(b_bid), .b_bresp(b_bresp), .b_bvalid(b_bvalid), .b_bready(b_bready),
    .b_arid(b_arid), .b_araddr(b_araddr), .b_arlen(b_arlen), .b_arsize(b_arsize), .b_arburst(b_arburst),
    .b_arvalid(b_arvalid), .b_arready(b_arready),
    .b_rid(b_rid), .b_rdata(b_rdata), .b_rresp(b_rresp), .b_rlast(b_rlast), .b_rvalid(b_rvalid), .b_rready(b_rready),
    .s_awid(fm_awid), .s_awaddr(fm_awaddr), .s_awlen(fm_awlen), .s_awsize(fm_awsize), .s_awburst(fm_awburst),
    .s_awvalid(fm_awvalid), .s_awready(fm_awready),
    .s_wdata(fm_wdata), .s_wstrb(fm_wstrb), .s_wlast(fm_wlast), .s_wvalid(fm_wvalid), .s_wready(fm_wready),
    .s_bid(fm_bid), .s_bresp(fm_bresp), .s_bvalid(fm_bvalid), .s_bready(fm_bready),
    .s_arid(fm_arid), .s_araddr(fm_araddr), .s_arlen(fm_arlen), .s_arsize(fm_arsize), .s_arburst(fm_arburst),
    .s_arvalid(fm_arvalid), .s_arready(fm_arready),
    .s_rid(fm_rid), .s_rdata(fm_rdata), .s_rresp(fm_rresp), .s_rlast(fm_rlast), .s_rvalid(fm_rvalid), .s_rready(fm_rready)
  );

  wire sc_req, sc_ready, sc_done, sc_err;
  wire [31:0] sc_src, sc_dst, sc_len, sc_ctrl;
  wire w_done;

  fir_wrap #(
    .P_IDW(1), .P_TAPS(82), .P_FIR_SPC(4), .P_DW(128),
    .P_SCHED_EN(1),
    .P_INPUT_SAMPLE_RATE_HZ(50_000_000),
    .P_DATA_FRAC_BITS(15), .P_COEFF_FRAC_BITS(15), .P_OUTPUT_FRAC_BITS(15)
  ) dut (
    .clk(clk), .reset_n(reset_n), .o_done(w_done),
    .s_awid(fm_awid), .s_awaddr(fm_awaddr), .s_awlen(fm_awlen), .s_awsize(fm_awsize), .s_awburst(fm_awburst),
    .s_awvalid(fm_awvalid), .s_awready(fm_awready),
    .s_wdata(fm_wdata), .s_wstrb(fm_wstrb), .s_wlast(fm_wlast), .s_wvalid(fm_wvalid), .s_wready(fm_wready),
    .s_bid(fm_bid), .s_bresp(fm_bresp), .s_bvalid(fm_bvalid), .s_bready(fm_bready),
    .s_arid(fm_arid), .s_araddr(fm_araddr), .s_arlen(fm_arlen), .s_arsize(fm_arsize), .s_arburst(fm_arburst),
    .s_arvalid(fm_arvalid), .s_arready(fm_arready),
    .s_rid(fm_rid), .s_rdata(fm_rdata), .s_rresp(fm_rresp), .s_rlast(fm_rlast), .s_rvalid(fm_rvalid), .s_rready(fm_rready),
    .sc_req(sc_req), .sc_src(sc_src), .sc_dst(sc_dst), .sc_len(sc_len), .sc_ctrl(sc_ctrl),
    .sc_ready(1'b1), .sc_done(sc_done), .sc_err(sc_err)
  );

  //---------- CPU BFM ----------
  task a_wr32;
    input [31:0] a;
    input [31:0] d;
    begin
      @(negedge clk);
      a_awvalid = 1; a_awaddr = a; a_awid = 0; a_awlen = 0; a_awsize = 3'b010; a_awburst = 2'b01;
      a_wvalid = 1; a_wdata = d; a_wstrb = 4'hF; a_wlast = 1;
      a_bready = 1;
      @(posedge clk);
      @(negedge clk);
      a_awvalid = 0;
      @(posedge clk);
      @(negedge clk);
      a_wvalid = 0;
      while (!a_bvalid) @(posedge clk);
      @(posedge clk);
      @(negedge clk);
      a_bready = 0;
    end
  endtask

  task a_rd32;
    input [31:0] a;
    output [31:0] d;
    begin
      @(negedge clk);
      a_arvalid = 1; a_araddr = a; a_arid = 0; a_arlen = 0; a_arsize = 3'b010; a_arburst = 2'b01;
      a_rready = 1;
      @(posedge clk);
      @(negedge clk);
      a_arvalid = 0;
      while (!a_rvalid) @(posedge clk);
      d = a_rdata;
      @(posedge clk);
      @(negedge clk);
      a_rready = 0;
    end
  endtask

  //---------- DMA-style burst tasks (B port) ----------
  task b_write_block;                    //write BLEN samples: impulse at 0, zeros elsewhere
    input [31:0] base;
    reg [15:0] first_sample;
    begin
      first_sample = 16'h1000 * ((sc_src - 32'h2000) / (BLEN*2) + 1);
      @(negedge clk);
      b_awvalid = 1; b_awaddr = base; b_awid = 0; b_awlen = BEATS - 1; b_awsize = 3'b100; b_awburst = 2'b01;
      b_wvalid = 0;
      while (!(b_awvalid && b_awready)) @(posedge clk);
      @(negedge clk); b_awvalid = 0;
      for (k = 0; k < BEATS; k = k + 1) begin
        if (k % 5 == 0) begin b_wvalid = 0; repeat (2) @(negedge clk); end
        b_wvalid = 1;
        b_wdata = 0;
        if (k == 0) b_wdata[15:0] = first_sample;
        //Put a second impulse at the end of block 0. Its symmetric tap81
        //must appear at sample80 of block 1 when CONT preserves history.
        if ((sc_src == 32'h0000_2000) && (k == BEATS - 1))
          b_wdata[127:112] = 16'h4000;
        b_wstrb = 16'hFFFF; b_wlast = (k == BEATS - 1);
        while (!(b_wvalid && b_wready)) @(posedge clk);
        @(negedge clk);
      end
      b_wvalid = 0;
      b_bready = 1;
      while (!b_bvalid) @(posedge clk);
      @(posedge clk); @(negedge clk); b_bready = 0;
    end
  endtask

  task b_read_block;                     //capture BLEN samples into mem_dst[blk]
    input [31:0] base;
    input integer blk;
    reg [15:0] s;
    begin
      @(negedge clk);
      b_arvalid = 1; b_araddr = base; b_arid = 0; b_arlen = BEATS - 1; b_arsize = 3'b100; b_arburst = 2'b01;
      b_rready = 0;
      while (!(b_arvalid && b_arready)) @(posedge clk);
      @(negedge clk); b_arvalid = 0;
      for (k = 0; k < BEATS; k = k + 1) begin
        @(negedge clk); b_rready = 0;
        if (k % 3 == 0) repeat (2) @(negedge clk);
        b_rready = 1;
        @(posedge clk);
        while (!(b_rvalid && b_rready)) @(posedge clk);
        for (s = 0; s < 8; s = s + 1)
          mem_dst[blk*BLEN + k*8 + s] = b_rdata[16*s +: 16];
      end
      @(negedge clk); b_rready = 0;
    end
  endtask

  //---------- behavioural DMA responder ----------
  reg emu_done, emu_busy;
  assign sc_done = emu_done;
  assign sc_err  = 1'b0;

  initial begin : responder
    emu_done = 0;
    emu_busy = 0;
    forever begin
      @(posedge clk);
      if (reset_n && sc_req && !emu_busy) begin
        emu_busy = 1;
        if ((sc_dst[31:12] == 20'h40000) || (sc_dst[31:12] == 20'h40002)) begin
          $display("[RSP] load  %h -> %h len=%0d", sc_src, sc_dst, sc_len);
          b_write_block(sc_dst);
        end else begin
          $display("[RSP] store %h -> %h len=%0d", sc_src, sc_dst, sc_len);
          b_read_block(sc_src, (sc_dst[15:0] - 16'h4000) / (BLEN*2));
        end
        @(negedge clk); emu_done = 1;
        @(negedge clk); emu_done = 0;
        emu_busy = 0;
        $display("[RSP] done");
      end
    end
  end

  integer overlap_cycles = 0;
  always @(posedge clk)
    if (reset_n && emu_busy && dut.f_state == 3'd3) overlap_cycles <= overlap_cycles + 1;

  //---------- probes ----------
  integer dones, feedcnt, outnz, outc;
  initial begin dones = 0; feedcnt = 0; outnz = 0; outc = 0; end
  always @(posedge clk) begin
    if (reset_n && (dut.u_fir.g_core_quad.u_fixed_core.w_phase_sum[0] !== 48'd0) && (outnz < 3))
      $display("  [SUM] t=%0t phase0=%0d", $time, dut.u_fir.g_core_quad.u_fixed_core.w_phase_sum[0]);
    if (reset_n && (dut.u_fir.g_core_quad.u_fixed_core.r_accum[0] !== 48'd0) && (outnz < 6))
      $display("  [ACC] t=%0t acc0=%0d sat=%h ov=%b", $time,
               dut.u_fir.g_core_quad.u_fixed_core.r_accum[0],
               dut.u_fir.g_core_quad.u_fixed_core.w_sat0,
               dut.u_fir.g_core_quad.u_fixed_core.r_output_valid);
    if (reset_n && dut.out_fire) begin
      if (outc < 4) $display("  [OF%0d] idx=%0d data=%h", outc, dut.out_idx, dut.m_axis_data_tdata);
      outc <= outc + 1;
      if ((dut.m_axis_data_tdata !== 64'd0) && (outnz < 5))
        $display("  [OUT%0d] idx=%0d data=%h", outc, dut.out_idx, dut.m_axis_data_tdata);
      if (dut.m_axis_data_tdata !== 64'd0) outnz <= outnz + 1;
    end
    if (reset_n && dut.feed_fire && (feedcnt < 3)) begin
      $display("  [FEED] idx=%0d tdata=%h actv=%b bank=%b c1_0=%h hist0_0=%h hist1_0=%h",
               dut.feed_idx, dut.s_axis_data_tdata,
               dut.u_fir.g_core_quad.u_fixed_core.r_active_valid,
               dut.u_fir.g_core_quad.u_fixed_core.r_active_bank,
               dut.u_fir.g_core_quad.u_fixed_core.r_coeff_1[0],
               dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[0],
               dut.u_fir.g_core_quad.u_fixed_core.r_hist_1[0]);
      $display("  [LANE0] wl=%h wr=%h c=%h seg0=%h",
               dut.u_fir.g_core_quad.u_fixed_core.g_engine[0].g_lane[0].w_left,
               dut.u_fir.g_core_quad.u_fixed_core.g_engine[0].g_lane[0].w_right,
               dut.u_fir.g_core_quad.u_fixed_core.g_engine[0].g_lane[0].w_coeff,
               dut.u_fir.g_core_quad.u_fixed_core.w_segsum[0][47:0]);
      feedcnt <= feedcnt + 1;
    end
    if (reset_n && w_done) begin
      dones <= dones + 1;
      $display("  [DONE%0d] page=%b hist00=%h out_e0=%h out_e64=%h out_e65=%h out_o64=%h",
               dones + 1, dut.cur_out_page,
               dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[0],
               dut.out_even[0], dut.out_even[64], dut.out_even[65], dut.out_odd[64]);
    end
  end

  //---------- test ----------
  reg [31:0] v;
  reg [15:0] exp16;
  initial begin
    a_awvalid=0; a_awaddr=0; a_awid=0; a_awlen=0; a_awsize=3'b010; a_awburst=2'b01;
    a_wvalid=0; a_wdata=0; a_wstrb=4'hF; a_wlast=1; a_bready=0;
    a_arvalid=0; a_araddr=0; a_arid=0; a_arlen=0; a_arsize=3'b010; a_arburst=2'b01; a_rready=0;
    b_awvalid=0; b_awaddr=0; b_awid=0; b_awlen=0; b_awsize=3'b100; b_awburst=2'b01;
    b_wvalid=0; b_wdata=0; b_wstrb=16'hFFFF; b_wlast=1; b_bready=0;
    b_arvalid=0; b_araddr=0; b_arid=0; b_arlen=0; b_arsize=3'b100; b_arburst=2'b01; b_rready=0;
    errs = 0;
    #150;
    $display("==== SCHED UNIT TB START ====");

    a_wr32(FB + 32'h100, 32'h4000);
    for (k = 1; k < 41; k = k + 1) a_wr32(FB + 32'h100 + k*4, 32'h0);

    a_wr32(FB + 32'h308, 32'h0000_2000);
    a_wr32(FB + 32'h30C, 32'h0000_4000);
    a_wr32(FB + 32'h310, BLEN*2);
    a_wr32(FB + 32'h314, BLEN);
    a_wr32(FB + 32'h318, NB);
    a_wr32(FB + 32'h304, 32'h6);
    a_wr32(FB + 32'h300, 32'h5);          //start | CONT

    i = 0;
    v = 0;
    while ((i < 20000) && !v[1]) begin
      a_rd32(FB + 32'h304, v);
      i = i + 1;
    end
    $display("  sched status=%h after %0d polls", v, i);
    if (!v[1]) begin errs = errs + 1; $display("  [FAIL] scheduler done timeout"); end
    if (v[2])  begin errs = errs + 1; $display("  [FAIL] scheduler error code=%0d", (v>>16)&8'hFF); end
    a_rd32(FB + 32'h31C, v);
    $display("  done_blks=%0d (expect %0d)", v, NB);
    if (v !== NB) errs = errs + 1;
    $display("  [CORE] act_valid=%b bank=%b c0_0=%h c1_0=%h hist0=%h hist1=%h",
             dut.u_fir.g_core_quad.u_fixed_core.r_active_valid,
             dut.u_fir.g_core_quad.u_fixed_core.r_active_bank,
             dut.u_fir.g_core_quad.u_fixed_core.r_coeff_0[0],
             dut.u_fir.g_core_quad.u_fixed_core.r_coeff_1[0],
             dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[0],
             dut.u_fir.g_core_quad.u_fixed_core.r_hist_1[0]);

    for (b = 0; b < NB; b = b + 1) begin
      for (n = 0; n < BLEN; n = n + 1) begin
        exp16 = ((n == 0) || (n == 81)) ? 16'h0800 * (b + 1) : 16'h0000;
        if ((b == 0 && n == BLEN-1) || (b == 1 && n == 80)) exp16 = 16'h2000;
        if (mem_dst[b*BLEN + n] !== exp16) begin
          if (errs < 6) $display("  [MISMATCH] blk%0d n=%0d got=%0d exp=%0d", b, n, mem_dst[b*BLEN+n], exp16);
          errs = errs + 1;
        end
      end
    end

    if (overlap_cycles == 0) $fatal(1, "No DMA/FIR compute overlap observed");
    $display("  overlapped compute cycles=%0d", overlap_cycles);
    if (errs == 0) $display("==== SCHED UNIT ALL PASS ====");
    else           $display("==== SCHED UNIT FAIL errs=%0d ====", errs);
    $finish;
  end

  initial begin #20_000_000; $fatal(1, "SCHED UNIT TIMEOUT"); end
endmodule
