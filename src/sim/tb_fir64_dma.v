`timescale 1ns/1ps
//tb_fir64_dma: the firmware's run_one() path in isolation, 64-bit data plane:
//  A = CPU-side 32b single beats  -> axi_merge64 port A (coeffs/ctl/status)
//  B = DMA-style 64b bursts       -> axi_merge64 port B (IN payload / OUT results)
//  S = fir_wrap (P_FIR_SPC=4, P_DW=64)
//Checks the exact system wiring suspects: burst writes into the FIR IN window,
//burst reads of the OUT window, and A/B interleaving while the engine runs.

module tb_fir64_dma;

  localparam [31:0] FB = 32'h4000_0000;
  localparam integer N  = 16;                  //samples (4 entries)
  localparam integer NENT = (N + 3) / 4;

  reg clk, reset_n;
  integer errs;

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
  reg  [63:0] b_wdata; reg [7:0] b_wstrb; reg b_wlast, b_wvalid; wire b_wready;
  wire [0:0] b_bid; wire [1:0] b_bresp; wire b_bvalid; reg b_bready;
  reg  [0:0]  b_arid;  reg [31:0] b_araddr; reg [7:0] b_arlen; reg [2:0] b_arsize; reg [1:0] b_arburst;
  reg  b_arvalid; wire b_arready;
  wire [0:0] b_rid; wire [63:0] b_rdata; wire [1:0] b_rresp; wire b_rlast, b_rvalid; reg b_rready;

  //S: to FIR
  wire [0:0]  s_awid;  wire [31:0] s_awaddr; wire [7:0] s_awlen; wire [2:0] s_awsize; wire [1:0] s_awburst;
  wire s_awvalid, s_awready;
  wire [63:0] s_wdata; wire [7:0] s_wstrb; wire s_wlast, s_wvalid, s_wready;
  wire [0:0] s_bid; wire [1:0] s_bresp; wire s_bvalid, s_bready;
  wire [0:0]  s_arid;  wire [31:0] s_araddr; wire [7:0] s_arlen; wire [2:0] s_arsize; wire [1:0] s_arburst;
  wire s_arvalid, s_arready;
  wire [0:0] s_rid; wire [63:0] s_rdata; wire [1:0] s_rresp; wire s_rlast, s_rvalid, s_rready;

  axi_merge64 #(.P_IDW(1)) merge (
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
    .P_DW(64),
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
    input [63:0] d0; input [63:0] d1; input [63:0] d2; input [63:0] d3;
    begin
      @(negedge clk);
      b_awvalid = 1; b_awaddr = base; b_awid = 0; b_awlen = n - 1; b_awsize = 3'b011; b_awburst = 2'b01;
      b_wvalid = 0;
      while (!(b_awvalid && b_awready)) @(posedge clk);
      @(negedge clk); b_awvalid = 0;
      for (k = 0; k < n; k = k + 1) begin
        b_wvalid = 1;
        b_wdata = (k == 0) ? d0 : (k == 1) ? d1 : (k == 2) ? d2 : d3;
        b_wstrb = 8'hFF; b_wlast = (k == n - 1);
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
    input [63:0] d0; input [63:0] d1; input [63:0] d2; input [63:0] d3;
    reg [63:0] exp;
    begin
      @(negedge clk);
      b_arvalid = 1; b_araddr = base; b_arid = 0; b_arlen = n - 1; b_arsize = 3'b011; b_arburst = 2'b01;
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
    b_awvalid = 0; b_awaddr = 0; b_awid = 0; b_awlen = 0; b_awsize = 3'b011; b_awburst = 2'b01;
    b_wvalid = 0; b_wdata = 0; b_wstrb = 8'hFF; b_wlast = 1; b_bready = 0;
    b_arvalid = 0; b_araddr = 0; b_arid = 0; b_arlen = 0; b_arsize = 3'b011; b_arburst = 2'b01; b_rready = 0;
    errs = 0;
    #150;

    $display("==== FIR64+DMA TB START ====");

    //coeffs all 1; block len N
    for (i = 0; i < 41; i = i + 1)
      a_wr32(FB + 32'h100 + i * 4, 32'h1);
    a_wr32(FB + 32'h00C, N);                       //BLEN

    //DMA-style burst into IN window: impulse x[0]=1 in entry 0
    b_wr_burst(FB + 32'h400, NENT, 64'h0000_0000_0000_0001, 64'h0, 64'h0, 64'h0);

    //start via A and poll while the engine runs
    a_wr32(FB, 32'h1);                             //START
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
                   64'h0001_0001_0001_0001, 64'h0001_0001_0001_0001,
                   64'h0001_0001_0001_0001, 64'h0001_0001_0001_0001);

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
             dut.in_buf[0], dut.f_state, dut.busy_r, dut.done_r);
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
               dut.f_state, dut.busy_r, dut.done_r, dut.out_buf[0]);
    end
    //CONT keeps history: with N=16 the impulse x[0]=1 from block1 is still
    //inside the 82-tap window, so every block2 output is 1 (same as block1)
    b_rd_burst_chk(FB + 32'h800, NENT,
                   64'h0001_0001_0001_0001, 64'h0001_0001_0001_0001,
                   64'h0001_0001_0001_0001, 64'h0001_0001_0001_0001);

    if (errs == 0) $display("==== FIR64+DMA TB ALL PASS ====");
    else           $display("==== FIR64+DMA TB FAIL, errs=%0d ====", errs);
    $finish;
  end

endmodule
