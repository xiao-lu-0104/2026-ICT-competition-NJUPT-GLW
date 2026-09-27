`timescale 1ns/1ps

module tb_m0_axi;

  reg clk;
  reg reset_n;

  initial clk = 0;
  always #10 clk = ~clk;

  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  wire [31:0]haddr;
  wire [1:0]htrans;
  wire [2:0]hsize;
  wire hwrite;
  wire [31:0]hwdata;
  wire [31:0]hrdata;
  wire hready;
  wire hresp;
  wire lockup;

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

  m0_wrap m0_wrap_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hready(hready),
    .hresp(hresp),
    .hburst(),
    .hprot(),
    .hmastlock(),
    .irq(32'h0),
    .lockup(lockup)
  );

  ahb2axi #(.IDW(1)) ahb2axi_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hrdata(hrdata),
    .hreadyout(hready),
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

  reg [31:0]mon_addr;
  reg mon_we;
  reg [7:0]ch;

  //firmware preload (t=1, beats model t=0 clear)
  initial begin
    #1;
    $readmemh("E:/ICT/src/firmware/fw.mem", axi_ram_inst0.mem);
    $display("mem[0]=%h (expect 00010000)  mem[1]=%h (expect 00000009)",
             axi_ram_inst0.mem[0], axi_ram_inst0.mem[1]);
  end

  //pseudo-printf monitor on AHB side
  always @(posedge clk) begin
    mon_addr <= haddr;
    mon_we <= hready & htrans[1] & hwrite;
  end

  always @(posedge clk)
    if (mon_we && (mon_addr[31:12] == 20'h00002)) begin
      ch = hwdata[8 * mon_addr[1:0] +: 8];
      if (ch == 8'h00) begin
        $display("");
        repeat (8) @(posedge clk);      //wait last store's AXI write
        if (axi_ram_inst0.mem[2048] === 32'h6C6C6548 && axi_ram_inst0.mem[2049] === 32'h0000006F)
          $display("RAM@0x2000 PASS: bytes stored through bridge into AXI RAM");
        else
          $display("RAM@0x2000 FAIL: %h %h", axi_ram_inst0.mem[2048], axi_ram_inst0.mem[2049]);
        $finish;
      end else
        $write("%c", ch);
    end

  //lockup trap
  always @(posedge clk)
    if (lockup) begin
      $display("!! LOCKUP (illegal instruction)");
      $finish;
    end

  //watchdog
  initial begin
    #100_000;
    $display("TIMEOUT");
    $finish;
  end

endmodule
