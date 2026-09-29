`timescale 1ns/1ps

module tb_uart;

  reg clk;
  reg reset_n;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  reg psel;
  reg penable;
  reg pwrite;
  reg [15:0]paddr;
  reg [31:0]pwdata;
  reg [3:0]pstrb;
  wire [31:0]prdata;
  wire pready;
  wire pslverr;

  reg rxd_drv;
  reg loop_en;
  wire rxd;
  wire txd;
  wire irq;

  assign rxd = loop_en ? txd : rxd_drv;

  integer tb_bit;   //bit period in ns (8680 @115200, 1000 @1Mbps)

  uart #(
    .CLK_FRE(50000000),
    .BAUDRATE(115200)
  ) dut (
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
    .pslverr(pslverr),
    .rxd(rxd),
    .txd(txd),
    .irq(irq)
  );

  task apb_wr_tx;
    input [31:0]d;
    begin
      @(negedge clk);
      psel = 1'b1;
      pwrite = 1'b1;
      paddr = 16'h0;
      pwdata = d;
      pstrb = 4'hF;
      @(negedge clk);
      penable = 1'b1;
      @(posedge clk);
      @(negedge txd);
      penable = 1'b0;
      psel = 1'b0;
      pwrite = 1'b0;
    end
  endtask

  task apb_rd;
    input [15:0]a;
    output [31:0]d;
    begin
      @(negedge clk);
      psel = 1'b1;
      pwrite = 1'b0;
      paddr = a;
      pstrb = 4'hF;
      @(negedge clk);
      penable = 1'b1;
      @(posedge clk);
      d = prdata;          //sample in the access cycle, before the fifo pop takes effect
      @(negedge clk);
      penable = 1'b0;
      psel = 1'b0;
    end
  endtask

  task apb_wr_div;
    input [15:0]d;
    begin
      @(negedge clk);
      psel = 1'b1;
      pwrite = 1'b1;
      paddr = 16'h8;
      pwdata = {16'h0, d};
      pstrb = 4'hF;
      @(negedge clk);
      penable = 1'b1;
      @(posedge clk);
      @(negedge clk);
      penable = 1'b0;
      psel = 1'b0;
      pwrite = 1'b0;
    end
  endtask

  task uart_send;
    input [7:0]d;
    integer i;
    begin
      rxd_drv = 1'b0;
      #tb_bit;
      for (i = 0; i < 8; i = i + 1) begin
        rxd_drv = d[i];
        #tb_bit;
      end
      rxd_drv = 1'b1;
      #tb_bit;
    end
  endtask

  task uart_get;
    output [7:0]d;
    integer i;
    begin
      #(tb_bit/2);
      d = 8'h0;
      for (i = 0; i < 8; i = i + 1) begin
        #tb_bit;
        d[i] = txd;
      end
      #tb_bit;
      if (txd !== 1'b1) begin
        errs = errs + 1;
        $display("  [FAIL] stop bit=%b", txd);
      end
    end
  endtask

  reg [31:0]rv;
  reg [7:0]rb;
  integer i;

  initial begin
    psel = 0;
    penable = 0;
    pwrite = 0;
    paddr = 0;
    pwdata = 0;
    pstrb = 4'hF;
    rxd_drv = 1'b1;
    loop_en = 0;
    errs = 0;
    tb_bit = 8680;
    reset_n = 0;
    #100;
    reset_n = 1;
    #50;

    $display("==== UART TB START ====");

    //case1 tx single byte
    apb_wr_tx(32'h00000055);
    apb_rd(16'h0004, rv);
    if (rv[0] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c1 busy=%b", rv[0]);
    end
    uart_get(rb);
    if (rb !== 8'h55) begin
      errs = errs + 1;
      $display("  [FAIL] c1 tx=%h", rb);
    end
    #(tb_bit);
    apb_rd(16'h0004, rv);
    if (rv[0] !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c1 busy end=%b", rv[0]);
    end

    //case2 loopback tx to rx
    loop_en = 1;
    apb_wr_tx(32'h000000C3);
    uart_get(rb);
    if (rb !== 8'hC3) begin
      errs = errs + 1;
      $display("  [FAIL] c2 tx=%h", rb);
    end
    #(tb_bit);
    apb_rd(16'h0004, rv);
    if (rv[1] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c2 vld=%b", rv[1]);
    end
    if (irq !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c2 irq=%b", irq);
    end
    apb_rd(16'h0000, rv);
    if (rv[7:0] !== 8'hC3) begin
      errs = errs + 1;
      $display("  [FAIL] c2 rx=%h", rv[7:0]);
    end
    apb_rd(16'h0004, rv);
    if (rv[1] !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c2 vld clear=%b", rv[1]);
    end
    if (irq !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c2 irq clear=%b", irq);
    end
    loop_en = 0;

    //case3 rx from external
    uart_send(8'h36);
    #(tb_bit);
    apb_rd(16'h0004, rv);
    if (rv[1] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c3 vld=%b", rv[1]);
    end
    apb_rd(16'h0000, rv);
    if (rv[7:0] !== 8'h36) begin
      errs = errs + 1;
      $display("  [FAIL] c3 rx=%h", rv[7:0]);
    end

    //case4 rx buffering (fifo): both bytes kept in order, no overrun
    uart_send(8'h11);
    uart_send(8'h22);
    apb_rd(16'h0004, rv);
    if (rv[2] !== 1'b0 || rv[1] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c4 st=%b", rv[4:0]);
    end
    apb_rd(16'h0000, rv);
    if (rv[7:0] !== 8'h11) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rx1=%h", rv[7:0]);
    end
    apb_rd(16'h0000, rv);
    if (rv[7:0] !== 8'h22) begin
      errs = errs + 1;
      $display("  [FAIL] c4 rx2=%h", rv[7:0]);
    end
    apb_rd(16'h0004, rv);
    if (rv[1] !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c4 vld clear=%b", rv[1]);
    end

    //case4b divider register: switch to 1Mbps (div=50)
    apb_wr_div(16'd50);
    apb_rd(16'h0008, rv);
    if (rv[15:0] !== 16'd50) begin
      errs = errs + 1;
      $display("  [FAIL] c4b div=%h", rv[15:0]);
    end
    tb_bit = 1000;

    //case4c loopback at 1Mbps
    loop_en = 1;
    apb_wr_tx(32'h000000A5);
    uart_get(rb);
    if (rb !== 8'hA5) begin
      errs = errs + 1;
      $display("  [FAIL] c4c tx=%h", rb);
    end
    #(tb_bit);
    apb_rd(16'h0000, rv);
    if (rv[7:0] !== 8'hA5) begin
      errs = errs + 1;
      $display("  [FAIL] c4c rx=%h", rv[7:0]);
    end
    loop_en = 0;

    //case4d true overrun: 17 bytes back to back, the 17th is dropped
    for (i = 0; i < 17; i = i + 1)
      uart_send(8'h40 + i[7:0]);
    apb_rd(16'h0004, rv);
    if (rv[2] !== 1'b1 || rv[4] !== 1'b1) begin
      errs = errs + 1;
      $display("  [FAIL] c4d ovr/full=%b", rv[4:0]);
    end
    for (i = 0; i < 16; i = i + 1) begin
      apb_rd(16'h0000, rv);
      if (rv[7:0] !== (8'h40 + i[7:0])) begin
        errs = errs + 1;
        $display("  [FAIL] c4d rx[%0d]=%h", i, rv[7:0]);
      end
    end
    apb_rd(16'h0004, rv);
    if (rv[1] !== 1'b0) begin
      errs = errs + 1;
      $display("  [FAIL] c4d empty=%b", rv[1]);
    end

    //case5 divider readback (434 = 50MHz/115200) and reserved area zero
    tb_bit = 8680;
    apb_wr_div(16'd434);
    apb_rd(16'h0008, rv);
    if (rv[15:0] !== 16'd434) begin
      errs = errs + 1;
      $display("  [FAIL] c5 div=%h", rv[15:0]);
    end
    apb_rd(16'h000C, rv);
    if (rv !== 32'h0) begin
      errs = errs + 1;
      $display("  [FAIL] c5 rsrv=%h", rv);
    end

    if (errs == 0) begin
      $display("");
      $display("==== UART ALL PASS ====");
    end else begin
      $display("");
      $display("==== UART FAIL: %0d ====", errs);
    end
    $finish;
  end

  //watchdog
  initial begin
    #3_000_000;
    $display("");
    $display("==== UART TIMEOUT ====");
    $finish;
  end

endmodule
