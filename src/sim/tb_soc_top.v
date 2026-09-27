`timescale 1ns/1ps

module tb_soc_top;

  reg clk;
  reg reset_n;
  integer errs;

  initial begin
    clk = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  always #10 clk = ~clk;

  reg rxd_pc;
  wire txd_pc;
  wire lockup;

  soc_top soc_top_inst0 (
    .clk(clk),
    .reset_n(reset_n),
    .uart_rxd(rxd_pc),
    .uart_txd(txd_pc),
    .lockup(lockup)
  );

  reg [31:0]mon_addr;
  reg mon_we;
  reg [7:0]ch;
  reg hello_done;
  reg chain_done;
  reg irq_seen;
  reg [7:0]rb;
  integer i;
  integer k;
  integer acc;

  //firmware preload
  initial begin
    $display("==== SOC TOP TB START ====");
    #1;
    //bram power-up value is 0 on xilinx fpga
    for (i = 0; i < 16384; i = i + 1)
      soc_top_inst0.axi_sram_ctrl_inst0.mem[i] = 32'h0;
    $readmemh("E:/ICT/src/firmware/fw.mem", soc_top_inst0.axi_sram_ctrl_inst0.mem);
    $display("mem[0]=%h (expect 00010000)  mem[1]=%h (expect 00000009)",
             soc_top_inst0.axi_sram_ctrl_inst0.mem[0], soc_top_inst0.axi_sram_ctrl_inst0.mem[1]);
  end

  //pseudo printf monitor
  always @(posedge clk) begin
    if (mon_we && (mon_addr[31:12] == 20'h00002)) begin
      ch = soc_top_inst0.hwdata[8*mon_addr[1:0] +: 8];
      if (ch == 8'h0) begin
        repeat (32) @(posedge clk);
        if (!hello_done) begin
          if (soc_top_inst0.axi_sram_ctrl_inst0.mem[2048] === 32'h6C6C6548 && soc_top_inst0.axi_sram_ctrl_inst0.mem[2049] === 32'h0000006F) begin
            $display("");
            $display("HELLO OK: bridge + crossbar + sram_ctrl + true sram");
          end
          else begin
            $display("");
            $display("HELLO FAIL: mem[2048]=%h mem[2049]=%h",
                     soc_top_inst0.axi_sram_ctrl_inst0.mem[2048], soc_top_inst0.axi_sram_ctrl_inst0.mem[2049]);
            errs = errs + 1;
          end
          hello_done = 1;
        end
        else
          chain_done = 1;
      end
      else
        $write("%c", ch);
    end
  end

  always @(posedge clk) begin
    mon_addr <= soc_top_inst0.haddr;
    mon_we <= soc_top_inst0.hready & soc_top_inst0.htrans[1] & soc_top_inst0.hwrite;
  end

  //uart irq check
  always @(posedge clk)
    if (soc_top_inst0.irq_bus[6]) irq_seen = 1'b1;

  localparam TB_BIT = 8680;

  task uart_send;
    input [7:0]d;
    integer i;
    begin
      rxd_pc = 1'b0;
      #TB_BIT;
      for (i = 0; i < 8; i = i + 1) begin
        rxd_pc = d[i];
        #TB_BIT;
      end
      rxd_pc = 1'b1;
      #TB_BIT;
    end
  endtask

  task uart_get;
    output [7:0]d;
    integer i;
    begin
      @(negedge txd_pc);
      #(TB_BIT/2);
      d = 8'h0;
      for (i = 0; i < 8; i = i + 1) begin
        #TB_BIT;
        d[i] = txd_pc;
      end
      #TB_BIT;
    end
  endtask

  initial begin
    rxd_pc = 1'b1;
    hello_done = 0;
    chain_done = 0;
    irq_seen = 0;
    errs = 0;
    @(posedge reset_n);
    while (!hello_done) @(posedge clk);
    $display("");
    $display("FIR chain test:");

    k = 0;
    while (!chain_done && (k < 100000)) begin
      @(posedge clk);
      k = k + 1;
    end
    if (!chain_done) begin
      errs = errs + 1;
      $display("  [FAIL] chain timeout");
    end else begin
      //check sram result by prefix sums
      acc = 0;
      for (i = 0; i < 64; i = i + 1) begin
        if (i <= 81) acc = acc + ((i <= 40) ? (i + 1) : (82 - i));
        if (soc_top_inst0.axi_sram_ctrl_inst0.mem[3200 + i][15:0] !== acc[15:0]) begin
          errs = errs + 1;
          if (errs <= 10)
            $display("  [FAIL] out[%0d]=%0d expect %0d", i, soc_top_inst0.axi_sram_ctrl_inst0.mem[3200 + i][15:0], acc);
        end
      end
    end

    $display("");
    $display("UART echo test:");

    //byte1
    fork
      uart_send(8'h41);
      uart_get(rb);
    join
    if (rb !== 8'h41) begin
      errs = errs + 1;
      $display("  [FAIL] echo1=%h", rb);
    end

    //byte2
    fork
      uart_send(8'h55);
      uart_get(rb);
    join
    if (rb !== 8'h55) begin
      errs = errs + 1;
      $display("  [FAIL] echo2=%h", rb);
    end

    //byte3
    fork
      uart_send(8'h5A);
      uart_get(rb);
    join
    if (rb !== 8'h5A) begin
      errs = errs + 1;
      $display("  [FAIL] echo3=%h", rb);
    end

    //uart irq was wired through
    if (!irq_seen) begin
      errs = errs + 1;
      $display("  [FAIL] uart irq not seen");
    end

    if (errs == 0) begin
      $display("");
      $display("==== SOC TOP ALL PASS ====");
    end else begin
      $display("");
      $display("==== SOC TOP FAIL: %0d ====", errs);
    end
    $finish;
  end

  //lockup trap
  always @(posedge clk)
    if (lockup) begin
      $display("");
      $display("==== SOC TOP LOCKUP ====");
      $finish;
    end

  //watchdog
  initial begin
    #3_000_000;
    $display("");
    $display("==== SOC TOP TIMEOUT ====");
    $finish;
  end

endmodule
