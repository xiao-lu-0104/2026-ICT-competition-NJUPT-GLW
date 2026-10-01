`timescale 1ns/1ps
//dual-clock bridge testbench: unrelated clocks (70MHz/130MHz), burst traffic,
//random ready backpressure on both sides, write/read round-trip against the slave memory
module tb_async_bridge;

  localparam integer W = 1;

  reg clk_s, clk_m, rst_n;
  initial clk_s = 0;
  always #7.143 clk_s = ~clk_s;     //~70MHz (cpu domain)
  initial clk_m = 0;
  always #3.846 clk_m = ~clk_m;     //~130MHz (data domain)
  initial begin
    rst_n = 0;
    #200;
    rst_n = 1;
  end

  //s-side master (cpu domain)
  reg         s_awvalid;
  wire        s_awready;
  reg  [31:0] s_awaddr;
  reg  [W-1:0]s_awid;
  reg  [7:0]  s_awlen;
  reg  [2:0]  s_awsize;
  reg  [1:0]  s_awburst;
  reg         s_wvalid;
  wire        s_wready;
  reg  [31:0] s_wdata;
  reg  [3:0]  s_wstrb;
  reg         s_wlast;
  wire        s_bvalid;
  wire        s_bready;
  wire [W-1:0]s_bid;
  wire [1:0]  s_bresp;
  reg         s_arvalid;
  wire        s_arready;
  reg  [31:0] s_araddr;
  reg  [W-1:0]s_arid;
  reg  [7:0]  s_arlen;
  reg  [2:0]  s_arsize;
  reg  [1:0]  s_arburst;
  wire        s_rvalid;
  reg         s_rready;
  wire [31:0] s_rdata;
  wire [W-1:0]s_rid;
  wire [1:0]  s_rresp;
  wire        s_rlast;

  //m-side slave (data domain)
  wire        m_awvalid;
  reg         m_awready;
  wire [31:0] m_awaddr;
  wire [W-1:0]m_awid;
  wire [7:0]  m_awlen;
  wire [2:0]  m_awsize;
  wire [1:0]  m_awburst;
  wire        m_wvalid;
  reg         m_wready;
  wire [31:0] m_wdata;
  wire [3:0]  m_wstrb;
  wire        m_wlast;
  reg         m_bvalid;
  wire        m_bready;
  reg  [W-1:0]m_bid;
  reg  [1:0]  m_bresp;
  wire        m_arvalid;
  reg         m_arready;
  wire [31:0] m_araddr;
  wire [W-1:0]m_arid;
  wire [7:0]  m_arlen;
  wire [2:0]  m_arsize;
  wire [1:0]  m_arburst;
  reg         m_rvalid;
  wire        m_rready;
  reg  [31:0] m_rdata;
  reg  [W-1:0]m_rid;
  reg  [1:0]  m_rresp;
  reg         m_rlast;

  axi_async_bridge #(.P_IDW(W)) dut (
    .s_clk(clk_s), .s_rst_n(rst_n),
    .s_awvalid(s_awvalid), .s_awready(s_awready), .s_awaddr(s_awaddr), .s_awid(s_awid), .s_awlen(s_awlen), .s_awsize(s_awsize), .s_awburst(s_awburst),
    .s_wvalid(s_wvalid), .s_wready(s_wready), .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wlast(s_wlast),
    .s_bvalid(s_bvalid), .s_bready(s_bready), .s_bid(s_bid), .s_bresp(s_bresp),
    .s_arvalid(s_arvalid), .s_arready(s_arready), .s_araddr(s_araddr), .s_arid(s_arid), .s_arlen(s_arlen), .s_arsize(s_arsize), .s_arburst(s_arburst),
    .s_rvalid(s_rvalid), .s_rready(s_rready), .s_rdata(s_rdata), .s_rid(s_rid), .s_rresp(s_rresp), .s_rlast(s_rlast),
    .m_clk(clk_m), .m_rst_n(rst_n),
    .m_awvalid(m_awvalid), .m_awready(m_awready), .m_awaddr(m_awaddr), .m_awid(m_awid), .m_awlen(m_awlen), .m_awsize(m_awsize), .m_awburst(m_awburst),
    .m_wvalid(m_wvalid), .m_wready(m_wready), .m_wdata(m_wdata), .m_wstrb(m_wstrb), .m_wlast(m_wlast),
    .m_bvalid(m_bvalid), .m_bready(m_bready), .m_bid(m_bid), .m_bresp(m_bresp),
    .m_arvalid(m_arvalid), .m_arready(m_arready), .m_araddr(m_araddr), .m_arid(m_arid), .m_arlen(m_arlen), .m_arsize(m_arsize), .m_arburst(m_arburst),
    .m_rvalid(m_rvalid), .m_rready(m_rready), .m_rdata(m_rdata), .m_rid(m_rid), .m_rresp(m_rresp), .m_rlast(m_rlast)
  );

  //slave memory + bookkeeping (m domain)
  reg [31:0] mem [0:1023];
  integer wcnt_m;
  reg [31:0] base_m;
  reg [W-1:0] wid_m;
  reg rbusy;
  reg [31:0] rbase;
  reg [W-1:0] rid_m;
  reg [8:0]  rbj, rb_len;
  integer i;

  //random-ish backpressure
  reg [7:0] lsr_m, lsr_s;
  always @(posedge clk_m) if (!rst_n) lsr_m <= 8'hAC; else lsr_m <= {lsr_m[6:0], lsr_m[7]^lsr_m[5]^lsr_m[4]^lsr_m[3]};
  always @(posedge clk_s) if (!rst_n) lsr_s <= 8'h35; else lsr_s <= {lsr_s[6:0], lsr_s[7]^lsr_s[5]^lsr_s[4]^lsr_s[3]};
  always @(*) m_awready = lsr_m[0] | lsr_m[3];       //sometimes stall
  always @(*) m_wready  = lsr_m[1] | lsr_m[6];
  always @(*) s_rready  = lsr_s[2] | lsr_s[5];
  assign s_bready = 1'b1;

  //slave AW/W/B
  always @(posedge clk_m or negedge rst_n) begin
    if (!rst_n) begin
      wcnt_m <= 0; base_m <= 0; wid_m <= 0; m_bvalid <= 0; m_bid <= 0; m_bresp <= 0;
    end else begin
      if (m_bvalid && m_bready) m_bvalid <= 0;
      if (m_awvalid && m_awready) begin
        base_m <= m_awaddr;
        wid_m  <= m_awid;
        wcnt_m <= 0;
      end
      if (m_wvalid && m_wready) begin
        mem[(base_m >> 2) + wcnt_m[7:0]] <= m_wdata;
        wcnt_m <= wcnt_m + 1;
        if (m_wlast) begin
          m_bvalid <= 1;
          m_bid    <= wid_m;
          m_bresp  <= 2'b00;
        end
      end
    end
  end

  //slave AR/R
  always @(posedge clk_m or negedge rst_n) begin
    if (!rst_n) begin
      rbusy <= 0; rbase <= 0; rid_m <= 0; rbj <= 0; rb_len <= 0; m_rvalid <= 0; m_rdata <= 0; m_rresp <= 0; m_rlast <= 0; m_rid <= 0;
    end else begin
      if (m_rvalid && m_rready) begin
        if (m_rlast) begin
          m_rvalid <= 0;
          rbusy    <= 0;
        end else begin
          rbj     <= rbj + 9'd1;
          m_rdata <= mem[(rbase >> 2) + rbj + 9'd1] + 32'h0100_0000;
          m_rlast <= ((rbj + 9'd1) == rb_len);
        end
      end
      if (!rbusy) begin
        if (m_arvalid && m_arready) begin
          rbusy    <= 1;
          rbase    <= m_araddr;
          rid_m    <= m_arid;
          rbj      <= 9'd0;
          rb_len   <= {1'b0, m_arlen};
          m_rid    <= m_arid;
          m_rresp  <= 2'b00;
          m_rdata  <= mem[m_araddr >> 2] + 32'h0100_0000;
          m_rlast  <= (m_arlen == 8'd0);
          m_rvalid <= 1;
        end
      end
    end
  end
  always @(*) m_arready = !rbusy;

  //master tasks (s domain)
  integer errs;
  reg [31:0] rdbuf [0:255];
  integer rd_n;

  task wr_burst(input [31:0]addr, input [7:0]len, input [31:0]seed);
    integer j;
    begin
      $display("-- wr_burst addr=%h len=%0d t=%0t", addr, len, $time);
      @(posedge clk_s);
      s_awvalid <= 1; s_awaddr <= addr; s_awid <= 0; s_awlen <= len; s_awsize <= 3'b010; s_awburst <= 2'b01;
      @(posedge clk_s);
      while (!s_awready) @(posedge clk_s);
      s_awvalid <= 0;
      for (j = 0; j <= len; j = j + 1) begin
        s_wvalid <= 1; s_wdata <= seed + j; s_wstrb <= 4'hF; s_wlast <= (j == len);
        @(posedge clk_s);
        while (!s_wready) @(posedge clk_s);
      end
      s_wvalid <= 0; s_wlast <= 0;
      while (!s_bvalid) @(posedge clk_s);
      if (s_bresp !== 2'b00) begin
        errs <= errs + 1;
        $display("BAD BRESP %b bid=%b addr=%h t=%0t | bfifo: wb=%0d rb=%0d wg=%b rg=%b wq2=%b iv=%b rv=%b",
                 s_bresp, s_bid, addr, $time,
                 dut.u_b.wbin_r, dut.u_b.rbin_r, dut.u_b.wgray_r, dut.u_b.rgray_r, dut.u_b.wgray_rq2,
                 dut.u_b.w_do, dut.u_b.r_do);
      end
      @(posedge clk_s);
    end
  endtask

  task rd_burst(input [31:0]addr, input [7:0]len);
    integer j;
    begin
      $display("-- rd_burst addr=%h len=%0d t=%0t", addr, len, $time);
      @(posedge clk_s);
      s_arvalid <= 1; s_araddr <= addr; s_arid <= 0; s_arlen <= len; s_arsize <= 3'b010; s_arburst <= 2'b01;
      @(posedge clk_s);
      while (!s_arready) @(posedge clk_s);
      s_arvalid <= 0;
      j = 0;
      while (j <= len) begin
        @(posedge clk_s);
        if (s_rvalid && s_rready) begin
          rdbuf[j] = s_rdata;
          $display("   R j=%0d data=%h last=%b t=%0t", j, s_rdata, s_rlast, $time);
          j = j + 1;
        end
      end
    end
  endtask

  initial begin
    errs = 0;
    s_awvalid = 0; s_wvalid = 0; s_arvalid = 0;
    s_awaddr = 0; s_awid = 0; s_awlen = 0; s_awsize = 0; s_awburst = 0;
    s_wdata = 0; s_wstrb = 0; s_wlast = 0;
    s_araddr = 0; s_arid = 0; s_arlen = 0; s_arsize = 0; s_arburst = 0;
    for (i = 0; i < 1024; i = i + 1) mem[i] = 32'hC0DE_0000 + i;

    @(posedge rst_n);
    repeat (10) @(posedge clk_s);

    //T1: write burst 8 beats to 0x200, read back and compare
    wr_burst(32'h200, 8'd7, 32'h1122_0000);
    rd_burst(32'h200, 8'd7);
    for (i = 0; i <= 7; i = i + 1)
      if (rdbuf[i] !== (32'h1122_0000 + i + 32'h0100_0000)) begin errs = errs + 1; $display("T1 MISMATCH idx=%0d got=%h", i, rdbuf[i]); end

    //T2: read the preloaded pattern (no write): 16 beats from 0x40
    rd_burst(32'h40, 8'd15);
    for (i = 0; i <= 15; i = i + 1)
      if (rdbuf[i] !== (32'hC0DE_0000 + 16 + i + 32'h0100_0000)) begin errs = errs + 1; $display("T2 MISMATCH idx=%0d got=%h", i, rdbuf[i]); end

    //T3: two back-to-back single writes then a long read of first block
    wr_burst(32'h300, 8'd0, 32'h55AA_0000);
    wr_burst(32'h304, 8'd0, 32'h55BB_0000);
    rd_burst(32'h300, 8'd1);
    if (rdbuf[0] !== (32'h55AA_0000 + 32'h0100_0000)) begin errs = errs + 1; $display("T3A MISMATCH %h", rdbuf[0]); end
    if (rdbuf[1] !== (32'h55BB_0000 + 32'h0100_0000)) begin errs = errs + 1; $display("T3B MISMATCH %h", rdbuf[1]); end

    //T4: 32-beat burst write+read round trip
    wr_burst(32'h800, 8'd31, 32'hABCD_0000);
    rd_burst(32'h800, 8'd31);
    for (i = 0; i <= 31; i = i + 1)
      if (rdbuf[i] !== (32'hABCD_0000 + i + 32'h0100_0000)) begin errs = errs + 1; $display("T4 MISMATCH idx=%0d got=%h", i, rdbuf[i]); end

    repeat (20) @(posedge clk_s);
    if (errs == 0) $display("==== BRIDGE ALL PASS ====");
    else           $display("==== BRIDGE FAIL errs=%0d ====", errs);
    $finish;
  end

  initial begin
    #1000000;
    $display("==== BRIDGE TIMEOUT t=%0t ====", $time);
    $finish;
  end

endmodule
