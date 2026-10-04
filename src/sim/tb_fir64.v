`timescale 1ns/1ps
//tb_fir64: fir_wrap with P_DW=64 + P_FIR_SPC=4 (64-bit data plane slave).
//Native 64-bit beats: one 64-bit write fills a 4-sample entry; full-word reads
//return all four results (byte lanes absolute). Register (narrow) accesses use
//4-byte AXI transfers with the datum in the lane selected by addr[2], which is
//the canonical 64-bit-slave behavior behind a 32b->64b upsizing bridge.
//Checks mirror tb_fir_wrap_quad: impulse response vs convolution reference,
//then a CONT block on zero payload (must fold to zero output).

module tb_fir64;

  localparam integer NB = 256;                 //samples (same N=256 as tb_perf P2)
  localparam integer NENT = (NB + 3) / 4;      //64 entries of 4 samples
  localparam [31:0]FB = 32'h4000_0000;

  reg clk;
  reg reset_n;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  reg c_awvalid;
  wire c_awready;
  reg [31:0]c_awaddr;
  reg c_awid;
  reg [7:0]c_awlen;
  reg [2:0]c_awsize;
  reg [1:0]c_awburst;
  reg [63:0]c_wdata;
  reg [7:0]c_wstrb;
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
  wire [63:0]c_rdata;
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
    .P_DW(64),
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

  //block cycle counters: armed before the CTRL write, frozen at o_done
  integer cyc_ctr;
  integer cyc_ctr2;
  reg     timing;
  reg     timing2;
  always @(posedge clk) begin
    if (timing) begin
      if (o_done) begin
        timing = 1'b0;
        $display("[perf] fir64 block1 N=%0d: %0d cycles (%.2f samples/cycle)",
                 NB, cyc_ctr, NB * 1.0 / cyc_ctr);
      end else cyc_ctr = cyc_ctr + 1;
    end
    if (timing2) begin
      if (o_done) begin
        timing2 = 1'b0;
        $display("[perf] fir64 block2 CONT N=%0d: %0d cycles (%.2f samples/cycle)",
                 NB, cyc_ctr2, NB * 1.0 / cyc_ctr2);
      end else cyc_ctr2 = cyc_ctr2 + 1;
    end
  end

  //---- BFM: 64-bit full-word access ----
  task axi_wr64;
    input [31:0]a;
    input [63:0]d;
    begin
      @(negedge clk);
      c_awvalid = 1;
      c_awaddr = a;
      c_awid = c_id;
      c_awlen = 8'd0;
      c_awsize = 3'b011;
      c_awburst = 2'b01;
      c_wvalid = 1;
      c_wdata = d;
      c_wstrb = 8'hFF;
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

  //4-byte transfer on the 64-bit port: datum placed in the half selected by a[2]
  task axi_wr32;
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
      c_wdata = a[2] ? {d, 32'h0} : {32'h0, d};
      c_wstrb = a[2] ? 8'hF0 : 8'h0F;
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

  task axi_rd64;
    input [31:0]a;
    output [63:0]d;
    begin
      @(negedge clk);
      c_arvalid = 1;
      c_araddr = a;
      c_arid = c_id;
      c_arlen = 8'd0;
      c_arsize = 3'b011;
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

  //4-byte read on the 64-bit port: result taken from the half selected by a[2]
  task axi_rd32;
    input [31:0]a;
    output [31:0]d;
    reg [63:0]w;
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
      w = c_rdata;
      d = a[2] ? w[63:32] : w[31:0];
      @(posedge clk);
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  integer i, j, k;
  integer expected;
  reg [31:0]rd;
  reg [63:0]rd64;

  //impulse stimulus x[0]=1 and a fully general convolution reference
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
            hd = 1;                             //all-ones coefficients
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
    c_awsize = 3'b011;
    c_awburst = 2'b01;
    c_wvalid = 0;
    c_wdata = 0;
    c_wstrb = 8'hFF;
    c_wlast = 1'b1;
    c_bready = 0;
    c_arvalid = 0;
    c_araddr = 0;
    c_arid = 0;
    c_arlen = 0;
    c_arsize = 3'b011;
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

    $display("==== FIR WRAP 64 TB START ====");

    build_reference;

    //TAP_NUM
    axi_rd32(FB + 32'h008, rd);
    if (rd !== 82) begin
      errs = errs + 1;
      $display("  [FAIL] TAP_NUM=%h", rd);
    end

    //block len
    axi_wr32(FB + 32'h00C, NB);

    //41 coefficients all equal 1
    for (i = 0; i < 41; i = i + 1)
      axi_wr32(FB + 32'h100 + i * 4, 32'h1);

    //pulse stimulus: all-zero entries, then x[0]=1 via a narrow low-lane write
    for (j = 0; j < NENT; j = j + 1)
      axi_wr64(FB + 32'h400 + j * 8, 64'h0);
    axi_wr32(FB + 32'h400, 32'h0000_0001);   //x[0] = 1

    //debug: full-word readback of the first entries before start
    for (j = 0; j < 3; j = j + 1) begin
      axi_rd64(FB + 32'h400 + j * 8, rd64);
      $display("  [dbg] ent %0d = %h", j, rd64);
    end
    //lane sanity: narrow reads of entry0 low/high halves
    axi_rd32(FB + 32'h400, rd);
    if (rd !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ent0 low lane = %h", rd);
    end
    axi_rd32(FB + 32'h404, rd);
    if (rd !== 32'h0) begin
      errs = errs + 1;
      $display("  [FAIL] ent0 high lane = %h", rd);
    end

    //start
    cyc_ctr = 0;
    timing  = 1'b1;
    axi_wr32(FB, 32'h1);

    //poll done
    i = 0;
    rd = 32'h0;
    while ((i < 2000) && !rd[1]) begin
      axi_rd32(FB + 32'h004, rd);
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
    axi_rd32(FB + 32'h004, rd);
    if (rd[0]) begin
      errs = errs + 1;
      $display("  [FAIL] busy still high");
    end

    //outputs vs convolution reference (one full 64-bit word = 4 samples)
    for (k = 0; k < NENT; k = k + 1) begin
      axi_rd64(FB + 32'h800 + k * 8, rd64);
      for (j = 0; j < 4; j = j + 1) begin
        expected = yref[4 * k + j] & 32'hFFFF;
        if (rd64[16 * j +: 16] !== expected[15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] y[%0d]=%0d expect %0d", 4 * k + j, rd64[16 * j +: 16], expected);
        end
      end
    end
    //narrow high-lane read of word0 (y[2],y[3]) to exercise the lane path
    axi_rd32(FB + 32'h804, rd64[31:0]);
    if (rd64[31:0] !== {yref[3][15:0], yref[2][15:0]}) begin
      errs = errs + 1;
      $display("  [MISMATCH] word0 high lane = %h expect %h", rd64[31:0], {yref[3][15:0], yref[2][15:0]});
    end

    //block 2: CONT chained block, all-zero payload -> all-zero outputs
    for (j = 0; j < NENT; j = j + 1)
      axi_wr64(FB + 32'h400 + j * 8, 64'h0);
    cyc_ctr2 = 0;
    timing2  = 1'b1;
    axi_wr32(FB, 32'h3);                  //START | CONT (no reload/reset)
    i = 0;
    rd = 32'h0;
    while ((i < 2000) && !rd[1]) begin
      axi_rd32(FB + 32'h004, rd);
      i = i + 1;
    end
    if (!rd[1]) begin
      errs = errs + 1;
      $display("  [FAIL] block2 done timeout STATUS=%h", rd);
    end
    for (k = 0; k < NENT; k = k + 1) begin
      axi_rd64(FB + 32'h800 + k * 8, rd64);
      if (rd64 !== 64'h0) begin
        errs = errs + 1;
        if (errs <= 10)
          $display("  [MISMATCH2] word%0d = %h expect 0", k, rd64);
      end
    end

    if (errs == 0) $display("==== FIR WRAP 64 ALL PASS (2 blocks) ====");
    else           $display("==== FIR WRAP 64 FAIL, errs=%0d ====", errs);
    $finish;
  end

endmodule
