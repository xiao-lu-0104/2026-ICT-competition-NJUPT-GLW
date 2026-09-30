`timescale 1ns/1ps

//CTRL[1] continuous-mode chain test
//the 256-sample golden stream fed as 64+64+128 blocks with CONT must match
//the single-block 256 reference and the golden expect vector bit for bit
//also reports per-block cycle counts: fast path should save reset+reload+commit
module tb_fir_cont;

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

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
    .P_INPUT_SAMPLE_RATE_HZ(50_000_000),
    .P_DATA_FRAC_BITS(15),
    .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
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

  reg signed [15:0] coeff [0:40];
  reg signed [15:0] vin [0:255];
  reg signed [15:0] vexp [0:255];

  //cycle stamps: start = W beat to CTRL with bit0, done = o_done pulse
  integer cyc;
  integer t_st;
  integer t_dn;

  initial begin
    cyc = 0;
    t_st = 0;
    t_dn = 0;
  end

  always @(posedge clk) begin
    cyc = cyc + 1;
    if (c_wvalid && c_wready && (c_awaddr[11:0] == 12'h0) && c_wdata[0]) t_st = cyc;
    if (o_done) t_dn = cyc;
  end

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

  integer i;
  reg [31:0]rd;

  task load_coeff;
    begin
      for (i = 0; i < 41; i = i + 1)
        axi_wr(FB + 32'h100 + i * 4, coeff[i]);
    end
  endtask

  task load_in;
    input integer base;
    input integer n;
    begin
      for (i = 0; i < n; i = i + 1)
        axi_wr(FB + 32'h400 + i * 4, vin[base + i]);
    end
  endtask

  task check_out;
    input integer base;
    input integer n;
    begin
      for (i = 0; i < n; i = i + 1) begin
        axi_rd(FB + 32'h800 + i * 4, rd);
        if (rd[15:0] !== vexp[base + i][15:0]) begin
          errs = errs + 1;
          if (errs <= 20)
            $display("[MISMATCH] out[%0d]=%0d exp=%0d",
                     base + i, $signed(rd[15:0]), $signed(vexp[base + i]));
        end
      end
    end
  endtask

  task clr_done;
    begin
      axi_wr(FB + 32'h004, 32'h2);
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
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $readmemh("E:/ICT/src/sim/vec_fir/coeff.hex", coeff);
    $readmemh("E:/ICT/src/sim/vec_fir/input.hex", vin);
    $readmemh("E:/ICT/src/sim/vec_fir/expect.hex", vexp);

    $display("==== FIR CONT TB START ====");

    //phase A: single 256 block, CONT=0, full init path, vs golden
    load_coeff;
    load_in(0, 256);
    axi_wr(FB + 32'h00C, 256);
    axi_wr(FB, 32'h1);
    wait (o_done);
    @(posedge clk);
    @(posedge clk);
    $display("[REF]   single 256 full-init cycles=%0d", t_dn - t_st);
    clr_done;
    check_out(0, 256);

    //phase B: reset, then CONT chain 64+64+128 vs golden
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    load_coeff;
    axi_wr(FB, 32'h2);
    axi_rd(FB, rd);
    if (rd[1] !== 1'b1) begin
      errs = errs + 1;
      $display("[FAIL] CTRL cont bit readback=%h", rd);
    end

    //block 1: samples 0..63, cont set but init_done=0 -> full init
    load_in(0, 64);
    axi_wr(FB + 32'h00C, 64);
    axi_wr(FB, 32'h3);
    wait (o_done);
    @(posedge clk);
    @(posedge clk);
    $display("[CONT1] 64  full-init cycles=%0d", t_dn - t_st);
    clr_done;
    check_out(0, 64);

    //block 2: samples 64..127, fast path keeps history and coefficients
    load_in(64, 64);
    axi_wr(FB + 32'h00C, 64);
    axi_wr(FB, 32'h3);
    wait (o_done);
    @(posedge clk);
    @(posedge clk);
    $display("[CONT2] 64  fast-path cycles=%0d", t_dn - t_st);
    clr_done;
    check_out(64, 64);

    //block 3: samples 128..255, fast path
    load_in(128, 128);
    axi_wr(FB + 32'h00C, 128);
    axi_wr(FB, 32'h3);
    wait (o_done);
    @(posedge clk);
    @(posedge clk);
    $display("[CONT3] 128 fast-path cycles=%0d", t_dn - t_st);
    clr_done;
    check_out(128, 128);

    if (errs == 0) $display("==== FIR CONT ALL PASS ====");
    else $display("==== FIR CONT FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #5_000_000;
    $display("==== FIR CONT WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
