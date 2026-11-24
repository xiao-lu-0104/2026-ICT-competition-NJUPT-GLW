`timescale 1ns/1ps

//fir_wrap quad-mode (P_FIR_SPC=4) regression: same constant-input prefix-sum
//check as tb_fir_wrap, but with 64-bit buffer entries (two 32-bit writes per
//entry, two results per 32-bit read word).
module tb_fir_wrap_quad;

  localparam integer NB = 256;                 //samples (N=256 block, same as tb_perf P2)
  localparam integer NENT = (NB + 3) / 4;      //64 entries of 4 samples
  localparam [31:0]FB = 32'h4000_0000;

  reg clk;
  reg reset_n;
  integer errs;

  // P00c: edge-indexed protocol timing, independent of bus task/poll latency.
  integer ptick=0, pctrl=0, pstart=0, pfirstin=-1, plastin=0;
  integer pfirstout=-1, plastout=0, pin=0, pout=0, prun=0;
  reg ptracking=0;
  always @(posedge clk) begin
    ptick=ptick+1;
    if (!reset_n) ptracking=0;
    else begin
      if (dut.start_evt && !dut.busy_r) pctrl=ptick;
      if ((dut.start_d || dut.sch_start_d) && !dut.busy_r && dut.block_len!=0) begin
        pstart=ptick; pfirstin=-1; pfirstout=-1; pin=0; pout=0; prun=0; ptracking=1;
      end
      if (ptracking) begin
        if (dut.f_state==3) prun=prun+1;
        if (dut.feed_fire) begin
          if (pfirstin<0) pfirstin=ptick;
          plastin=ptick; pin=pin+1;
        end
        if (dut.out_fire) begin
          if (pfirstout<0) pfirstout=ptick;
          plastout=ptick; pout=pout+1;
        end
        // done_pulse is observed one edge after the DONE/commit edge.
        if (dut.done_pulse) begin
          ptracking=0;
          $display("P00C dw=32 n=%0d ctrl=%0d accept=%0d firstin=%0d lastin=%0d firstout=%0d lastout=%0d done=%0d run=%0d in=%0d out=%0d",dut.block_len,pctrl,pstart,pfirstin,plastin,pfirstout,plastout,ptick-1,prun,pin,pout);
          if (ptick-1-plastout != 0)
            $fatal(1,"P00c DONE/last output commit boundary mismatch");
          #1;
          if (dut.fc_cyc_s !== plastout-pstart || dut.fc_run_s !== prun ||
              dut.fc_inw_s !== pin || dut.fc_outw_s !== pout)
            $fatal(1,"P00c snapshot disagrees with independent edge scoreboard");
          if (pin != (dut.block_len+3)/4 || pout != pin)
            $fatal(1,"P00c sample count mismatch");
          $display("P00C SNAP PASS cyc=%0d run=%0d accept_to_done=%0d",dut.fc_cyc_s,dut.fc_run_s,ptick-1-pstart);
        end
      end
    end
  end

  initial clk = 0;
  always #10 clk = ~clk;

  reg c_awvalid;
  wire c_awready;
  reg [31:0]c_awaddr;
  reg c_awid;
  reg [7:0]c_awlen;
  reg [2:0]c_awsize;
  reg [1:0]c_awburst;
  reg [31:0]c_wdata;
  reg [3:0]c_wstrb;
  reg c_wlast;
  reg c_wvalid;
  wire c_wready;
  wire c_bid;
  wire [1:0]c_bresp;
  wire c_bvalid;
  reg c_bready;

  reg c_arvalid;
  wire c_arready;
  reg [31:0]c_araddr;
  reg c_arid;
  reg [7:0]c_arlen;
  reg [2:0]c_arsize;
  reg [1:0]c_arburst;
  wire c_rid;
  wire [31:0]c_rdata;
  wire [1:0]c_rresp;
  wire c_rlast;
  wire c_rvalid;
  reg c_rready;

  reg c_id;

  wire o_done;
  integer done_cnt;

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
    .P_FIR_SPC(4),
    .P_INPUT_SAMPLE_RATE_HZ(25_000_000),
    .P_DATA_FRAC_BITS(0),
    .P_COEFF_FRAC_BITS(0),
    .P_OUTPUT_FRAC_BITS(0)
  ) dut (
    .clk(clk),
    .reset_n(reset_n),
    .o_done(o_done),
    .s_awid(c_awid),
    .s_awaddr(c_awaddr),
    .s_awlen(c_awlen),
    .s_awsize(c_awsize),
    .s_awburst(c_awburst),
    .s_awvalid(c_awvalid),
    .s_awready(c_awready),
    .s_wdata(c_wdata),
    .s_wstrb(c_wstrb),
    .s_wlast(c_wlast),
    .s_wvalid(c_wvalid),
    .s_wready(c_wready),
    .s_bid(c_bid),
    .s_bresp(c_bresp),
    .s_bvalid(c_bvalid),
    .s_bready(c_bready),
    .s_arid(c_arid),
    .s_araddr(c_araddr),
    .s_arlen(c_arlen),
    .s_arsize(c_arsize),
    .s_arburst(c_arburst),
    .s_arvalid(c_arvalid),
    .s_arready(c_arready),
    .s_rid(c_rid),
    .s_rdata(c_rdata),
    .s_rresp(c_rresp),
    .s_rlast(c_rlast),
    .s_rvalid(c_rvalid),
    .s_rready(c_rready)
  );

  always @(posedge clk)
    if (o_done) done_cnt = done_cnt + 1;

  //debug probes: capture the exact stream words entering/leaving the core
  integer feed_fd;
  initial feed_fd = $fopen("E:/ICT/logs/misc/wrap_feed_dbg.hex", "w");

  integer fcnt, kk;
  initial fcnt = 0;
  always @(posedge clk)
    if (reset_n && dut.feed_fire) begin
      for (kk = 0; kk < 22; kk = kk + 1)
        if (dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[kk] != 0)
          $display("  [fire%0d] slot%0d=%h", fcnt, kk, dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[kk]);
      fcnt = fcnt + 1;
    end

  always @(posedge clk)
    if (!reset_n) ;
    else if (dut.feed_fire) begin
      $display("  [feed] idx=%0d data=%h", dut.feed_idx, dut.s_axis_data_tdata);
      $fwrite(feed_fd, "%016h\n", dut.s_axis_data_tdata);
    end
  always @(posedge clk)
    if (!reset_n) ;
    else if (dut.out_fire)
      $display("  [out ] t=%0t idx=%0d data=%h", $time, dut.out_idx, dut.m_axis_data_tdata);

  //dump chain 0 content at the issue steps that compute y[20..23], y[52..55], y[56..59]
  integer dump_slot;
  always @(posedge clk)
    if (reset_n && dut.feed_fire && (dut.feed_idx == 9'd5 || dut.feed_idx == 9'd13 || dut.feed_idx == 9'd14)) begin
      $write("  [chain0] feed_idx=%0d :", dut.feed_idx);
      for (dump_slot = 0; dump_slot < 22; dump_slot = dump_slot + 1)
        $write(" %h", dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[dump_slot]);
      $write("\n");
    end

  //probe the actual lane read lines for y[54..57] (tap d=54..57 = lane 27/26/25/24 right reads)
  always @(posedge clk)
    if (reset_n && dut.feed_fire && (dut.feed_idx == 9'd13))
      $display("  [rd13] r2i27=%h r3i26=%h",
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[2].g_lane[27].w_right,
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[3].g_lane[26].w_right);
  always @(posedge clk)
    if (reset_n && dut.feed_fire && (dut.feed_idx == 9'd14))
      $display("  [rd14] r0i25=%h r1i24=%h",
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[0].g_lane[25].w_right,
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[1].g_lane[24].w_right);

  //show all four chains at slots 13 and 14 (which one holds x[0]?)
  always @(posedge clk)
    if (reset_n && dut.feed_fire && (dut.feed_idx == 9'd13))
      $display("  [ch13] c0=%h c1=%h c2=%h c3=%h",
        dut.u_fir.g_core_quad.u_fixed_core.r_hist_0[13],
        dut.u_fir.g_core_quad.u_fixed_core.r_hist_1[13],
        dut.u_fir.g_core_quad.u_fixed_core.r_hist_2[13],
        dut.u_fir.g_core_quad.u_fixed_core.r_hist_3[13]);

  //compile-time mapping constants of the suspect lanes
  always @(posedge clk)
    if (reset_n && dut.feed_fire && (dut.feed_idx == 9'd13))
      $display("  [lp] r2i27 CR=%0d JR=%0d | r3i26 CR=%0d JR=%0d",
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[2].g_lane[27].LP_CR,
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[2].g_lane[27].LP_JR,
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[3].g_lane[26].LP_CR,
        dut.u_fir.g_core_quad.u_fixed_core.g_engine[3].g_lane[26].LP_JR);

  task axi_wr;
    input [31:0]a;
    input [31:0]d;
    begin
      @(negedge clk);
      c_awvalid = 1;
      c_awaddr = a;
      c_awid = c_id;
      c_awlen = 8'd0;
      c_awsize = 3'b010;
      c_awburst = 2'b01;
      c_wvalid = 1;
      c_wdata = d;
      c_wstrb = 4'hF;
      c_wlast = 1'b1;
      c_bready = 1;
      @(posedge clk);
      @(negedge clk);
      c_awvalid = 0;
      @(posedge clk);
      @(negedge clk);
      c_wvalid = 0;
      while (!c_bvalid) @(posedge clk);
      @(posedge clk);
      @(negedge clk);
      c_bready = 0;
    end
  endtask

  task axi_rd;
    input [31:0]a;
    output [31:0]d;
    begin
      @(negedge clk);
      c_arvalid = 1;
      c_araddr = a;
      c_arid = c_id;
      c_arlen = 8'd0;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      c_rready = 1;
      @(posedge clk);
      @(negedge clk);
      c_arvalid = 0;
      while (!c_rvalid) @(posedge clk);
      d = c_rdata;
      @(posedge clk);
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  integer i, j;
  integer acc;
  integer expected;
  reg [31:0]rd;

  //block cycle counters: armed before the CTRL write, frozen at o_done
  integer  cyc_ctr;
  integer  cyc_ctr2;
  reg      timing;
  reg      timing2;
  always @(posedge clk) begin
    if (timing) begin
      if (o_done) begin
        timing = 1'b0;
        $display("[perf] quad block1 N=%0d: %0d cycles (%.2f samples/cycle)",
                 NB, cyc_ctr, NB * 1.0 / cyc_ctr);
      end else begin
        cyc_ctr = cyc_ctr + 1;
      end
    end
    if (timing2) begin
      if (o_done) begin
        timing2 = 1'b0;
        $display("[perf] quad block2 CONT N=%0d: %0d cycles (%.2f samples/cycle)",
                 NB, cyc_ctr2, NB * 1.0 / cyc_ctr2);
      end else begin
        cyc_ctr2 = cyc_ctr2 + 1;
      end
    end
  end

  //ramp stimulus x[i] = i+1 and a fully general convolution reference
  reg     [15:0] xramp [0:255];
  integer yref   [0:255];
  integer dsum;

  task build_reference;
    integer n, d, hd;
    begin
      for (n = 0; n < 256; n = n + 1)
        xramp[n] = (n == 0) ? 16'd1 : 16'd0;   //pulse x[0]=1
      for (n = 0; n < 256; n = n + 1) begin
        dsum = 0;
        for (d = 0; d <= 81; d = d + 1) begin
          if ((n - d) >= 0) begin
            hd = 1;                             //all-ones coefficients (minimal repro)
            dsum = dsum + hd * xramp[n - d];
          end
        end
        yref[n] = dsum;
      end
    end
  endtask

  initial begin
    c_awvalid = 0;
    c_awaddr = 0;
    c_awid = 0;
    c_awlen = 0;
    c_awsize = 3'b010;
    c_awburst = 2'b01;
    c_wvalid = 0;
    c_wdata = 0;
    c_wstrb = 4'hF;
    c_wlast = 1'b1;
    c_bready = 0;
    c_arvalid = 0;
    c_araddr = 0;
    c_arid = 0;
    c_arlen = 0;
    c_arsize = 3'b010;
    c_arburst = 2'b01;
    c_rready = 0;
    c_id = 0;
    errs = 0;
    done_cnt = 0;
    cyc_ctr = 0;
    cyc_ctr2 = 0;
    timing = 1'b0;
    timing2 = 1'b0;
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $display("==== FIR WRAP QUAD TB START ====");

    build_reference;

    //TAP_NUM
    axi_rd(FB + 32'h008, rd);
    if (rd !== 82) begin
      errs = errs + 1;
      $display("  [FAIL] TAP_NUM=%h", rd);
    end

    //block len
    axi_wr(FB + 32'h00C, NB);

    //41 coefficients all equal 1
    for (i = 0; i < 41; i = i + 1)
      axi_wr(FB + 32'h100 + i * 4, 32'h1);

    //pulse stimulus: all zeros, then x[0]=1 (quad mode packing)
    for (j = 0; j < NENT; j = j + 1) begin
      axi_wr(FB + 32'h400 + j * 8,     32'h0000_0000);
      axi_wr(FB + 32'h400 + j * 8 + 4, 32'h0000_0000);
    end
    axi_wr(FB + 32'h400, 32'h0000_0001);   //x[0] = 1

    //debug: read back the first entries before start
    for (j = 0; j < 6; j = j + 1) begin
      axi_rd(FB + 32'h400 + j * 8, rd);
      $display("  [dbg] ent %0d low  = %h", j, rd);
      axi_rd(FB + 32'h400 + j * 8 + 4, rd);
      $display("  [dbg] ent %0d high = %h", j, rd);
    end

    //start
    cyc_ctr  = 0;
    timing   = 1'b1;
    axi_wr(FB, 32'h1);

    //poll done
    i = 0;
    rd = 32'h0;
    while ((i < 2000) && !rd[1]) begin
      axi_rd(FB + 32'h004, rd);
      i = i + 1;
    end
    if (!rd[1]) begin
      errs = errs + 1;
      $display("  [FAIL] done timeout STATUS=%h", rd);
    end
    if (done_cnt == 0) begin
      errs = errs + 1;
      $display("  [FAIL] no o_done pulse");
    end

    //busy released
    axi_rd(FB + 32'h004, rd);
    if (rd[0]) begin
      errs = errs + 1;
      $display("  [FAIL] busy still high");
    end

    //outputs vs convolution reference (read words carry sample pairs)
    for (i = 0; i < NB; i = i + 1) begin
      expected = yref[i] & 32'hFFFF;
      if ((i % 2) == 0) begin
        //read the word that carries y[i] (low half) and y[i+1] (high half)
        axi_rd(FB + 32'h800 + (i / 2) * 4, rd);
        if (rd[15:0] !== expected[15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] y[%0d]=%0d expect %0d", i, rd[15:0], expected);
        end
      end else begin
        if (rd[31:16] !== expected[15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] y[%0d]=%0d expect %0d", i, rd[31:16], expected);
        end
      end
    end

    //block 2: CONT chained block, all-zero payload -> all-zero outputs
    for (j = 0; j < NENT; j = j + 1) begin
      axi_wr(FB + 32'h400 + j * 8,     32'h0000_0000);
      axi_wr(FB + 32'h400 + j * 8 + 4, 32'h0000_0000);
    end
    cyc_ctr2 = 0;
    timing2  = 1'b1;
    axi_wr(FB, 32'h3);                  //START | CONT (no reload/reset)
    i = 0;
    rd = 32'h0;
    while ((i < 2000) && !rd[1]) begin
      axi_rd(FB + 32'h004, rd);
      i = i + 1;
    end
    if (!rd[1]) begin
      errs = errs + 1;
      $display("  [FAIL] block2 done timeout STATUS=%h", rd);
    end
    for (i = 0; i < NB; i = i + 1) begin
      if ((i % 2) == 0) begin
        axi_rd(FB + 32'h800 + (i / 2) * 4, rd);
        if (rd[15:0] !== 16'h0) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH2] y[%0d]=%0d expect 0", i, rd[15:0]);
        end
      end else begin
        if (rd[31:16] !== 16'h0) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH2] y[%0d]=%0d expect 0", i, rd[31:16]);
        end
      end
    end

    if (errs == 0) $display("==== FIR WRAP QUAD ALL PASS (2 blocks) ====");
    else $display("==== %0d ERRORS ====", errs);
    $fclose(feed_fd);
    $finish;
  end

  initial begin
    #5_000_000;
    $display("==== FIR WRAP QUAD WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
