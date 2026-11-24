`timescale 1ns/1ps

//Run the real CPU benchmark with UART emission disabled in a dedicated test
//firmware. All memory traffic, DMA, FIR computation and comparisons stay live.
module tb_soc_perf #(
  parameter integer P_DATA_DW = 128,
  parameter integer P_CPU_HZ = 70270270,
  parameter integer P_LATENCY = 0,
  parameter integer P_INJECT_ERROR = 0
) ();
  reg clk = 0, clk_fast = 0, reset_n = 0;
  always #(500000000.0/P_CPU_HZ) clk = ~clk;
  always #3.846 clk_fast = ~clk_fast;
  wire txd, lockup;
  soc_top_dual64 #(.P_DATA_DW(P_DATA_DW), .P_SCHED_EN(P_LATENCY)) dut (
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

  integer dtick=0,lrun=0,first_ar=-1,last_in_b=-1,fstart=-1,last_out=-1,fdone=-1,out_ar=-1;
  integer phase=0, wbytes=0;
  reg [31:0] mon_addr = 0;
  reg mon_we = 0;
  reg [7:0] ch;
  reg [1023:0] line_text = 0;
  reg [7:0] chars[0:127];
  integer col = 0, burst_passes = 0, n, latency_passes=0;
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
        if (P_LATENCY && line_text == "LATENCY PASS") latency_passes=latency_passes+1;
        if (P_LATENCY && line_text == "LATENCY DONE") begin
          if (latency_passes!=2 || lrun!=2) $fatal(1,"Missing latency runs");
          $display("==== SOC LATENCY ALL PASS ====");$finish;
        end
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

  always @(posedge clk_fast) begin
    dtick=dtick+1;
    if (P_LATENCY && reset_n) begin
      if (dut.dma6_inst0.m_arvalid && dut.dma6_inst0.m_arready) begin
        if (dut.dma6_inst0.m_araddr==32'hd800) begin
          first_ar=dtick;phase=1;wbytes=0;last_in_b=-1;fstart=-1;last_out=-1;fdone=-1;out_ar=-1;
        end
        if (dut.dma6_inst0.m_araddr==32'h40000800) begin out_ar=dtick;phase=2;wbytes=0;end
      end
      if (dut.fir_wrap_inst0.start_d && !dut.fir_wrap_inst0.busy_r) fstart=dtick;
      if (dut.fir_wrap_inst0.out_fire) last_out=dtick;
      if (dut.fir_wrap_inst0.done_pulse) fdone=dtick-1;
      if (dut.dma6_inst0.m_wvalid && dut.dma6_inst0.m_wready) wbytes=wbytes+P_DATA_DW/8;
      if (dut.dma6_inst0.m_bvalid && dut.dma6_inst0.m_bready) begin
        if (phase==1) last_in_b=dtick;
        if (phase==2 && wbytes==512) begin
          if (!(first_ar<last_in_b && last_in_b<fstart && fstart<last_out && last_out<fdone && fdone<out_ar))
            $fatal(1,"Latency event ordering");
          lrun=lrun+1;phase=0;
          $display("LATENCY TRACE run=%0d first_ar=%0d in_last_b=%0d fir_accept=%0d last_out=%0d fir_done=%0d out_first_ar=%0d out_last_b=%0d total=%0d",lrun,first_ar,last_in_b,fstart,last_out,fdone,out_ar,dtick,dtick-first_ar);
        end
      end
    end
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

module tb_soc_latency; tb_soc_perf #(.P_LATENCY(1)) test(); endmodule

module tb_soc_latency72; tb_soc_perf #(.P_LATENCY(1),.P_CPU_HZ(72222222)) test(); endmodule

module tb_soc_latency71; tb_soc_perf #(.P_LATENCY(1),.P_CPU_HZ(71724138)) test(); endmodule
