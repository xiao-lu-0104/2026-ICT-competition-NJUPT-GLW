`timescale 1ns/1ps

module tb_apb;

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

  wire psel;
  wire penable;
  wire pwrite;
  wire [15:0]paddr;
  wire [31:0]pwdata;
  wire [3:0]pstrb;
  wire [31:0]prdata;
  wire pready;
  wire pslverr;

  reg c_id;
  reg [31:0]r_data [0:15];
  reg r_bid;
  reg r_rid;
  reg [1:0]r_bresp;
  reg [1:0]r_rresp;
  integer r_cnt;
  integer done;

  axi2apb #(
    .P_IDW(1)
  ) dut (
    .clk(clk),
    .reset_n(reset_n),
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
    .s_rready(c_rready),
    .psel(psel),
    .penable(penable),
    .pwrite(pwrite),
    .paddr(paddr),
    .pwdata(pwdata),
    .pstrb(pstrb),
    .prdata(prdata),
    .pready(pready),
    .pslverr(pslverr)
  );

  apb_stub stub (
    .clk(clk),
    .reset_n(reset_n),
    .psel(psel),
    .penable(penable),
    .pwrite(pwrite),
    .paddr(paddr),
    .pwdata(pwdata),
    .pstrb(pstrb),
    .prdata(prdata),
    .pready(pready),
    .pslverr(pslverr)
  );

  task axi_wr;
    input [31:0]a;
    input [7:0]len;
    input [31:0]d0;
    input [3:0]st;
    integer i;
    begin
      @(negedge clk);
      c_awid = c_id;
      c_awaddr = a;
      c_awlen = len;
      c_awsize = 3'b010;
      c_awburst = 2'b01;
      c_awvalid = 1;
      @(posedge clk);
      while (!c_awready) @(posedge clk);
      @(negedge clk);
      c_awvalid = 0;
      c_bready = 1;
      for (i = 0; i <= len; i = i + 1) begin
        c_wdata = d0 + i;
        c_wstrb = st;
        c_wlast = (i == len);
        c_wvalid = 1;
        @(posedge clk);
        while (!c_wready) @(posedge clk);
        @(negedge clk);
      end
      c_wvalid = 0;
      @(posedge clk);
      while (!c_bvalid) @(posedge clk);
      r_bid = c_bid;
      r_bresp = c_bresp;
      @(negedge clk);
      c_bready = 0;
    end
  endtask

  task axi_rd;
    input [31:0]a;
    input [7:0]len;
    integer n;
    begin
      @(negedge clk);
      c_arid = c_id;
      c_araddr = a;
      c_arlen = len;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      c_arvalid = 1;
      @(posedge clk);
      while (!c_arready) @(posedge clk);
      @(negedge clk);
      c_arvalid = 0;
      c_rready = 1;
      n = 0;
      done = 0;
      while (!done) begin
        @(posedge clk);
        if (c_rvalid && c_rready) begin
          r_data[n] = c_rdata;
          if (n == 0) r_rid = c_rid;
          r_rresp = c_rresp;
          if (c_rlast) done = 1;
          n = n + 1;
        end
      end
      r_cnt = n;
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  initial begin
    c_awvalid = 0;
    c_awaddr = 0;
    c_awid = 0;
    c_awlen = 0;
    c_awsize = 3'b010;
    c_awburst = 2'b01;
    c_wdata = 0;
    c_wstrb = 4'hF;
    c_wlast = 1'b1;
    c_wvalid = 0;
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

    $display("==== APB TB START ====");

    //case1 single word write/read
    axi_wr(32'h4001_0000, 8'd0, 32'hAABBCCDD, 4'hF);
    if (r_bresp !== 2'b00) begin
      errs = errs + 1;
      $display("  [FAIL] c1 bresp=%b", r_bresp);
    end
    axi_rd(32'h4001_0000, 8'd0);
    if (r_data[0] !== 32'hAABBCCDD) begin
      errs = errs + 1;
      $display("  [FAIL] c1 rd=%h", r_data[0]);
    end

    //case2 byte enables and neighbor
    axi_wr(32'h4001_0004, 8'd0, 32'h55667788, 4'hF);
    axi_wr(32'h4001_0000, 8'd0, 32'hAABBCCDD, 4'hF);
    axi_wr(32'h4001_0000, 8'd0, 32'h00000011, 4'b0001);
    axi_wr(32'h4001_0000, 8'd0, 32'h00330000, 4'b0100);
    axi_wr(32'h4001_0000, 8'd0, 32'h44000000, 4'b1000);
    axi_rd(32'h4001_0000, 8'd0);
    if (r_data[0] !== 32'h4433CC11) begin
      errs = errs + 1;
      $display("  [FAIL] c2 rd=%h", r_data[0]);
    end
    axi_rd(32'h4001_0004, 8'd0);
    if (r_data[0] !== 32'h55667788) begin
      errs = errs + 1;
      $display("  [FAIL] c2 neighbor rd=%h", r_data[0]);
    end

    //case3 apb wait state on word2
    axi_wr(32'h4001_0008, 8'd0, 32'h12345678, 4'hF);
    if (r_bresp !== 2'b00) begin
      errs = errs + 1;
      $display("  [FAIL] c3 bresp=%b", r_bresp);
    end
    axi_rd(32'h4001_0008, 8'd0);
    if (r_data[0] !== 32'h12345678) begin
      errs = errs + 1;
      $display("  [FAIL] c3 rd=%h", r_data[0]);
    end

    //case4 pslverr
    axi_rd(32'h4001_000C, 8'd0);
    if (r_rresp !== 2'b10) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rd resp=%b", r_rresp);
    end
    axi_wr(32'h4001_000C, 8'd0, 32'h11111111, 4'hF);
    if (r_bresp !== 2'b10) begin
      errs = errs + 1;
      $display("  [FAIL] c4 wr resp=%b", r_bresp);
    end

    //case5 unmapped gets decerr
    axi_rd(32'h5000_0000, 8'd0);
    if (r_rresp !== 2'b11) begin
      errs = errs + 1;
      $display("  [FAIL] c5 rd resp=%b", r_rresp);
    end
    axi_wr(32'h5000_0000, 8'd0, 32'hDEADBEEF, 4'hF);
    if (r_bresp !== 2'b11) begin
      errs = errs + 1;
      $display("  [FAIL] c5 wr resp=%b", r_bresp);
    end

    //case6 id echo
    c_id = 1;
    axi_wr(32'h4001_0000, 8'd0, 32'hCAFE0001, 4'hF);
    if (r_bid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c6 bid=%b", r_bid);
    end
    axi_rd(32'h4001_0000, 8'd0);
    if (r_data[0] !== 32'hCAFE0001 || r_rid !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c6 rd=%h rid=%b", r_data[0], r_rid);
    end
    c_id = 0;

    //case7 back to back
    axi_wr(32'h4001_0000, 8'd0, 32'h01020304, 4'hF);
    axi_wr(32'h4001_0004, 8'd0, 32'h05060708, 4'hF);
    axi_rd(32'h4001_0000, 8'd0);
    if (r_data[0] !== 32'h01020304) begin
      errs = errs + 1;
      $display("  [FAIL] c7 rd0=%h", r_data[0]);
    end
    axi_rd(32'h4001_0004, 8'd0);
    if (r_data[0] !== 32'h05060708) begin
      errs = errs + 1;
      $display("  [FAIL] c7 rd1=%h", r_data[0]);
    end

    if (errs == 0) begin
      $display("");
      $display("==== APB ALL PASS ====");
    end else begin
      $display("");
      $display("==== APB FAIL: %0d ====", errs);
    end
    $finish;
  end

  //watchdog
  initial begin
    #100_000;
    $display("");
    $display("==== APB TIMEOUT ====");
    $finish;
  end

endmodule

module apb_stub(
  input   wire        clk,
  input   wire        reset_n,
  input   wire        psel,
  input   wire        penable,
  input   wire        pwrite,
  input   wire [15:0] paddr,
  input   wire [31:0] pwdata,
  input   wire [3:0]  pstrb,
  output  wire [31:0] prdata,
  output  wire        pready,
  output  wire        pslverr
);

  reg [31:0]amem [0:3];
  reg [31:0]prdata_r;
  reg [7:0]wcnt;
  integer i;

  initial begin
    for (i = 0; i < 4; i = i + 1)
      amem[i] = 32'h0;
  end

  wire slow = paddr[3:2] == 2'd2;

  assign pready = wcnt == (slow ? 8'd2 : 8'd0);
  assign pslverr = psel && penable && (paddr[3:2] == 2'd3);
  assign prdata = prdata_r;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n)
      wcnt <= 8'h0;
    else if (psel && penable && !pready)
      wcnt <= wcnt + 8'h1;
    else
      wcnt <= 8'h0;
  end

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n)
      prdata_r <= 32'h0;
    else if (psel)
      prdata_r <= amem[paddr[3:2]];
  end

  always @(posedge clk) begin
    if (psel && penable && pwrite && pready) begin
      if (pstrb[0]) amem[paddr[3:2]][7:0] <= pwdata[7:0];
      if (pstrb[1]) amem[paddr[3:2]][15:8] <= pwdata[15:8];
      if (pstrb[2]) amem[paddr[3:2]][23:16] <= pwdata[23:16];
      if (pstrb[3]) amem[paddr[3:2]][31:24] <= pwdata[31:24];
    end
  end

endmodule
