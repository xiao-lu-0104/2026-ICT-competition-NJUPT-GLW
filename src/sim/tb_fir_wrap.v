`timescale 1ns/1ps

module tb_fir_wrap;

  localparam integer NB = 100;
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
  integer done_cnt;

  fir_wrap #(
    .P_IDW(1),
    .P_TAPS(82),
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
  integer acc;
  integer expected;
  reg [31:0]rd;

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
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $display("==== FIR WRAP TB START ====");

    //TAP_NUM with id=1 to check rid echo
    c_id = 1;
    axi_rd(FB + 32'h008, rd);
    if (c_rid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] rid echo=%b", c_rid);
    end
    if (rd !== 82) begin
      errs = errs + 1;
      $display("  [FAIL] TAP_NUM=%h", rd);
    end
    c_id = 0;

    //block len with id=1 to check bid echo
    c_id = 1;
    axi_wr(FB + 32'h00C, NB);
    if (c_bid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] bid echo=%b", c_bid);
    end
    c_id = 0;

    //41 symmetric coefficients
    for (i = 0; i < 41; i = i + 1)
      axi_wr(FB + 32'h100 + i * 4, i + 1);

    //100 samples all equal 1
    for (i = 0; i < NB; i = i + 1)
      axi_wr(FB + 32'h400 + i * 4, 32'h1);

    //start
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

    //W1C done
    axi_wr(FB + 32'h004, 32'h2);
    axi_rd(FB + 32'h004, rd);
    if (rd[1]) begin
      errs = errs + 1;
      $display("  [FAIL] done not cleared");
    end

    //outputs vs prefix-sum reference
    acc = 0;
    for (i = 0; i < NB; i = i + 1) begin
      if (i <= 81) acc = acc + ((i <= 40) ? (i + 1) : (82 - i));
      expected = acc;
      axi_rd(FB + 32'h800 + i * 4, rd);
      if (rd[15:0] !== expected[15:0]) begin
        errs = errs + 1;
        if (errs <= 10)
          $display("  [MISMATCH] out[%0d]=%0d expect %0d", i, rd[15:0], expected);
      end
    end

    if (errs == 0) $display("==== FIR WRAP ALL PASS ====");
    else $display("==== %0d ERRORS ====", errs);
    $finish;
  end

  initial begin
    #5_000_000;
    $display("==== FIR WRAP WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
