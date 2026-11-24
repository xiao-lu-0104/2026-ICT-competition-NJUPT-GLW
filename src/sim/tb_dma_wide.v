`timescale 1ns/1ps
// DMA -> native-width merge -> SRAM, with optional backpressure.
// Derived from tb_dma64; adds native wide, narrow lane, guard, 4KB and error-drain checks.
// tb_dma_wide: dma6 with P_MDW=64 (64-bit data plane) against axi_sram_ctrl P_DW=64.
// CPU/BFM side stays 32-bit register access; master side moves 64-bit beats.
// Reuses the register map and BFM style of tb_dma; memory inspected hierarchically.

module tb_dma_wide #(parameter integer P_DW = 128);
  localparam integer LP_BYTES = P_DW/8;
  localparam integer LP_OFF = $clog2(LP_BYTES);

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

  //---- CPU BFM (32b slave side) ----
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
  reg c_arid;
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

  //---- DMA master (64b) ----
  wire d_awvalid;
  wire d_awready;
  wire [31:0]d_awaddr;
  wire d_awid;
  wire [7:0]d_awlen;
  wire [2:0]d_awsize;
  wire [1:0]d_awburst;
  wire [P_DW-1:0]d_wdata;
  wire [P_DW/8-1:0]d_wstrb;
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
  wire [P_DW-1:0]d_rdata;
  wire [1:0]d_rresp;
  wire d_rlast;
  wire d_rvalid;
  wire d_rready;

`ifdef DMA_AUDIO_CANDIDATE
  dma6_audio #(.P_IDW(1), .P_MDW(P_DW)) dma6_inst0 (
