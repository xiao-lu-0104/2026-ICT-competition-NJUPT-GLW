`timescale 1ns/1ps

module tb_m0_sram;

  reg clk;
  reg reset_n;

  initial begin
    clk = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  always #10 clk = ~clk;

  //ahb side
  wire [31:0]haddr;
  wire [1:0]htrans;
  wire [2:0]hsize;
  wire hwrite;
  wire [31:0]hwdata;
  wire [31:0]hrdata;
  wire hready;
  wire hresp;
  wire lockup;

  //bridge master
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

  //crossbar m0 (sram)
  wire [31:0]m0_awaddr, m0_wdata, m0_araddr, m0_rdata;
  wire [7:0]m0_awlen, m0_arlen;
  wire [2:0]m0_awsize, m0_arsize;
  wire [1:0]m0_awburst, m0_arburst, m0_bresp, m0_rresp;
  wire [3:0]m0_wstrb;
  wire m0_awid, m0_awvalid, m0_awready, m0_wlast, m0_wvalid, m0_wready;
  wire m0_bid, m0_bvalid, m0_bready;
  wire m0_arid, m0_arvalid, m0_arready;
  wire m0_rid, m0_rlast, m0_rvalid, m0_rready;

  m0_wrap m0_wrap_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .hrdata(hrdata),
    .hready(hready),
    .hresp(hresp),
    .haddr(haddr),
    .htrans(htrans),
    .hsize(hsize),
    .hburst(),
    .hprot(),
    .hwrite(hwrite),
    .hwdata(hwdata),
    .hmastlock(),
    .irq(32'h0),
    .lockup(lockup)
  );

  ahb2axi #(
    .P_IDW(1)
  ) ahb2axi_inst0 (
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

  axi_crossbar #(
    .P_IDW(1)
  ) axi_crossbar_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s0_awid(awid),
    .s0_awaddr(awaddr),
    .s0_awlen(awlen),
    .s0_awsize(awsize),
    .s0_awburst(awburst),
    .s0_awvalid(awvalid),
    .s0_awready(awready),
    .s0_wdata(wdata),
    .s0_wstrb(wstrb),
    .s0_wlast(wlast),
    .s0_wvalid(wvalid),
    .s0_wready(wready),
    .s0_bid(bid),
    .s0_bresp(bresp),
    .s0_bvalid(bvalid),
    .s0_bready(bready),
    .s0_arid(arid),
    .s0_araddr(araddr),
    .s0_arlen(arlen),
    .s0_arsize(arsize),
    .s0_arburst(arburst),
    .s0_arvalid(arvalid),
    .s0_arready(arready),
    .s0_rid(rid),
    .s0_rdata(rdata),
    .s0_rresp(rresp),
    .s0_rlast(rlast),
    .s0_rvalid(rvalid),
    .s0_rready(rready),
    .s1_awid(1'b0),
    .s1_awaddr(32'h0),
    .s1_awlen(8'h0),
    .s1_awsize(3'h0),
    .s1_awburst(2'h0),
    .s1_awvalid(1'b0),
    .s1_wdata(32'h0),
    .s1_wstrb(4'h0),
    .s1_wlast(1'b0),
    .s1_wvalid(1'b0),
    .s1_bready(1'b0),
    .s1_arid(1'b0),
    .s1_araddr(32'h0),
    .s1_arlen(8'h0),
    .s1_arsize(3'h0),
    .s1_arburst(2'h0),
    .s1_arvalid(1'b0),
    .s1_rready(1'b0),
    .m0_awid(m0_awid),
    .m0_awaddr(m0_awaddr),
    .m0_awlen(m0_awlen),
    .m0_awsize(m0_awsize),
    .m0_awburst(m0_awburst),
    .m0_awvalid(m0_awvalid),
    .m0_awready(m0_awready),
    .m0_wdata(m0_wdata),
    .m0_wstrb(m0_wstrb),
    .m0_wlast(m0_wlast),
    .m0_wvalid(m0_wvalid),
    .m0_wready(m0_wready),
    .m0_bid(m0_bid),
    .m0_bresp(m0_bresp),
    .m0_bvalid(m0_bvalid),
    .m0_bready(m0_bready),
    .m0_arid(m0_arid),
    .m0_araddr(m0_araddr),
    .m0_arlen(m0_arlen),
    .m0_arsize(m0_arsize),
    .m0_arburst(m0_arburst),
    .m0_arvalid(m0_arvalid),
    .m0_arready(m0_arready),
    .m0_rid(m0_rid),
    .m0_rdata(m0_rdata),
    .m0_rresp(m0_rresp),
    .m0_rlast(m0_rlast),
    .m0_rvalid(m0_rvalid),
    .m0_rready(m0_rready),
    .m1_awready(1'b0),
    .m1_wready(1'b0),
    .m1_bid(1'b0),
    .m1_bresp(2'h0),
    .m1_bvalid(1'b0),
    .m1_arready(1'b0),
    .m1_rid(1'b0),
    .m1_rdata(32'h0),
    .m1_rresp(2'h0),
    .m1_rlast(1'b0),
    .m1_rvalid(1'b0),
    .m2_awready(1'b0),
    .m2_wready(1'b0),
    .m2_bid(1'b0),
    .m2_bresp(2'h0),
    .m2_bvalid(1'b0),
    .m2_arready(1'b0),
    .m2_rid(1'b0),
    .m2_rdata(32'h0),
    .m2_rresp(2'h0),
    .m2_rlast(1'b0),
    .m2_rvalid(1'b0),
    .m3_awready(1'b0),
    .m3_wready(1'b0),
    .m3_bid(1'b0),
    .m3_bresp(2'h0),
    .m3_bvalid(1'b0),
    .m3_arready(1'b0),
    .m3_rid(1'b0),
    .m3_rdata(32'h0),
    .m3_rresp(2'h0),
    .m3_rlast(1'b0),
    .m3_rvalid(1'b0)
  );

  axi_sram_ctrl #(
    .P_IDW(1),
    .P_SIZE(16384)
  ) axi_sram_ctrl_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m0_awid),
    .s_awaddr(m0_awaddr),
    .s_awlen(m0_awlen),
    .s_awsize(m0_awsize),
    .s_awburst(m0_awburst),
    .s_awvalid(m0_awvalid),
    .s_awready(m0_awready),
    .s_wdata(m0_wdata),
    .s_wstrb(m0_wstrb),
    .s_wlast(m0_wlast),
    .s_wvalid(m0_wvalid),
    .s_wready(m0_wready),
    .s_bid(m0_bid),
    .s_bresp(m0_bresp),
    .s_bvalid(m0_bvalid),
    .s_bready(m0_bready),
    .s_arid(m0_arid),
    .s_araddr(m0_araddr),
    .s_arlen(m0_arlen),
    .s_arsize(m0_arsize),
    .s_arburst(m0_arburst),
    .s_arvalid(m0_arvalid),
    .s_arready(m0_arready),
    .s_rid(m0_rid),
    .s_rdata(m0_rdata),
    .s_rresp(m0_rresp),
    .s_rlast(m0_rlast),
    .s_rvalid(m0_rvalid),
    .s_rready(m0_rready)
  );

  reg [31:0]mon_addr;
  reg mon_we;
  reg [7:0]ch;
  integer i;

  //firmware preload
  initial begin
    $display("==== M0 SRAM TB START ====");
    #1;
    //bram power-up value is 0 on xilinx fpga
    for (i = 0; i < 16384; i = i + 1)
      axi_sram_ctrl_inst0.mem[i] = 32'h0;
    $readmemh("E:/ICT/src/firmware/fw.mem", axi_sram_ctrl_inst0.mem);
    $display("mem[0]=%h (expect 00010000)  mem[1]=%h (expect 00000009)",
             axi_sram_ctrl_inst0.mem[0], axi_sram_ctrl_inst0.mem[1]);
  end

  //pseudo printf monitor
  always @(posedge clk) begin
    if (mon_we && (mon_addr[31:12] == 20'h00002)) begin
      ch = hwdata[8*mon_addr[1:0] +: 8];
      if (ch == 8'h0) begin
        repeat (32) @(posedge clk);
        if (axi_sram_ctrl_inst0.mem[2048] === 32'h6C6C6548 && axi_sram_ctrl_inst0.mem[2049] === 32'h0000006F) begin
          $display("");
          $display("RAM@0x2000 PASS: stored into true SRAM through bridge + crossbar + sram_ctrl");
          $display("==== M0 SRAM ALL PASS ====");
        end
        else begin
          $display("");
          $display("RAM@0x2000 FAIL: mem[2048]=%h mem[2049]=%h",
                   axi_sram_ctrl_inst0.mem[2048], axi_sram_ctrl_inst0.mem[2049]);
          $display("==== M0 SRAM FAIL ====");
        end
        $finish;
      end
      else
        $write("%c", ch);
    end
  end

  always @(posedge clk) begin
    mon_addr <= haddr;
    mon_we <= hready & htrans[1] & hwrite;
  end

  //lockup trap
  always @(posedge clk)
    if (lockup) begin
      $display("");
      $display("==== M0 SRAM LOCKUP ====");
      $finish;
    end

  //watchdog
  initial begin
    #200_000;
    $display("");
    $display("==== M0 SRAM TIMEOUT ====");
    $finish;
  end

endmodule
