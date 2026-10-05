`timescale 1ns/1ps

module tb_soc_top_dual #(
  parameter integer P_FIR_SPC = 2
) ();

  reg clk;
  reg clk_fast;
  reg reset_n;
  integer errs;

  initial begin
    clk = 0;
    clk_fast = 0;
    reset_n = 0;
    #100;
    reset_n = 1;
  end

  always #7.1428 clk = ~clk;          //cpu domain 70MHz
  always #3.846  clk_fast = ~clk_fast; //data domain 130MHz

  reg rxd_pc;
  wire txd_pc;
  wire lockup;

  soc_top_dual #(
    .P_FIR_SPC(P_FIR_SPC)
  ) soc_top_inst0 (
    .clk(clk),
    .clk_fast(clk_fast),
    .reset_n(reset_n),
    .uart_rxd(rxd_pc),
    .uart_txd(txd_pc),
    .lockup(lockup)
  );

  reg [31:0]mon_addr;
  reg mon_we;
  reg [7:0]ch;
  reg hello_done;
  reg demo_done;
  reg irq_seen;
  reg [7:0]rb;
  reg [7:0]line [0:31];
  reg [31:0]e_val;
  reg e_found;
  integer lcol;
  integer msgs;
  integer i;
  integer j;
  integer jj;
  integer k;

  //firmware preload
  initial begin
    $display("==== SOC TOP TB START ====");
    #1;
    //bram power-up value is 0 on xilinx fpga
    for (i = 0; i < 16384; i = i + 1)
      soc_top_inst0.axi_sram_ctrl_inst0.mem[i] = 32'h0;
    $readmemh("E:/ICT/src/firmware/fw.mem", soc_top_inst0.axi_sram_ctrl_inst0.mem);
    $display("mem[0]=%h (expect 00010000)  mem[1]=%h (expect 00000041)",
             soc_top_inst0.axi_sram_ctrl_inst0.mem[0], soc_top_inst0.axi_sram_ctrl_inst0.mem[1]);
  end

  //pseudo printf monitor + fir demo line checker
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
        else if (msgs <= 3) begin
          //FIR N=xxx err=yyy (msgs = 1,2,3)
          e_found = 0;
          e_val = 0;
          for (j = 0; j < lcol; j = j + 1) begin
            if ((j + 3 < lcol) && (line[j] == 8'h65) && (line[j+1] == 8'h72) &&
                (line[j+2] == 8'h72) && (line[j+3] == 8'h3D)) begin
              e_found = 1;
              jj = j + 4;
              while ((jj < lcol) && (line[jj] >= 8'h30) && (line[jj] <= 8'h39)) begin
                e_val = e_val * 10 + (line[jj] - 8'h30);
                jj = jj + 1;
              end
            end
          end
          if (!e_found || (e_val > 32)) begin
            errs = errs + 1;
            $display("  [FAIL] FIR msg%0d: err=%0d > 32 or missing", msgs, e_val);
          end
          else
            $display("  [OK] FIR msg%0d err=%0d (<=32)", msgs, e_val);
        end
        else if (msgs == 4) begin
          if ((lcol >= 13) &&
              ({line[0],line[1],line[2],line[3],line[4],line[5],line[6],
                line[7],line[8],line[9],line[10],line[11],line[12]} === "FIR DEMO PASS"))
            $display("  [OK] FIR DEMO PASS");
          else begin
            errs = errs + 1;
            $display("  [FAIL] last line is not 'FIR DEMO PASS' (len=%0d)", lcol);
          end
        end
        else if (msgs == 5) begin
          //STREAM cyc=NNN perblk=NN
          e_found = 0;
          e_val = 0;
          for (j = 0; j < lcol; j = j + 1) begin
            if ((j + 3 < lcol) && (line[j] == 8'h63) && (line[j+1] == 8'h79) &&
                (line[j+2] == 8'h63) && (line[j+3] == 8'h3D)) begin
              e_found = 1;
              jj = j + 4;
              while ((jj < lcol) && (line[jj] >= 8'h30) && (line[jj] <= 8'h39)) begin
                e_val = e_val * 10 + (line[jj] - 8'h30);
                jj = jj + 1;
              end
            end
          end
          if (!e_found || (e_val == 0) || (e_val > 30000000)) begin
            errs = errs + 1;
            $display("  [FAIL] stream cyc line bad (val=%0d)", e_val);
          end
          else
            $display("  [OK] STREAM cyc=%0d", e_val);
        end
        else if (msgs == 6) begin
          //STREAM err=0 must be 0
          e_found = 0;
          e_val = 0;
          for (j = 0; j < lcol; j = j + 1) begin
            if ((j + 3 < lcol) && (line[j] == 8'h65) && (line[j+1] == 8'h72) &&
                (line[j+2] == 8'h72) && (line[j+3] == 8'h3D)) begin
              e_found = 1;
              jj = j + 4;
              while ((jj < lcol) && (line[jj] >= 8'h30) && (line[jj] <= 8'h39)) begin
                e_val = e_val * 10 + (line[jj] - 8'h30);
                jj = jj + 1;
              end
            end
          end
          if (!e_found || (e_val != 0)) begin
            errs = errs + 1;
            $display("  [FAIL] STREAM err=%0d (expect 0)", e_val);
          end
          else
            $display("  [OK] STREAM err=0");
        end
        else if (msgs == 7) begin
          if ((lcol >= 12) &&
              ({line[0],line[1],line[2],line[3],line[4],line[5],line[6],
                line[7],line[8],line[9],line[10]} === "STREAM PASS"))
            $display("  [OK] STREAM PASS");
          else begin
            errs = errs + 1;
            $display("  [FAIL] last line is not 'STREAM PASS' (len=%0d)", lcol);
          end
          demo_done = 1;
        end
        else begin
          errs = errs + 1;
          $display("  [FAIL] extra message after demo");
        end
        msgs = msgs + 1;
        lcol = 0;
      end
      else begin
        if (lcol < 32)
          line[lcol] = ch;
        lcol = lcol + 1;
        $write("%c", ch);
      end
    end
  end

  always @(posedge clk) begin
    mon_addr <= soc_top_inst0.haddr;
    mon_we <= soc_top_inst0.hready & soc_top_inst0.htrans[1] & soc_top_inst0.hwrite;
  end

  //uart irq check
  always @(posedge clk)
    if (soc_top_inst0.irq_bus[6]) irq_seen = 1'b1;

  localparam TB_BIT = 8672;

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
    demo_done = 0;
    irq_seen = 0;
    msgs = 0;
    lcol = 0;
    errs = 0;
    @(posedge reset_n);
    while (!hello_done) @(posedge clk);
    $display("");
    $display("FIR demo test:");

    k = 0;
    while (!demo_done && (k < 2500000)) begin
      @(posedge clk);
      k = k + 1;
    end
    if (!demo_done) begin
      errs = errs + 1;
      $display("  [FAIL] demo timeout");
    end

    $display("");
    $display("UART echo test:");

    //wait for the boot UART log to fully drain: txd must stay high for >1 char time
    i = 0;
    while (i == 0) begin
      while (txd_pc !== 1'b1) @(posedge clk);
      i = 1;
      for (j = 0; j < 14000; j = j + 1) begin
        @(posedge clk);
        if (txd_pc !== 1'b1) i = 0;
      end
    end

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

  //lockup trap: catches 1 and x (undriven core)
  always @(posedge clk)
    if (reset_n && (lockup !== 1'b0)) begin
      $display("");
      $display("==== SOC TOP LOCKUP (val=%b) at %0t ====", lockup, $time);
      $finish;
    end

  //watchdog
  initial begin
    #20_000_000;
    $display("");
    $display("==== SOC TOP TIMEOUT ====");
    $finish;
  end

endmodule
