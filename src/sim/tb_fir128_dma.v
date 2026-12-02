`timescale 1ns/1ps
//tb_fir64_dma: the firmware's run_one() path in isolation, 64-bit data plane:
//  A = CPU-side 32b single beats  -> axi_merge64 port A (coeffs/ctl/status)
//  B = DMA-style 64b bursts       -> axi_merge64 port B (IN payload / OUT results)
//  S = fir_wrap (P_FIR_SPC=4, P_DW=64)
//Checks the exact system wiring suspects: burst writes into the FIR IN window,
//burst reads of the OUT window, and A/B interleaving while the engine runs.

module tb_fir128_dma #(parameter integer P_SCHED_EN = 0);

  localparam [31:0] FB = 32'h4000_0000;
  localparam integer N  = 16;                  //samples (4 entries)
  localparam integer NENT = (N + 7) / 8;

  reg clk, reset_n;
  integer errs;
  reg check_done_commit=0;
  always @(negedge clk) begin
    if (check_done_commit && dut.done_r &&
        dut.out_odd[1] !== 64'h0001_0001_0001_0001)
      $fatal(1,"FIR DONE preceded final BRAM commit");
  end


  // P00c: edge-indexed protocol timing, independent of bus task/poll latency.
  integer ptick=0, pctrl=0, pstart=0, pfirstin=-1, plastin=0;
  integer pfirstout=-1, plastout=0, pin=0, pout=0, prun=0;
  integer output_ticks[0:127];
  integer steady_expected_cycles,steady_expected_samples,steady_j;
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
          output_ticks[pout]=ptick;
          plastout=ptick; pout=pout+1;
        end
        // done_pulse is observed one edge after the DONE/commit edge.
        if (dut.done_pulse) begin
          ptracking=0;
          $display("P00C dw=128 n=%0d ctrl=%0d accept=%0d firstin=%0d lastin=%0d firstout=%0d lastout=%0d done=%0d run=%0d in=%0d out=%0d",dut.block_len,pctrl,pstart,pfirstin,plastin,pfirstout,plastout,ptick-1,prun,pin,pout);
          if (ptick-1-plastout != 1)
            $fatal(1,"P00c DONE/last output commit boundary mismatch");
          #1;
          if (dut.fc_cyc_s !== plastout-pstart || dut.fc_run_s !== prun ||
              dut.fc_inw_s !== pin || dut.fc_outw_s !== pout)
            $fatal(1,"P00c snapshot disagrees with independent edge scoreboard");
          if (pin != (dut.block_len+3)/4 || pout != pin)
            $fatal(1,"P00c sample count mismatch");
          steady_expected_cycles=(plastin>pfirstout)?plastin-pfirstout:0;
          steady_expected_samples=0;
          for(steady_j=0;steady_j<pout;steady_j=steady_j+1)
            if(output_ticks[steady_j]>pfirstout && output_ticks[steady_j]<=plastin)
              steady_expected_samples=steady_expected_samples+4;
          if (dut.steady_cycles_s !== steady_expected_cycles ||
              dut.steady_samples_s !== steady_expected_samples)
            $fatal(1,"Steady counters disagree with independent edge scoreboard");
          if(steady_expected_cycles!=0)
            $display("STRICT STEADY samples=%0d MAC_cycles=%0d ratio=%0f",
              steady_expected_samples,steady_expected_cycles,
              1.0*steady_expected_samples/steady_expected_cycles);
          $display("P00C SNAP PASS cyc=%0d run=%0d accept_to_done=%0d",dut.fc_cyc_s,dut.fc_run_s,ptick-1-pstart);
        end
      end
    end
  end

  initial clk = 0;
  always #10 clk = ~clk;
  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  //A: 32b
  reg  [0:0]  a_awid;  reg [31:0] a_awaddr; reg [7:0] a_awlen; reg [2:0] a_awsize; reg [1:0] a_awburst;
  reg  a_awvalid; wire a_awready;
  reg  [31:0] a_wdata; reg [3:0] a_wstrb; reg a_wlast, a_wvalid; wire a_wready;
  wire [0:0] a_bid; wire [1:0] a_bresp; wire a_bvalid; reg a_bready;
  reg  [0:0]  a_arid;  reg [31:0] a_araddr; reg [7:0] a_arlen; reg [2:0] a_arsize; reg [1:0] a_arburst;
  reg  a_arvalid; wire a_arready;
  wire [0:0] a_rid; wire [31:0] a_rdata; wire [1:0] a_rresp; wire a_rlast, a_rvalid; reg a_rready;

  //B: 64b
  reg  [0:0]  b_awid;  reg [31:0] b_awaddr; reg [7:0] b_awlen; reg [2:0] b_awsize; reg [1:0] b_awburst;
  reg  b_awvalid; wire b_awready;
  reg  [127:0] b_wdata; reg [15:0] b_wstrb; reg b_wlast, b_wvalid; wire b_wready;
  wire [0:0] b_bid; wire [1:0] b_bresp; wire b_bvalid; reg b_bready;
  reg  [0:0]  b_arid;  reg [31:0] b_araddr; reg [7:0] b_arlen; reg [2:0] b_arsize; reg [1:0] b_arburst;
  reg  b_arvalid; wire b_arready;
  wire [0:0] b_rid; wire [127:0] b_rdata; wire [1:0] b_rresp; wire b_rlast, b_rvalid; reg b_rready;

  //S: to FIR
  wire [0:0]  s_awid;  wire [31:0] s_awaddr; wire [7:0] s_awlen; wire [2:0] s_awsize; wire [1:0] s_awburst;
  wire s_awvalid, s_awready;
  wire [127:0] s_wdata; wire [15:0] s_wstrb; wire s_wlast, s_wvalid, s_wready;
  wire [0:0] s_bid; wire [1:0] s_bresp; wire s_bvalid, s_bready;
  wire [0:0]  s_arid;  wire [31:0] s_araddr; wire [7:0] s_arlen; wire [2:0] s_arsize; wire [1:0] s_arburst;
  wire s_arvalid, s_arready;
  wire [0:0] s_rid; wire [127:0] s_rdata; wire [1:0] s_rresp; wire s_rlast, s_rvalid, s_rready;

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
    .s_awid(s_awid), .s_awaddr(s_awaddr), .s_awlen(s_awlen), .s_awsize(s_awsize), .s_awburst(s_awburst),
    .s_awvalid(s_awvalid), .s_awready(s_awready),
    .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wlast(s_wlast), .s_wvalid(s_wvalid), .s_wready(s_wready),
    .s_bid(s_bid), .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
    .s_arid(s_arid), .s_araddr(s_araddr), .s_arlen(s_arlen), .s_arsize(s_arsize), .s_arburst(s_arburst),
    .s_arvalid(s_arvalid), .s_arready(s_arready),
    .s_rid(s_rid), .s_rdata(s_rdata), .s_rresp(s_rresp), .s_rlast(s_rlast), .s_rvalid(s_rvalid), .s_rready(s_rready)
  );

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
    .P_FIR_SPC(4),
    .P_DW(128),
    .P_SCHED_EN(P_SCHED_EN),
    .P_INPUT_SAMPLE_RATE_HZ(25_000_000),
    .P_DATA_FRAC_BITS(0),
    .P_COEFF_FRAC_BITS(0),
    .P_OUTPUT_FRAC_BITS(0)
  ) dut (
    .clk(clk), .reset_n(reset_n), .o_done(),
    .s_awid(s_awid), .s_awaddr(s_awaddr), .s_awlen(s_awlen), .s_awsize(s_awsize), .s_awburst(s_awburst),
    .s_awvalid(s_awvalid), .s_awready(s_awready),
    .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wlast(s_wlast), .s_wvalid(s_wvalid), .s_wready(s_wready),
    .s_bid(s_bid), .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
    .s_arid(s_arid), .s_araddr(s_araddr), .s_arlen(s_arlen), .s_arsize(s_arsize), .s_arburst(s_arburst),
    .s_arvalid(s_arvalid), .s_arready(s_arready),
    .s_rid(s_rid), .s_rdata(s_rdata), .s_rresp(s_rresp), .s_rlast(s_rlast), .s_rvalid(s_rvalid), .s_rready(s_rready)
  );

  integer i, k;
  reg [31:0] st2;
  reg [127:0] held_status;

  //Status must remain a snapshot while RREADY is low, even when FIR finishes.
  task stalled_status_read;
    integer pause_cycle;
    begin
      @(negedge clk);
      b_araddr = FB+4; b_arlen = 0; b_arsize = 2; b_arburst = 1;
      b_arvalid = 1; b_rready = 0;
      @(posedge clk); while (!b_arready) @(posedge clk);
      @(negedge clk); b_arvalid = 0;
      while (!b_rvalid) @(negedge clk);
      held_status = b_rdata;
      for (pause_cycle=0; pause_cycle<80; pause_cycle=pause_cycle+1) begin
        @(negedge clk);
        if (!b_rvalid || b_rdata !== held_status) $fatal(1, "FIR status changed during R stall");
      end
      b_rready = 1;
      @(posedge clk); @(negedge clk); b_rready = 0;
    end
  endtask

  task a_wr32;
    input [31:0] a; input [31:0] d;
    begin
      @(negedge clk);
      a_awvalid = 1; a_awaddr = a; a_awid = 0; a_awlen = 0; a_awsize = 3'b010; a_awburst = 2'b01;
      a_wvalid = 1; a_wdata = d; a_wstrb = 4'hF; a_wlast = 1; a_bready = 1;
      fork
        begin while (!(a_awvalid && a_awready)) @(posedge clk); end
        begin while (!(a_wvalid  && a_wready )) @(posedge clk); end
      join
      @(negedge clk);
      a_awvalid = 0; a_wvalid = 0;
      while (!a_bvalid) @(posedge clk);
      @(posedge clk); @(negedge clk); a_bready = 0;
    end
  endtask

  task a_rd32;
    input [31:0] a; output [31:0] d;
    begin
      @(negedge clk);
      a_arvalid = 1; a_araddr = a; a_arid = 0; a_arlen = 0; a_arsize = 3'b010; a_arburst = 2'b01;
      a_rready = 1;
      while (!(a_arvalid && a_arready)) @(posedge clk);
      @(negedge clk); a_arvalid = 0;
      while (!a_rvalid) @(posedge clk);
      d = a_rdata;
      @(posedge clk); @(negedge clk); a_rready = 0;
    end
  endtask

  //DMA-style 64b write burst
  task b_wr_burst;
    input [31:0] base; input integer n;
    input [127:0] d0; input [127:0] d1; input [127:0] d2; input [127:0] d3;
    begin
      @(negedge clk);
      b_awvalid = 1; b_awaddr = base; b_awid = 0; b_awlen = n - 1; b_awsize = 3'b100; b_awburst = 2'b01;
      b_wvalid = 0;
      while (!(b_awvalid && b_awready)) @(posedge clk);
      @(negedge clk); b_awvalid = 0;
      for (k = 0; k < n; k = k + 1) begin
        b_wvalid = 1;
        b_wdata = (k == 0) ? d0 : (k == 1) ? d1 : (k == 2) ? d2 : d3;
        b_wstrb = 16'hFFFF; b_wlast = (k == n - 1);
        while (!(b_wvalid && b_wready)) @(posedge clk);
        @(negedge clk);
      end
      b_wvalid = 0;
      b_bready = 1;
      while (!b_bvalid) @(posedge clk);
      @(posedge clk); @(negedge clk); b_bready = 0;
    end
  endtask

  //DMA-style 64b read burst; expect pattern d0..d3
  task b_rd_burst_chk;
    input [31:0] base; input integer n;
    input [127:0] d0; input [127:0] d1; input [127:0] d2; input [127:0] d3;
    reg [127:0] exp;
    begin
      @(negedge clk);
      b_arvalid = 1; b_araddr = base; b_arid = 0; b_arlen = n - 1; b_arsize = 3'b100; b_arburst = 2'b01;
      b_rready = 1;
      while (!(b_arvalid && b_arready)) @(posedge clk);
      @(negedge clk); b_arvalid = 0;
      for (k = 0; k < n; k = k + 1) begin
        @(posedge clk);
        while (!(b_rvalid && b_rready)) @(posedge clk);
        exp = (k == 0) ? d0 : (k == 1) ? d1 : (k == 2) ? d2 : d3;
        if (b_rdata !== exp) begin
          errs = errs + 1;
          if (errs <= 10) $display("  [FAIL] rd beat%0d = %h expect %h", k, b_rdata, exp);
        end
      end
      @(negedge clk); b_rready = 0;
    end
  endtask

  initial begin
    a_awvalid = 0; a_awaddr = 0; a_awid = 0; a_awlen = 0; a_awsize = 3'b010; a_awburst = 2'b01;
    a_wvalid = 0; a_wdata = 0; a_wstrb = 4'hF; a_wlast = 1; a_bready = 0;
    a_arvalid = 0; a_araddr = 0; a_arid = 0; a_arlen = 0; a_arsize = 3'b010; a_arburst = 2'b01; a_rready = 0;
    b_awvalid = 0; b_awaddr = 0; b_awid = 0; b_awlen = 0; b_awsize = 3'b100; b_awburst = 2'b01;
    b_wvalid = 0; b_wdata = 0; b_wstrb = 16'hFFFF; b_wlast = 1; b_bready = 0;
    b_arvalid = 0; b_araddr = 0; b_arid = 0; b_arlen = 0; b_arsize = 3'b100; b_arburst = 2'b01; b_rready = 0;
    errs = 0;
    #150;

    $display("==== FIR128+DMA TB START ====");

    //coeffs all 1; block len N
    for (i = 0; i < 41; i = i + 1)
      a_wr32(FB + 32'h100 + i * 4, 32'h1);
    a_wr32(FB + 32'h00C, N);                       //BLEN

    //DMA-style burst into IN window: impulse x[0]=1 in entry 0
    b_wr_burst(FB + 32'h400, NENT, 64'h0000_0000_0000_0001, 64'h0, 64'h0, 64'h0);

    //start via A and poll while the engine runs
    a_wr32(FB, 32'h1);                             //START
    stalled_status_read();
    i = 0;
    begin : wait_loop
      reg [31:0] st;
      st = 0;
      while ((i < 2000) && !st[1]) begin
        a_rd32(FB + 32'h004, st);
        i = i + 1;
      end
      if (!st[1]) begin
        errs = errs + 1;
        $display("  [FAIL] done timeout st=%h", st);
      end
    end

    //DMA-style burst read of OUT: y[0..15] = 1 (impulse * all-ones taps)
    b_rd_burst_chk(FB + 32'h800, NENT,
                   128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001,
                   128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001);

    //interleaved: B writes new payload (zeros) while A polls status
    fork
      b_wr_burst(FB + 32'h400, NENT, 64'h0, 64'h0, 64'h0, 64'h0);
      begin
        for (i = 0; i < 4; i = i + 1) a_rd32(FB + 32'h004, st2);
      end
    join

    //CONT run on zero payload -> all-zero output (A checks one word, B the rest)
    a_wr32(FB + 32'h004, 32'h2);                   //clear stale DONE before starting
    repeat (20) @(posedge clk);
    $display("  [dbg] before CONT: in_buf[0]=%h f_state=%0d busy=%b done=%b",
             dut.in_even[0], dut.f_state, dut.busy_r, dut.done_r);
    a_wr32(FB, 32'h3);                             //START | CONT
    $display("  [dbg] after CTRL=3 write: f_state=%0d busy=%b done=%b start_d=%b",
             dut.f_state, dut.busy_r, dut.done_r, dut.start_d);
    i = 0;
    begin : wait_loop2
      reg [31:0] st;
      st = 0;
      while ((i < 2000) && !st[1]) begin
        a_rd32(FB + 32'h004, st);
        i = i + 1;
      end
      if (!st[1]) begin
        errs = errs + 1;
        $display("  [FAIL] cont done timeout st=%h", st);
      end
      $display("  [dbg] after CONT: f_state=%0d busy=%b done=%b out_buf[0]=%h",
               dut.f_state, dut.busy_r, dut.done_r, dut.out_even[0]);
    end
    //CONT keeps history: with N=16 the impulse x[0]=1 from block1 is still
    //inside the 82-tap window, so every block2 output is 1 (same as block1)
    b_rd_burst_chk(FB + 32'h800, NENT,
                   128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001,
                   128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001);

    //P01 counters: the CONT block just finished must leave a frozen snapshot
    //(N=16 samples, 4 samples per 128-bit entry -> inw=outw=4 beats)
    begin : p01
      reg [31:0] v_ver, v_cyc, v_run, v_inw, v_outw, v_iw, v_ob, v_blen, v_chk;
      a_rd32(FB + 32'h01C, v_ver);
      a_rd32(FB + 32'h020, v_cyc);
      a_rd32(FB + 32'h024, v_run);
      a_rd32(FB + 32'h028, v_inw);
      a_rd32(FB + 32'h02C, v_outw);
      a_rd32(FB + 32'h030, v_iw);
      a_rd32(FB + 32'h034, v_ob);
      a_rd32(FB + 32'h038, v_blen);
      $display("  P01 FIR snap: ver=%h cyc=%0d run=%0d inw=%0d outw=%0d inwait=%0d outbp=%0d blen=%0d",
               v_ver, v_cyc, v_run, v_inw, v_outw, v_iw, v_ob, v_blen);
      if (v_ver !== 32'h0000_0201) begin errs = errs + 1; $display("  [P01 FAIL] FIR window VER"); end
      if (v_blen !== 32'd16)       begin errs = errs + 1; $display("  [P01 FAIL] blen=%0d", v_blen); end
      if (v_inw !== 32'd4)         begin errs = errs + 1; $display("  [P01 FAIL] inw=%0d", v_inw); end
      if (v_outw !== 32'd4)        begin errs = errs + 1; $display("  [P01 FAIL] outw=%0d", v_outw); end
      if ((v_run > v_cyc) || (v_cyc == 0)) begin
        errs = errs + 1; $display("  [P01 FAIL] cyc=%0d run=%0d", v_cyc, v_run);
      end
      a_rd32(FB + 32'h028, v_chk);
      if (v_chk !== v_inw) begin errs = errs + 1; $display("  [P01 FAIL] snapshot not frozen"); end
    end

    //P04: independent block with CLEAN coefficients must clear history but keep
    //the committed bank (fast path), then a coefficient write must force reload.
    begin : p04
      reg [31:0] v_ver, v_dirty, w0;
      b_wr_burst(FB + 32'h400, NENT, 64'h0000_0000_0000_0001, 64'h0, 64'h0, 64'h0);
      a_wr32(FB + 32'h004, 32'h2);               //clear stale DONE
      a_wr32(FB, 32'h1);                         //START, non-CONT
      i = 0;
      w0 = 0;
      while ((i < 2000) && !w0[1]) begin
        a_rd32(FB + 32'h004, w0);
        i = i + 1;
      end
      if (!w0[1]) begin errs = errs + 1; $display("  [P04 FAIL] block A timeout"); end
      b_rd_burst_chk(FB + 32'h800, NENT,
                     128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001,
                     128'h0001_0001_0001_0001_0001_0001_0001_0001, 128'h0001_0001_0001_0001_0001_0001_0001_0001);
      a_rd32(FB + 32'h010, v_ver);
      a_rd32(FB + 32'h014, v_dirty);
      $display("  P04 A: coeff_ver=%0d dirty=%0d (expect 1/0)", v_ver, v_dirty);
      if (v_dirty !== 32'd0) begin errs = errs + 1; $display("  [P04 FAIL] dirty stuck"); end

      //write every tap = 2 while idle -> dirty, next block must reload/commit
      for (i = 0; i < 41; i = i + 1) a_wr32(FB + 32'h100 + i * 4, 32'h2);
      a_rd32(FB + 32'h014, v_dirty);
      if (v_dirty !== 32'd1) begin errs = errs + 1; $display("  [P04 FAIL] write did not set dirty"); end
      a_wr32(FB + 32'h004, 32'h2);
      a_wr32(FB, 32'h1);
      i = 0;
      w0 = 0;
      while ((i < 2000) && !w0[1]) begin
        a_rd32(FB + 32'h004, w0);
        i = i + 1;
      end
      if (!w0[1]) begin errs = errs + 1; $display("  [P04 FAIL] block B timeout"); end
      b_rd_burst_chk(FB + 32'h800, NENT,
                     128'h0002_0002_0002_0002_0002_0002_0002_0002, 128'h0002_0002_0002_0002_0002_0002_0002_0002,
                     128'h0002_0002_0002_0002_0002_0002_0002_0002, 128'h0002_0002_0002_0002_0002_0002_0002_0002);
      a_rd32(FB + 32'h010, v_ver);
      a_rd32(FB + 32'h014, v_dirty);
      $display("  P04 B: coeff_ver=%0d dirty=%0d (expect 2/0)", v_ver, v_dirty);
      if ((v_ver !== 32'd2) || (v_dirty !== 32'd0)) begin
        errs = errs + 1; $display("  [P04 FAIL] reload/version mismatch");
      end
    end

    //P05 wrapper-level scheduler register test (only in the P_SCHED_EN build):
    //proves the 0x300 window is written/read through the FIR slave before any
    //DMA involvement. Also checks the bad-config error path (NBLK=0 -> code 1).
    if (P_SCHED_EN) begin : p05
      reg [31:0] v;
      //lane sanity on ordinary FIR registers
      a_wr32(FB + 32'h00C, 32'd123);
      a_rd32(FB + 32'h00C, v);
      $display("  P05 lane3 BLEN readback=%0d (expect 123)", v);
      if (v !== 32'd123) begin errs = errs + 1; $display("  [P05 FAIL] lane3 read"); end
      //unique pattern per scheduler register: proves 0x300 window decode
      a_wr32(FB + 32'h308, 32'h1111_1111);
      a_wr32(FB + 32'h30C, 32'h2222_2222);
      a_wr32(FB + 32'h310, 32'h3333_3333);
      a_wr32(FB + 32'h314, 32'd44);
      a_wr32(FB + 32'h318, 32'd55);
      a_rd32(FB + 32'h308, v); if (v !== 32'h1111_1111) begin errs=errs+1; $display("  [P05 FAIL] rb 308=%h", v); end
      a_rd32(FB + 32'h30C, v); if (v !== 32'h2222_2222) begin errs=errs+1; $display("  [P05 FAIL] rb 30C=%h", v); end
      a_rd32(FB + 32'h310, v); if (v !== 32'h3333_3333) begin errs=errs+1; $display("  [P05 FAIL] rb 310=%h", v); end
      a_rd32(FB + 32'h314, v); if (v !== 32'd44)       begin errs=errs+1; $display("  [P05 FAIL] rb 314=%0d", v); end
      a_rd32(FB + 32'h318, v); if (v !== 32'd55)       begin errs=errs+1; $display("  [P05 FAIL] rb 318=%0d", v); end
      $display("  P05 scheduler register window: readback all match");
      //bad config: NBLK=0 must set err with code 0x01 and never start a transfer
      a_wr32(FB + 32'h318, 32'd0);
      a_wr32(FB + 32'h314, 32'd16);
      a_wr32(FB + 32'h304, 32'h6);
      a_wr32(FB + 32'h300, 32'h1);
      i = 0;
      v = 0;
      while ((i < 100) && !v[2]) begin
        a_rd32(FB + 32'h304, v);
        i = i + 1;
      end
      $display("  P05 bad-config STATUS=%h (expect err + code 0x01)", v);
      if (!v[2] || (((v >> 16) & 32'hFF) !== 32'h01)) begin
        errs = errs + 1; $display("  [P05 FAIL] bad-config error path");
      end
      a_wr32(FB + 32'h304, 32'h6);
    end
    // P02: interrupt actual quad-core computation, flush and run a fresh block.
    begin : reset_compute
      reg [31:0] status;
      reg [8:0] saved_idx;
      a_wr32(FB + 32'h00c, 256);
      a_wr32(FB + 32'h004, 2);
      a_wr32(FB, 1);
      i=0;
      while (dut.f_state != 3 && i<128) begin @(negedge clk); i=i+1; end
      if (dut.f_state != 3 || !dut.busy_r) $fatal(1,"FIR reset stimulus missed RUN");
      i=0;
      while (dut.out_idx==0 && i<128) begin @(negedge clk);i=i+1;end
      if (dut.out_idx==0 || !dut.busy_r) $fatal(1,"FIR reset stimulus missed active output");
      saved_idx=dut.out_idx;
      #3; reset_n=0;
      #1;
      if (dut.out_idx !== saved_idx) $fatal(1,"FIR BRAM index changed asynchronously");
      repeat (4) @(negedge clk);
      reset_n=1;
      a_rd32(FB+4,status);
      if (status[1:0] !== 0) $fatal(1,"FIR stale busy/done after reset");
      for (i=0;i<41;i=i+1) a_wr32(FB+32'h100+i*4,1);
      a_wr32(FB+32'h00c,N);
      b_wr_burst(FB+32'h400,NENT,64'h1,64'h0,64'h0,64'h0);
      check_done_commit=1;
      a_wr32(FB,1);
      i=0;status=0;
      while (i<2000 && !status[1]) begin a_rd32(FB+4,status);i=i+1;end
      if (!status[1]) $fatal(1,"FIR restart timeout");
      b_rd_burst_chk(FB+32'h800,NENT,
        128'h0001_0001_0001_0001_0001_0001_0001_0001,128'h0001_0001_0001_0001_0001_0001_0001_0001,
        128'h0001_0001_0001_0001_0001_0001_0001_0001,128'h0001_0001_0001_0001_0001_0001_0001_0001);
      $display("FIR COMPUTE RESET RECOVERY PASS");
    end
    // P00c: full N=256 independent and CONT blocks, with zero golden output.
    check_done_commit=0;
    a_wr32(FB+32'h00c,256);
    b_wr_burst(FB+32'h400,32,0,0,0,0);
    for (i=0;i<2;i=i+1) begin
      a_wr32(FB+4,2);
      a_wr32(FB,i==0 ? 1 : 3);
      st2=0;
      while (!st2[1]) a_rd32(FB+4,st2);
      b_rd_burst_chk(FB+32'h800,32,0,0,0,0);
    end
    // Full independent coefficient bank, including h[81] (no mirroring).
    // This bench uses integer scaling, so an impulse of 1 returns h[n].
    begin : general_bank
      reg [31:0] val, word_out;
      integer sample_index, wanted;
      for(i=0;i<82;i=i+1) begin
        a_wr32(FB+32'hc00+i*4,i+1);
        a_rd32(FB+32'hc00+i*4,val);
        if(val!==i+1) $fatal(1,"Independent coefficient readback i=%0d",i);
      end
      b_wr_burst(FB+32'h400,32,128'h1,0,0,0);
      a_wr32(FB+4,2); a_wr32(FB,32'h25); // START|PACK|GENERAL
      i=0;val=0;
      while(!val[1] && i<2000) begin a_rd32(FB+4,val);i=i+1;end
      if(!val[1]) $fatal(1,"General mode completion timeout");
      for(sample_index=0;sample_index<256;sample_index=sample_index+1) begin
        a_rd32(FB+32'h800+(sample_index/2)*4,word_out);
        wanted=(sample_index<82)?sample_index+1:0;
        if(((word_out >> ((sample_index%2)*16)) & 65535)!==wanted)
          $fatal(1,"General coefficient impulse i=%0d word=%h wanted=%0d",sample_index,word_out,wanted);
      end
      a_rd32(FB,val);
      if(!val[5]) $fatal(1,"General mode readback missing");
      // Switching mode alone must dirty the bank and force a fresh load.
      a_wr32(FB,4); a_rd32(FB+32'h14,val);
      if(val!==1) $fatal(1,"Mode switch did not invalidate coefficient commit");
      $display("GENERAL MMIO/DMA 82 INDEPENDENT COEFFICIENTS PASS");
    end
    if (errs == 0) $display("==== FIR128+DMA TB ALL PASS ====");
    else           $display("==== FIR128+DMA TB FAIL, errs=%0d ====", errs);
    $finish;
  end

  initial begin #1_000_000; $fatal(1, "FIR128 TIMEOUT"); end
endmodule

//P05 debug: same TB with the block scheduler instantiated (idle, sc_* unconnected)
module tb_fir128_sched;
  tb_fir128_dma #(.P_SCHED_EN(1)) test();
endmodule
