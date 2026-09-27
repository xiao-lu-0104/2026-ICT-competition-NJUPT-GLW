`timescale 1ns/1ps

module tb_bridge;

  reg clk;
  reg reset_n;

  initial clk = 0;
  always #10 clk = ~clk;

  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  integer errs;
  reg [31:0]rd;

  reg [31:0]haddr;
  reg [1:0]htrans;
  reg [2:0]hsize;
  reg hwrite;
  reg [31:0]hwdata;
  wire [31:0]hrdata;
  wire hreadyout;
  wire hresp;

  wire awid;
  wire awready;
  wire [31:0]awaddr;
  wire [7:0]awlen;
  wire [2:0]awsize;
  wire [1:0]awburst;
  wire awvalid;
  wire [31:0]wdata;
  wire [3:0]wstrb;
  wire wlast;
  wire wvalid;
  wire wready;
  wire bid;
  wire [1:0]bresp;
  wire bvalid;
  wire bready;
  wire arid;
  wire arready;
  wire [31:0]araddr;
  wire [7:0]arlen;
  wire [2:0]arsize;
  wire [1:0]arburst;
  wire arvalid;
  wire rid;
  wire [31:0]rdata;
  wire [1:0]rresp;
  wire rlast;
  wire rvalid;
  wire rready;

  ahb2axi #(.IDW(1)) ahb2axi_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hreadyout(hreadyout),
    .hresp(hresp),
    .awready(awready),
    .awid(awid),
    .awaddr(awaddr),
    .awlen(awlen),
    .awsize(awsize),
    .awburst(awburst),
    .awvalid(awvalid),
    .wready(wready),
    .wdata(wdata),
    .wstrb(wstrb),
    .wlast(wlast),
    .wvalid(wvalid),
    .bid(bid),
    .bresp(bresp),
    .bvalid(bvalid),
    .bready(bready),
    .arid(arid),
    .araddr(araddr),
    .arlen(arlen),
    .arsize(arsize),
    .arburst(arburst),
    .arvalid(arvalid),
    .arready(arready),
    .rid(rid),
    .rdata(rdata),
    .rresp(rresp),
    .rlast(rlast),
    .rvalid(rvalid),
    .rready(rready)
  );

  axi_ram axi_ram_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(awid),
    .s_awaddr(awaddr),
    .s_awlen(awlen),
    .s_awsize(awsize),
    .s_awburst(awburst),
    .s_awvalid(awvalid),
    .s_awready(awready),
    .s_wdata(wdata),
    .s_wstrb(wstrb),
    .s_wlast(wlast),
    .s_wvalid(wvalid),
    .s_wready(wready),
    .s_bid(bid),
    .s_bresp(bresp),
    .s_bvalid(bvalid),
    .s_bready(bready),
    .s_arid(arid),
    .s_araddr(araddr),
    .s_arlen(arlen),
    .s_arsize(arsize),
    .s_arburst(arburst),
    .s_arvalid(arvalid),
    .s_arready(arready),
    .s_rid(rid),
    .s_rdata(rdata),
    .s_rresp(rresp),
    .s_rlast(rlast),
    .s_rvalid(rvalid),
    .s_rready(rready)
  );

  //AHB master BFM
  task ahb_wr;
    input [31:0]a;
    input [2:0]sz;
    input [31:0]d;
    begin
      @(negedge clk);
      haddr = a;
      htrans = 2'b10;
      hsize = sz;
      hwrite = 1'b1;
      @(posedge clk);                    //address accepted (idle: hreadyout=1)
      @(negedge clk);
      htrans = 2'b00;
      hwdata = d;                        //data phase
      wait (hreadyout);                  //completion cycle
      if (hresp !== 1'b0) begin
        errs = errs + 1;
        $display("  [FAIL] write hresp=%b", hresp);
      end
      @(posedge clk);
      @(negedge clk);
      htrans = 0;
      hwrite = 0;
      haddr = 0;
      hwdata = 0;
    end
  endtask

  task ahb_rd;
    input [31:0]a;
    input [2:0]sz;
    output [31:0]d;
    begin
      @(negedge clk);
      haddr = a;
      htrans = 2'b10;
      hsize = sz;
      hwrite = 1'b0;
      @(posedge clk);                    //address accepted
      @(negedge clk);
      htrans = 2'b00;                    //single beat: back to IDLE now
      wait (hreadyout);                  //completion cycle
      d = hrdata;
      if (hresp !== 1'b0) begin
        errs = errs + 1;
        $display("  [FAIL] read hresp=%b", hresp);
      end
      @(posedge clk);
      @(negedge clk);
      htrans = 0;
      haddr = 0;
    end
  endtask

  initial begin
    haddr = 0;
    htrans = 0;
    hsize = 3'b010;
    hwrite = 0;
    hwdata = 0;
    errs = 0;
    #150;
    axi_ram_inst0.mem[64] = 32'hCAFEBABE;      //0x100 preload

    $display("==== BRIDGE TB START ====");

    $display("[T0] read preloaded word @0x100");
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'hCAFEBABE) begin
      errs = errs + 1;
      $display("  [FAIL] got %h", rd);
    end

    $display("[T1] word write/read @0x100");
    ahb_wr(32'h0000_0100, 3'b010, 32'hDEADBEEF);
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'hDEADBEEF) begin
      errs = errs + 1;
      $display("  [FAIL] got %h", rd);
    end
    if (axi_ram_inst0.mem[64] !== 32'hDEADBEEF) begin
      errs = errs + 1;
      $display("  [FAIL] mem[0x40]=%h", axi_ram_inst0.mem[64]);
    end

    $display("[T2] byte write @0x101 (lane 1)");
    ahb_wr(32'h0000_0101, 3'b000, 32'h5A5A5A5A);
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'hDEAD5AEF) begin
      errs = errs + 1;
      $display("  [FAIL] got %h (expect DEAD5AEF)", rd);
    end

    $display("[T3] halfword write @0x102 (lanes 2,3)");
    ahb_wr(32'h0000_0102, 3'b001, 32'hBEEFBEEF);
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'hBEEF5AEF) begin
      errs = errs + 1;
      $display("  [FAIL] got %h (expect BEEF5AEF)", rd);
    end

    $display("[T4] byte write @0x103 (lane 3)");
    ahb_wr(32'h0000_0103, 3'b000, 32'h77777777);
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'h77EF5AEF) begin
      errs = errs + 1;
      $display("  [FAIL] got %h (expect 77EF5AEF)", rd);
    end

    $display("[T5] neighbor word @0x108 independent");
    ahb_wr(32'h0000_0108, 3'b010, 32'h0BADF00D);
    ahb_rd(32'h0000_0108, 3'b010, rd);
    if (rd !== 32'h0BADF00D) begin
      errs = errs + 1;
      $display("  [FAIL] got %h", rd);
    end
    ahb_rd(32'h0000_0100, 3'b010, rd);
    if (rd !== 32'h77EF5AEF) begin
      errs = errs + 1;
      $display("  [FAIL] 0x100 changed: %h", rd);
    end

    if (errs == 0) $display("==== BRIDGE ALL PASS ====");
    else $display("==== %0d ERRORS ====", errs);
    $finish;
  end

  initial begin
    #50_000;
    $display("==== BRIDGE WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
