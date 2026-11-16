`timescale 1ns/1ps

//Run the real CPU benchmark with UART emission disabled in a dedicated test
//firmware. All memory traffic, DMA, FIR computation and comparisons stay live.
module tb_soc_perf #(
  parameter integer P_DATA_DW = 128,
  parameter integer P_INJECT_ERROR = 0
) ();
  reg clk = 0, clk_fast = 0, reset_n = 0;
  always #(500000000.0/70270270) clk = ~clk;
  always #3.846 clk_fast = ~clk_fast;
  wire txd, lockup;
  soc_top_dual64 #(.P_DATA_DW(P_DATA_DW)) dut (
    .clk(clk), .clk_fast(clk_fast), .reset_n(reset_n),
    .uart_rxd(1'b1), .uart_txd(txd), .lockup(lockup)
  );

  reg [2047:0] firmware_file;
  reg [31:0] fwimg[0:16383];
  integer i, j;
  initial begin
    firmware_file = "";
    if (!$value$plusargs("fw=%s", firmware_file)) $fatal(1, "Missing perf-test firmware");
    for (i=0; i<16384; i=i+1) fwimg[i]=0;
    $readmemh(firmware_file, fwimg);
    for (i=0; i<65536/(P_DATA_DW/8); i=i+1)
      for (j=0; j<P_DATA_DW/32; j=j+1)
        dut.axi_sram_ctrl_inst0.mem[i][32*j +: 32] = fwimg[(P_DATA_DW/32)*i+j];
    #100; reset_n=1;
  end

  reg [31:0] mon_addr = 0;
  reg mon_we = 0;
  reg [7:0] ch;
  reg [1023:0] line_text = 0;
  reg [7:0] chars[0:127];
  integer col = 0, burst_passes = 0, n;
  reg core_pass = 0, e2e_pass = 0;
  reg tampered = 0, verify_failure_seen = 0;
  reg expected_failure_line;
  initial begin
    if (P_INJECT_ERROR) begin
      wait(reset_n);
      wait(dut.dma6_inst0.st_done[0]);
      @(negedge clk_fast);
      dut.axi_sram_ctrl_inst0.mem[32'hA000/(P_DATA_DW/8)][31:0] =
        dut.axi_sram_ctrl_inst0.mem[32'hA000/(P_DATA_DW/8)][31:0] ^ 32'h1;
      tampered=1;
      $display("[injected] changed one destination bit after first DMA completion");
    end
  end
  always @(posedge clk) begin
    mon_addr <= dut.haddr;
    mon_we <= dut.hready & dut.htrans[1] & dut.hwrite;
    if (reset_n && lockup !== 1'b0) $fatal(1, "CPU lockup");
    if (mon_we && mon_addr[31:12] == 20'h00002) begin
      ch = dut.hwdata[8*mon_addr[1:0] +: 8];
      if (ch == 0) begin
        $display("%0s", line_text);
        expected_failure_line = P_INJECT_ERROR && tampered &&
            line_text == "  BURST1 (single)  FAIL";
        if (expected_failure_line) verify_failure_seen=1;
        for (n=0; n<col-3; n=n+1)
          if ({chars[n],chars[n+1],chars[n+2],chars[n+3]} == "FAIL" && !expected_failure_line)
            $fatal(1, "Firmware benchmark failure");
        if (col >= 7 && {chars[0],chars[1],chars[2],chars[3],chars[4],chars[5],chars[6]} == "  BURST") begin
          if (!expected_failure_line) begin
            if (line_text[31:0] != "PASS") $fatal(1, "Burst benchmark did not pass");
            burst_passes = burst_passes + 1;
          end
        end
        if (line_text == "FIR RETRIGGER PASS") core_pass=1;
        if (line_text == "FIR E2E PASS") e2e_pass=1;
        if (line_text == "PERF DONE") begin
          if (P_INJECT_ERROR) $fatal(1, "Corruption was not rejected");
          if (burst_passes != 4 || !core_pass || !e2e_pass)
            $fatal(1, "Missing benchmark checks: bursts=%0d core=%0d e2e=%0d", burst_passes, core_pass, e2e_pass);
          $display("==== SOC PERF ALL PASS DW=%0d ====", P_DATA_DW);
          $finish;
        end
        if (line_text == "PERF ABORT") begin
          if (!P_INJECT_ERROR || !verify_failure_seen || burst_passes != 0)
            $fatal(1, "Unexpected benchmark abort");
          $display("==== SOC PERF CORRUPT ALL PASS ====");
          $finish;
        end
        col=0; line_text=0;
      end else if (ch != 8'h0A) begin
        if (col >= 128) $fatal(1, "Print line too long");
        chars[col]=ch; col=col+1;
        line_text={line_text[1015:0],ch};
      end
    end
  end

  always @(posedge clk_fast) begin
    if (reset_n && dut.dma6_inst0.m_arvalid && dut.dma6_inst0.m_arready &&
        dut.dma6_inst0.m_arsize != $clog2(P_DATA_DW/8))
      $fatal(1, "Perf read did not use native beat width");
    if (reset_n && dut.dma6_inst0.m_awvalid && dut.dma6_inst0.m_awready &&
        dut.dma6_inst0.m_awsize != $clog2(P_DATA_DW/8))
      $fatal(1, "Perf write did not use native beat width");
  end

  initial begin
    #50_000_000;
    $fatal(1, "SOC PERF TIMEOUT");
  end
endmodule

module tb_soc_perf64;
  tb_soc_perf #(.P_DATA_DW(64)) test();
endmodule

module tb_soc_perf_corrupt;
  tb_soc_perf #(.P_INJECT_ERROR(1)) test();
endmodule
