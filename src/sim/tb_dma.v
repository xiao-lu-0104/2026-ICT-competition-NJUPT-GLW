`timescale 1ns/1ps

module tb_dma;

  reg clk;
  reg reset_n;

  initial clk = 0;
  always #10 clk = ~clk;

  initial begin
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  integer i, j, errs, p;
  reg [31:0]stv;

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
  wire [1:0]c_bresp;
  wire c_bvalid;
  reg c_bready;
  reg c_arvalid;
  wire c_arready;
  reg [31:0]c_araddr;
  reg [7:0]c_arlen;
  reg [2:0]c_arsize;
  reg [1:0]c_arburst;
  wire [31:0]c_rdata;
  wire [1:0]c_rresp;
  wire c_rlast;
  wire c_rvalid;
  reg c_rready;

  reg ext_trig;
  wire [5:0]irq;

  wire d_awvalid;
  wire d_awready;
  wire [31:0]d_awaddr;
  wire d_awid;
  wire [7:0]d_awlen;
  wire [2:0]d_awsize;
  wire [1:0]d_awburst;
  wire [31:0]d_wdata;
  wire [3:0]d_wstrb;
  wire d_wlast;
  wire d_wvalid;
  wire d_wready;
  wire [1:0]d_bresp;
  wire d_bvalid;
  wire d_bready;
  wire d_arvalid;
  wire d_arready;
  wire [31:0]d_araddr;
  wire d_arid;
  wire [7:0]d_arlen;
  wire [2:0]d_arsize;
  wire [1:0]d_arburst;
  wire [31:0]d_rdata;
  wire [1:0]d_rresp;
  wire d_rlast;
  wire d_rvalid;
  wire d_rready;

  dma6 dma6_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .ext_trig(ext_trig),
    .irq(irq),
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
    .s_bid(),
    .s_bresp(c_bresp),
    .s_bvalid(c_bvalid),
    .s_bready(c_bready),
    .s_arid(c_awid),
    .s_araddr(c_araddr),
    .s_arlen(c_arlen),
    .s_arsize(c_arsize),
    .s_arburst(c_arburst),
    .s_arvalid(c_arvalid),
    .s_arready(c_arready),
    .s_rid(),
    .s_rdata(c_rdata),
    .s_rresp(c_rresp),
    .s_rlast(c_rlast),
    .s_rvalid(c_rvalid),
    .s_rready(c_rready),
    .m_awid(d_awid),
    .m_awaddr(d_awaddr),
    .m_awlen(d_awlen),
    .m_awsize(d_awsize),
    .m_awburst(d_awburst),
    .m_awvalid(d_awvalid),
    .m_awready(d_awready),
    .m_wdata(d_wdata),
    .m_wstrb(d_wstrb),
    .m_wlast(d_wlast),
    .m_wvalid(d_wvalid),
    .m_wready(d_wready),
    .m_bid(1'b0),
    .m_bresp(d_bresp),
    .m_bvalid(d_bvalid),
    .m_bready(d_bready),
    .m_arid(),
    .m_araddr(d_araddr),
    .m_arlen(d_arlen),
    .m_arsize(d_arsize),
    .m_arburst(d_arburst),
    .m_arvalid(d_arvalid),
    .m_arready(d_arready),
    .m_rid(1'b0),
    .m_rdata(d_rdata),
    .m_rresp(d_rresp),
    .m_rlast(d_rlast),
    .m_rvalid(d_rvalid),
    .m_rready(d_rready)
  );

  axi_ram axi_ram_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(d_awid),
    .s_awaddr(d_awaddr),
    .s_awlen(d_awlen),
    .s_awsize(d_awsize),
    .s_awburst(d_awburst),
    .s_awvalid(d_awvalid),
    .s_awready(d_awready),
    .s_wdata(d_wdata),
    .s_wstrb(d_wstrb),
    .s_wlast(d_wlast),
    .s_wvalid(d_wvalid),
    .s_wready(d_wready),
    .s_bid(),
    .s_bresp(d_bresp),
    .s_bvalid(d_bvalid),
    .s_bready(d_bready),
    .s_arid(d_arid),
    .s_araddr(d_araddr),
    .s_arlen(d_arlen),
    .s_arsize(d_arsize),
    .s_arburst(d_arburst),
    .s_arvalid(d_arvalid),
    .s_arready(d_arready),
    .s_rid(),
    .s_rdata(d_rdata),
    .s_rresp(d_rresp),
    .s_rlast(d_rlast),
    .s_rvalid(d_rvalid),
    .s_rready(d_rready)
  );

  localparam [31:0] DB=32'h4000_1000;
  localparam [31:0] C0=32'h4000_1100;
  localparam [31:0] C1=32'h4000_1120;
  localparam [31:0] C2=32'h4000_1140;
  localparam [31:0] C3=32'h4000_1160;
  localparam [31:0] C4=32'h4000_1180;
  localparam [31:0] C5=32'h4000_11A0;
  localparam [31:0] CTRL_RUN=32'h0000_003B;             //start|inten|burst=8|inc|inc

  //cpu-side AXI master (assumes slave always responds promptly)
  task axi_wr;
    input [31:0]a;
    input [31:0]d;
    begin
      @(negedge clk);
      c_awvalid = 1;
      c_awaddr = a;
      c_awid = 1'b0;
      c_awlen = 8'd0;
      c_awsize = 3'b010;
      c_awburst = 2'b01;
      c_wvalid = 1;
      c_wdata = d;
      c_wstrb = 4'hF;
      c_wlast = 1'b1;
      c_bready = 1;
      @(posedge clk);                    //AW handshake
      @(negedge clk);
      c_awvalid = 0;
      @(posedge clk);                    //W handshake
      @(negedge clk);
      c_wvalid = 0;
      while (!c_bvalid) @(posedge clk);
      @(posedge clk);                    //B handshake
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
      c_arlen = 8'd0;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      c_rready = 1;
      @(posedge clk);                    //AR handshake
      @(negedge clk);
      c_arvalid = 0;
      while (!c_rvalid) @(posedge clk);
      d = c_rdata;
      @(posedge clk);                    //R handshake
      @(negedge clk);
      c_rready = 0;
    end
  endtask

  task wait_done;
    input integer ch;
    input integer maxp;
    reg [31:0]st;
    begin
      p = 0;
      st = 32'h0;
      while (p < maxp) begin
        axi_rd(DB + 32'h100 + ch * 32'h20 + 32'h10, st);
        if (st[0] | st[2]) p = maxp;
        else p = p + 1;
      end
      if (!(st[0] | st[2])) begin
        errs = errs + 1;
        $display("  [TIMEOUT] ch%0d not finished", ch);
      end
    end
  endtask

  task chk_copy;
    input [31:0]sbase;
    input [31:0]dbase;
    input integer n;
    begin
      for (j = 0; j < n; j = j + 1) begin
        if (axi_ram_inst0.mem[(dbase >> 2) + j] !== axi_ram_inst0.mem[(sbase >> 2) + j]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] %h[%0d] = %h, expect %h", dbase, j,
                     axi_ram_inst0.mem[(dbase >> 2) + j], axi_ram_inst0.mem[(sbase >> 2) + j]);
        end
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
    c_arlen = 0;
    c_arsize = 3'b010;
    c_arburst = 2'b01;
    c_rready = 0;
    ext_trig = 0;
    errs = 0;
    #150;
    for (i = 0; i < 16384; i = i + 1) axi_ram_inst0.mem[i] = 32'h1234_0000 + i;   //pattern

    $display("==== DMA6 TB START ====");

    $display("[TEST1] register read (VER)");
    axi_rd(DB, stv);
    if (stv !== 32'h0001_0006) begin
      errs = errs + 1;
      $display("  [FAIL] VER=%h", stv);
    end

    $display("[TEST2] basic copy ch0: 0x400->0x800, 64 words");
    axi_wr(C0 + 32'h00, 32'h0000_0400);
    axi_wr(C0 + 32'h04, 32'h0000_0800);
    axi_wr(C0 + 32'h08, 32'h0000_0100);          //256 bytes
    axi_wr(C0 + 32'h0C, CTRL_RUN);
    wait_done(0, 200);
    axi_rd(C0 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch0 STATUS=%h", stv);
    end
    if (irq[0] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] ch0 irq not high");
    end
    chk_copy(32'h0000_0400, 32'h0000_0800, 64);
    axi_wr(C0 + 32'h10, 32'h1);                  //W1C
    axi_rd(C0 + 32'h10, stv);
    if (stv !== 32'h0) begin
      errs = errs + 1;
      $display("  [FAIL] STATUS after W1C=%h", stv);
    end
    if (irq[0] !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] irq not low after W1C");
    end

    $display("[TEST3] chain: ch0(0x400->0x1000) -> ch1(0x1000->0x1400)");
    axi_wr(C0 + 32'h00, 32'h0000_0400);
    axi_wr(C0 + 32'h04, 32'h0000_1000);
    axi_wr(C0 + 32'h08, 32'h0000_0040);          //64 bytes
    axi_wr(C0 + 32'h14, 32'h0000_0009);          //NEXT_CH: en=1, tgt=1
    axi_wr(C1 + 32'h00, 32'h0000_1000);
    axi_wr(C1 + 32'h04, 32'h0000_1400);
    axi_wr(C1 + 32'h08, 32'h0000_0040);
    axi_wr(C1 + 32'h0C, 32'h0000_003A);          //configure ch1 WITHOUT start bit
    axi_wr(C0 + 32'h0C, CTRL_RUN);               //start ch0 (ch1 chain-triggered)
    wait_done(0, 400);
    wait_done(1, 400);
    axi_rd(C1 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch1 STATUS=%h", stv);
    end
    axi_rd(C0 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch0 STATUS=%h", stv);
    end
    if (irq[1] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] ch1 irq not high");
    end
    chk_copy(32'h0000_0400, 32'h0000_1000, 16);
    chk_copy(32'h0000_1000, 32'h0000_1400, 16);
    axi_wr(C0 + 32'h10, 32'h1);
    axi_wr(C1 + 32'h10, 32'h1);

    $display("[TEST4] 4KB crossing: ch2 0x0FF0->0x2000, 32 words");
    axi_wr(C2 + 32'h00, 32'h0000_0FF0);
    axi_wr(C2 + 32'h04, 32'h0000_2000);
    axi_wr(C2 + 32'h08, 32'h0000_0080);          //128 bytes
    axi_wr(C2 + 32'h0C, CTRL_RUN);
    wait_done(2, 200);
    axi_rd(C2 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch2 STATUS=%h", stv);
    end
    chk_copy(32'h0000_0FF0, 32'h0000_2000, 32);
    axi_wr(C2 + 32'h10, 32'h1);

    $display("[TEST5] queued: ch3 and ch4 pending together");
    axi_wr(C3 + 32'h00, 32'h0000_0400);
    axi_wr(C3 + 32'h04, 32'h0000_3000);
    axi_wr(C3 + 32'h08, 32'h0000_0080);
    axi_wr(C4 + 32'h00, 32'h0000_0400);
    axi_wr(C4 + 32'h04, 32'h0000_3400);
    axi_wr(C4 + 32'h08, 32'h0000_0080);
    axi_wr(C3 + 32'h0C, CTRL_RUN);
    axi_wr(C4 + 32'h0C, CTRL_RUN);
    wait_done(3, 300);
    wait_done(4, 300);
    axi_rd(C3 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch3 STATUS=%h", stv);
    end
    axi_rd(C4 + 32'h10, stv);
    if (stv !== 32'h1) begin
      errs = errs + 1;
      $display("  [FAIL] ch4 STATUS=%h", stv);
    end
    chk_copy(32'h0000_0400, 32'h0000_3000, 32);
    chk_copy(32'h0000_0400, 32'h0000_3400, 32);

    $display("[TEST6] bad param: ch5 LEN=6 -> expect err");
    axi_wr(C5 + 32'h00, 32'h0000_0400);
    axi_wr(C5 + 32'h04, 32'h0000_4000);
    axi_wr(C5 + 32'h08, 32'h0000_0006);
    axi_wr(C5 + 32'h0C, CTRL_RUN);
    wait_done(5, 100);
    axi_rd(C5 + 32'h10, stv);
    if (stv !== 32'h4) begin
      errs = errs + 1;
      $display("  [FAIL] ch5 STATUS=%h (expect 4=err)", stv);
    end

    $display("[TEST7] GSTATUS busy field");
    axi_rd(DB + 32'h04, stv);
    if (stv[5:0] !== 6'b000000) begin
      errs = errs + 1;
      $display("  [FAIL] GSTATUS busy=%b", stv[5:0]);
    end

    if (errs == 0) $display("==== ALL PASS ====");
    else $display("==== %0d ERRORS ====", errs);
    $finish;
  end

  //watchdog
  initial begin
    #300_000;                             //300us
    $display("==== WATCHDOG TIMEOUT ====");
    $finish;
  end

endmodule