`else
  dma6 #(.P_IDW(1), .P_MDW(P_DW)) dma6_inst0 (
`endif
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
    .s_arid(c_arid),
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

  //---- merged native bus ----
  wire m_awvalid;
  wire m_awready;
  wire [31:0]m_awaddr;
  wire m_awid;
  wire [7:0]m_awlen;
  wire [2:0]m_awsize;
  wire [1:0]m_awburst;
  wire [P_DW-1:0]m_wdata;
  wire [P_DW/8-1:0]m_wstrb;
  wire m_wlast;
  wire m_wvalid;
  wire m_wready;
  wire [1:0]m_bresp;
  wire m_bvalid;
  wire m_bready;
  wire m_arvalid;
  wire m_arready;
  wire [31:0]m_araddr;
  wire m_arid;
  wire [7:0]m_arlen;
  wire [2:0]m_arsize;
  wire [1:0]m_arburst;
  wire [P_DW-1:0]m_rdata;
  wire [1:0]m_rresp;
  wire m_rlast;
  wire m_rvalid;
  wire m_rready;

  axi_merge64 #(.P_DW(P_DW)) merge_inst0 (
    .clk(clk), .reset_n(reset_n),
    .a_awid(1'b0), .a_awaddr(32'd0), .a_awlen(8'd0), .a_awsize(3'd2), .a_awburst(2'b01),
    .a_awvalid(1'b0), .a_awready(), .a_wdata(32'd0), .a_wstrb(4'd0), .a_wlast(1'b1),
    .a_wvalid(1'b0), .a_wready(), .a_bid(), .a_bresp(), .a_bvalid(), .a_bready(1'b1),
    .a_arid(1'b0), .a_araddr(32'd0), .a_arlen(8'd0), .a_arsize(3'd2), .a_arburst(2'b01),
    .a_arvalid(1'b0), .a_arready(), .a_rid(), .a_rdata(), .a_rresp(), .a_rlast(),
    .a_rvalid(), .a_rready(1'b1),
    .b_awid(d_awid),
    .b_awaddr(d_awaddr),
    .b_awlen(d_awlen),
    .b_awsize(d_awsize),
    .b_awburst(d_awburst),
    .b_awvalid(d_awvalid),
    .b_awready(d_awready),
    .b_wdata(d_wdata),
    .b_wstrb(d_wstrb),
    .b_wlast(d_wlast),
    .b_wvalid(d_wvalid),
    .b_wready(d_wready),
    .b_bid(),
    .b_bresp(d_bresp),
    .b_bvalid(d_bvalid),
    .b_bready(d_bready),
    .b_arid(d_arid),
    .b_araddr(d_araddr),
    .b_arlen(d_arlen),
    .b_arsize(d_arsize),
    .b_arburst(d_arburst),
    .b_arvalid(d_arvalid),
    .b_arready(d_arready),
    .b_rid(),
    .b_rdata(d_rdata),
    .b_rresp(d_rresp),
    .b_rlast(d_rlast),
    .b_rvalid(d_rvalid),
    .b_rready(d_rready),
    .s_awid(m_awid),
    .s_awaddr(m_awaddr),
    .s_awlen(m_awlen),
    .s_awsize(m_awsize),
    .s_awburst(m_awburst),
    .s_awvalid(m_awvalid),
    .s_awready(m_awready),
    .s_wdata(m_wdata),
    .s_wstrb(m_wstrb),
    .s_wlast(m_wlast),
    .s_wvalid(m_wvalid),
    .s_wready(m_wready),
    .s_bid(1'b0),
    .s_bresp(m_bresp),
    .s_bvalid(m_bvalid),
    .s_bready(m_bready),
    .s_arid(m_arid),
    .s_araddr(m_araddr),
    .s_arlen(m_arlen),
    .s_arsize(m_arsize),
    .s_arburst(m_arburst),
    .s_arvalid(m_arvalid),
    .s_arready(m_arready),
    .s_rid(1'b0),
    .s_rdata(m_rdata),
    .s_rresp(m_rresp),
    .s_rlast(m_rlast),
    .s_rvalid(m_rvalid),
    .s_rready(m_rready)
  );

  //Optional deterministic backpressure. RVALID, once exposed, stays asserted
  //until accepted; W is throttled only at the always-ready SRAM data port.
  reg stall_enable;
  integer stall_cycle = 0;
  reg r_open = 0;
  wire ram_wready, ram_rvalid;
  wire w_open = !stall_enable || (stall_cycle % 8 == 0);
  initial stall_enable = $test$plusargs("stall");
  always @(posedge clk) begin
    stall_cycle <= stall_cycle + 1;
    if (!reset_n) r_open <= 0;
    else if (!stall_enable) r_open <= 1;
    else if (m_rvalid && m_rready) r_open <= 0;
    else if (stall_cycle % 3 == 0) r_open <= 1;
  end
  assign m_wready = ram_wready && w_open;
  assign m_rvalid = ram_rvalid && r_open;

  //---- native-width SRAM (module under test as well) ----
  axi_sram_ctrl #(.P_IDW(1), .P_DW(P_DW), .P_SIZE(65536/LP_BYTES)) sram_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .s_awid(m_awid),
    .s_awaddr(m_awaddr),
    .s_awlen(m_awlen),
    .s_awsize(m_awsize),
    .s_awburst(m_awburst),
    .s_awvalid(m_awvalid),
    .s_awready(m_awready),
    .s_wdata(m_wdata),
    .s_wstrb(m_wstrb),
    .s_wlast(m_wlast),
    .s_wvalid(m_wvalid && w_open),
    .s_wready(ram_wready),
    .s_bid(),
    .s_bresp(m_bresp),
    .s_bvalid(m_bvalid),
    .s_bready(m_bready),
    .s_arid(m_arid),
    .s_araddr(m_araddr),
    .s_arlen(m_arlen),
    .s_arsize(m_arsize),
    .s_arburst(m_arburst),
    .s_arvalid(m_arvalid),
    .s_arready(m_arready),
    .s_rid(),
    .s_rdata(m_rdata),
    .s_rresp(m_rresp),
    .s_rlast(m_rlast),
    .s_rvalid(ram_rvalid),
    .s_rready(m_rready && r_open)
  );

  localparam [31:0] DB=32'h4000_1000;
  localparam [31:0] C0=32'h4000_1100;
  localparam [31:0] CTRL_RUN  =32'h0000_003B; //start|inten|burst8|inc|inc (8-beat bursts)
  localparam [31:0] CTRL_LONG =32'h0000_007B; //+bit6: single long burst up to 256 beats

  //cpu-side AXI master (32b slave side)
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
      @(posedge clk); //AW handshake
      @(negedge clk);
      c_awvalid = 0;
      @(posedge clk); //W handshake
      @(negedge clk);
      c_wvalid = 0;
      while (!c_bvalid) @(posedge clk);
      @(posedge clk); //B handshake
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
      c_arid = 1'b0;
      c_arlen = 8'd0;
      c_arsize = 3'b010;
      c_arburst = 2'b01;
      c_rready = 1;
      @(posedge clk); //AR handshake
      @(negedge clk);
      c_arvalid = 0;
      while (!c_rvalid) @(posedge clk);
      d = c_rdata;
      @(posedge clk); //R handshake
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

  //expect channel done with NO error flag
  task wait_done_ok;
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
      if (!st[0]) begin
        errs = errs + 1;
        $display("  [TIMEOUT] ch%0d not done (st=%h)", ch, st);
      end
      if (st[2]) begin
        errs = errs + 1;
        $display("  [UNEXPECTED ERR] ch%0d st=%h", ch, st);
      end
    end
  endtask

  //expect channel to finish with the error flag set (bad config)
  task wait_err;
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
      if (!st[2]) begin
        errs = errs + 1;
        $display("  [MISSING ERR] ch%0d expected err flag, st=%h", ch, st);
      end
    end
  endtask

  function automatic [7:0] mem_byte;
    input [31:0] address;
    begin mem_byte = sram_inst0.mem[address >> LP_OFF][8*(address % LP_BYTES) +: 8]; end
  endfunction

  integer bus_cycle=0, first_ar=-1, last_b=-1;
  reg measuring=0;
  integer expected_r=0, expected_w=0;
  reg held_w=0, held_ar=0, held_aw=0;
  reg [P_DW-1:0] held_wdata;
  reg [P_DW/8-1:0] held_wstrb;
  reg held_wlast;
  reg [31:0] held_araddr, held_awaddr;
  always @(posedge clk) begin
    bus_cycle = bus_cycle+1;
    if (reset_n) begin
      if (held_w && (!d_wvalid || d_wdata !== held_wdata ||
          d_wstrb !== held_wstrb || d_wlast !== held_wlast))
        $fatal(1, "W payload changed under backpressure");
      if (held_ar && (!d_arvalid || d_araddr !== held_araddr))
        $fatal(1, "AR withdrawn or changed under backpressure");
      if (held_aw && (!d_awvalid || d_awaddr !== held_awaddr))
        $fatal(1, "AW withdrawn or changed under backpressure");
      held_w = d_wvalid && !d_wready;
      held_ar = d_arvalid && !d_arready;
      held_aw = d_awvalid && !d_awready;
      held_wdata = d_wdata; held_wstrb = d_wstrb; held_wlast = d_wlast;
      held_araddr = d_araddr; held_awaddr = d_awaddr;
      if (d_arvalid && d_arready) begin
        if (expected_r != 0) $fatal(1, "Unexpected overlapping read burst");
        expected_r = d_arlen+1;
        if (d_arsize > LP_OFF || ({1'b0,d_araddr[11:0]} + (({1'b0,d_arlen}+1)<<d_arsize)) > 4096)
          $fatal(1, "Invalid read size or 4KB crossing");
        if (measuring && first_ar < 0) first_ar = bus_cycle;
      end
      if (d_awvalid && d_awready) begin
        if (expected_w != 0) $fatal(1, "Unexpected overlapping write burst");
        expected_w = d_awlen+1;
        if (d_awsize > LP_OFF || ({1'b0,d_awaddr[11:0]} + (({1'b0,d_awlen}+1)<<d_awsize)) > 4096)
          $fatal(1, "Invalid write size or 4KB crossing");
      end
      if (d_rvalid && d_rready) begin
        if (expected_r < 1 || d_rlast !== (expected_r == 1)) $fatal(1, "RLAST/count mismatch");
        expected_r = expected_r-1;
      end
      if (d_wvalid && d_wready) begin
        if (expected_w < 1 || d_wlast !== (expected_w == 1)) $fatal(1, "WLAST/count mismatch");
        expected_w = expected_w-1;
      end
      if (measuring && d_bvalid && d_bready) last_b = bus_cycle;
    end else begin
      expected_r = 0; expected_w = 0;
      measuring = 0; first_ar = -1; last_b = -1;
      held_w = 0; held_ar = 0; held_aw = 0;
    end
  end

  task run_case;
    input integer channel;
    input [31:0] source, destination, length, control;
    input integer expect_error;
    integer n;
    reg [31:0] base;
    reg [127:0] before_guard, after_guard;
    reg [7:0] actual_byte, expected_byte;
    begin
      base = C0 + channel*32;
      if (!expect_error) begin
        for (n=0; n<16; n=n+1) begin
          before_guard[n*8 +: 8] = mem_byte(destination-16+n);
          after_guard[n*8 +: 8] = mem_byte(destination+length+n);
        end
      end
      axi_wr(base+16, 5);
      axi_wr(base, source); axi_wr(base+4, destination); axi_wr(base+8, length);
      axi_wr(base+12, control);
      if (expect_error) wait_err(channel, 10000);
      else begin
        wait_done_ok(channel, 10000);
        for (n=0; n<length; n=n+1) begin
          actual_byte = mem_byte(destination+n);
          expected_byte = mem_byte(source+n);
          if (actual_byte !== expected_byte)
            $fatal(1, "Byte mismatch ch=%0d offset=%0d DW=%0d got=%h expected=%h", channel, n, P_DW, actual_byte, expected_byte);
        end
        for (n=0; n<16; n=n+1)
          if (mem_byte(destination-16+n) !== before_guard[n*8 +: 8] ||
              mem_byte(destination+length+n) !== after_guard[n*8 +: 8])
            $fatal(1, "Destination guard overwritten ch=%0d DW=%0d", channel, P_DW);
      end
    end
  endtask

  initial begin #10_000_000; $fatal(1, "DMA WIDE TIMEOUT"); end

  //compare 64b words: n words from sbase vs dbase
  task chk_copy64;
    input [31:0]sbase;
    input [31:0]dbase;
    input integer n;
    begin
      for (j = 0; j < n*8; j = j + 1) begin
        if (mem_byte(dbase+j) !== mem_byte(sbase+j)) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [MISMATCH] %h[%0d] = %h, expect %h", dbase, j,
                     mem_byte(dbase+j), mem_byte(sbase+j));
        end
      end
    end
  endtask

  //---- P01 counter readback ----
  task p01_get;
    output [31:0] cyc, rb, wb, rw, ww, bst, ver;
    begin
      axi_rd(DB + 32'h200, ver);
      axi_rd(DB + 32'h204, cyc);
      axi_rd(DB + 32'h208, rb);
      axi_rd(DB + 32'h20C, wb);
      axi_rd(DB + 32'h210, rw);
      axi_rd(DB + 32'h214, ww);
      axi_rd(DB + 32'h218, bst);
    end
  endtask

  task p01_chk;
    input [31:0] exp_bytes;
    input integer expect_err;
    reg [31:0] cyc, rb, wb, rw, ww, bst, ver, rb2;
    begin
      p01_get(cyc, rb, wb, rw, ww, bst, ver);
      $display("  P01 snap: ver=%h cyc=%0d rbytes=%0d wbytes=%0d rwait=%0d wwait=%0d bursts=%0d",
               ver, cyc, rb, wb, rw, ww, bst);
      if (ver !== 32'h0000_0201) begin
        errs = errs + 1; $display("  [P01 FAIL] window VER=%h", ver);
      end
      if (expect_err) begin
        if (rb !== 32'd0 || wb !== 32'd0) begin
          errs = errs + 1;
          $display("  [P01 FAIL] rejected cfg latched traffic rb=%0d wb=%0d", rb, wb);
        end
      end else begin
        if (rb !== exp_bytes || wb !== exp_bytes) begin
          errs = errs + 1;
          $display("  [P01 FAIL] bytes rb=%0d wb=%0d exp=%0d", rb, wb, exp_bytes);
        end
        if (bst < 1) begin errs = errs + 1; $display("  [P01 FAIL] bursts=0"); end
        if (cyc == 0) begin errs = errs + 1; $display("  [P01 FAIL] cyc=0"); end
      end
      axi_rd(DB + 32'h208, rb2);
      if (rb2 !== rb) begin
        errs = errs + 1;
        $display("  [P01 FAIL] snapshot not frozen rb=%0d rb2=%0d", rb, rb2);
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
    c_arid = 0;
    c_arlen = 0;
    c_arsize = 3'b010;
    c_arburst = 2'b01;
    c_rready = 0;
    ext_trig = 0;
    errs = 0;
    #150;
    for (i = 0; i < 65536/LP_BYTES; i = i + 1)
      for (j = 0; j < LP_BYTES; j = j + 1)
        sram_inst0.mem[i][8*j +: 8] = (i*LP_BYTES+j)*13 ^ ((i*LP_BYTES+j)>>8) ^ 8'hA7;

    $display("==== DMA6-64 TB START ====");

    $display("[TEST1] register read (VER)");
    axi_rd(DB, stv);
    if (stv !== 32'h0001_0006) begin
      errs = errs + 1;
      $display("  [FAIL] VER = %h, expect 00010006", stv);
    end else $display("  VER = %h OK", stv);

    $display("[TEST2] basic copy ch0: 0x400->0x800, 512B (64 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd512);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 400);
    chk_copy64(32'h0000_0400, 32'h0000_0800, 64);
    axi_rd(DB + 32'h4, stv);
    if (stv !== 32'h0000_0100)
      $fatal(1, "GSTATUS channel0 DONE must be bit8, got %h", stv);

    $display("[TEST3] long single burst: 0x4000->0x5000, 2048B (256 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_4000);
    axi_wr(C0 + 32'h4, 32'h0000_5000);
    axi_wr(C0 + 32'h8, 32'd2048);
    axi_wr(C0 + 32'hC, CTRL_LONG);
    wait_done_ok(0, 1000);
    chk_copy64(32'h0000_4000, 32'h0000_5000, 256);

    $display("[TEST4] 4KB-crossing both sides: 0x0FE8->0x2FE8, 1016B (127 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0FE8);
    axi_wr(C0 + 32'h4, 32'h0000_2FE8);
    axi_wr(C0 + 32'h8, 32'd1016);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 1000);
    chk_copy64(32'h0000_0FE8, 32'h0000_2FE8, 127);

    $display("[TEST5] bad cfg: LEN=1012 not 8x -> err flag, no hang");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, (P_DW == 128) ? 32'd1014 : 32'd1012);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_err(0, 200);

    $display("[TEST6] bad cfg: src 0x404 not 8-aligned -> err flag");
    axi_wr(C0 + 32'h0, (P_DW == 128) ? 32'h0000_0402 : 32'h0000_0404);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd256);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_err(0, 200);

    $display("[TEST7] recovery after errors: 0x400->0x800, 256B (32 beats)");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, 32'd256);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_done_ok(0, 400);
    chk_copy64(32'h0000_0400, 32'h0000_0800, 32);

    $display("[TEST8] native 16KB long-burst bandwidth, DW=%0d", P_DW);
    measuring = 1; first_ar = -1; last_b = -1;
    run_case(0, 32'h0, 32'h8000, 16384, CTRL_LONG, 0);
    measuring = 0;
    $display("[BW] DW=%0d bytes=16384 cycles=%0d ideal=%0d MBps_at_130M=%0d", P_DW,
             last_b-first_ar+1, 16384/LP_BYTES, 16384*130/(last_b-first_ar+1));
    if (P_DW == 128) begin
      $display("[TEST9] 8-byte fallback, opposite source/destination halves, 508 samples");
      run_case(1, 32'h1008, 32'h9000, 1016, CTRL_RUN, 0);
      run_case(2, 32'h1100, 32'h9808, 1016, CTRL_LONG, 0);
      $display("[TEST10] 4-byte fallback, all lane positions and guarded tails");
      for (i = 0; i < 4; i = i+1)
        run_case(i, 32'h2000+4*i, 32'hA000+4*((i+1)%4), 52, CTRL_RUN, 0);
      run_case(4, 32'h2004, 32'hB00C, 4, CTRL_LONG, 0);
      run_case(5, 32'h0FF4, 32'hBFFC, 100, CTRL_LONG, 0);
    end
    $display("[TEST11] native boundaries differ on read/write, all six channels");
    for (i = 0; i < 6; i = i+1)
      run_case(i, 32'h0FF0, 32'h8FE0+i*16, 1040, CTRL_LONG, 0);
    $display("[TEST12] source error after AW accepted must drain promised W burst");
    run_case(0, 32'h0001_0F00, 32'h6000, 4096, CTRL_LONG, 1);
    $display("[TEST13] destination error must drain accepted R burst, even with full FIFO");
    run_case(1, 32'h0, 32'h0001_4000, 8192, CTRL_LONG, 1);
    $display("[TEST14] recovery after transfer errors");
    run_case(0, 32'h1000, 32'hC000, 512, CTRL_LONG, 0);
    $display("[TEST15] P01 counters: 1024B long burst, aligned");
    run_case(0, 32'h3000, 32'h3800, 1024, CTRL_LONG, 0);
    p01_chk(32'd1024, 0);
    $display("[TEST16] P01 counters: rejected configuration latches err with zero traffic");
    axi_wr(C0 + 32'h0, 32'h0000_0400);
    axi_wr(C0 + 32'h4, 32'h0000_0800);
    axi_wr(C0 + 32'h8, (P_DW == 128) ? 32'd1014 : 32'd1012);
    axi_wr(C0 + 32'hC, CTRL_RUN);
    wait_err(0, 200);
    p01_chk(32'd0, 1);
    $display("[TEST17] P02: reset in mid-transfer must recover cleanly");
    axi_wr(C0 + 32'h0, 32'h0000_0000);
    axi_wr(C0 + 32'h4, 32'h0000_8000);
    axi_wr(C0 + 32'h8, 32'd16384);
    axi_wr(C0 + 32'hC, CTRL_LONG);
    repeat (40) @(posedge clk);
    @(negedge clk); #3; reset_n = 0;
    repeat (6) @(negedge clk);
    reset_n = 1;
    repeat (40) @(posedge clk);
    axi_rd(C0 + 32'h10, stv);
    if (stv[1] !== 1'b0) begin
      errs = errs + 1; $display("  [P02 FAIL] busy stuck after mid-transfer reset st=%h", stv);
    end
    run_case(0, 32'h3000, 32'h3800, 1024, CTRL_LONG, 0);
    p01_chk(32'd1024, 0);
    if (errs != 0) $fatal(1, "DMA WIDE FAIL errors=%0d DW=%0d", errs, P_DW);
    $display("==== DMA WIDE ALL PASS DW=%0d ====", P_DW);
    $finish;
  end


endmodule

module tb_dma_wide64;
  tb_dma_wide #(.P_DW(64)) test();
endmodule
