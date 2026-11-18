`timescale 1ns/1ps

//64-bit data plane system TB: same firmware as tb_soc_top_dual (PACK layout, byte-stream
//compatible), but SRAM/FIR are 64b (P_DW=64) fed by axi_merge64 (CPU 32b lane traffic +
//64b DMA), and the DMA master runs P_MDW=64.
module tb_soc_top_dual64 #(
  parameter integer P_FIR_SPC = 4,
  parameter integer P_DATA_DW = 64,
  parameter integer P_CPU_HZ = 70270270,
  parameter integer P_SCHED_EN = 0          //1 = instantiate the P05 block scheduler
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

  always #(500000000.0/P_CPU_HZ) clk = ~clk;
  always #3.846  clk_fast = ~clk_fast; //data domain 130MHz

  reg rxd_pc;
  wire txd_pc;
  wire lockup;

  soc_top_dual64 #(
    .P_FIR_SPC(P_FIR_SPC),
    .P_DATA_DW(P_DATA_DW),
    .P_SCHED_EN(P_SCHED_EN)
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
  reg scheduler_done;
  reg [7:0]rb;
  reg [7:0]line [0:127];
  reg [31:0]e_val;
  reg e_found;
  integer lcol;
  integer msgs;
  integer i;
  integer j;
  integer jj;
  integer k;
  reg [2047:0] firmware_file;
  integer expected_stream_samples;
  integer print_base;
  integer ab_test;
  integer ab_lines = 0;
  integer stream_ar_count = 0, stream_aw_count = 0;

  //The new native-width stream must not silently fall back to narrow beats.
  always @(posedge clk_fast) begin
    if (reset_n && msgs == 5 && expected_stream_samples != 0) begin
      if (soc_top_inst0.dma6_inst0.m_arvalid && soc_top_inst0.dma6_inst0.m_arready) begin
        stream_ar_count = stream_ar_count + 1;
        if (soc_top_inst0.dma6_inst0.m_arsize != $clog2(P_DATA_DW/8))
          $fatal(1, "Stream AR is not native width");
      end
      if (soc_top_inst0.dma6_inst0.m_awvalid && soc_top_inst0.dma6_inst0.m_awready) begin
        stream_aw_count = stream_aw_count + 1;
        if (soc_top_inst0.dma6_inst0.m_awsize != $clog2(P_DATA_DW/8))
          $fatal(1, "Stream AW is not native width");
      end
    end
  end

  //firmware preload: fw.mem is 32-bit lines; pair them into 64-bit SRAM words
  reg [31:0] fwimg [0:16383];
  initial begin
    $display("==== SOC TOP 64 TB START ====");
    #1;
    //bram power-up value is 0 on xilinx fpga; zero everything so regions
    //beyond the firmware image stay defined (matches the 32b dual TB behavior)
    for (i = 0; i < 65536/(P_DATA_DW/8); i = i + 1)
      soc_top_inst0.axi_sram_ctrl_inst0.mem[i] = 0;
    for (i = 0; i < 16384; i = i + 1)
      fwimg[i] = 32'h0;
    firmware_file = "E:/ICT/src/firmware/fw.mem";
    if ($value$plusargs("fw=%s", firmware_file)) begin end
    ab_test = $test$plusargs("ab_test");
    print_base = 8192;
    if ($value$plusargs("print_base=%d", print_base)) begin end
    expected_stream_samples = 0;
    if ($value$plusargs("stream_samples=%d", expected_stream_samples)) begin end
    $readmemh(firmware_file, fwimg);
    for (i = 0; i < 65536/(P_DATA_DW/8); i = i + 1)
      for (j = 0; j < P_DATA_DW/32; j = j + 1)
        soc_top_inst0.axi_sram_ctrl_inst0.mem[i][32*j +: 32] = fwimg[(P_DATA_DW/32)*i+j];
    $display("mem[0]=%h (expect 0000004100010000)",
             soc_top_inst0.axi_sram_ctrl_inst0.mem[0]);
    //Guard against a wrong-width firmware image (e.g. passing fw128.mem here):
    //the 32-bit reader above needs one 32-bit word per line. A 128-bit image
    //puts 0x...0400 garbage into the stack-pointer slot and breaks boot.
    if (soc_top_inst0.axi_sram_ctrl_inst0.mem[0][31:0] !== 32'h0001_0000) begin
      $display("==== SOC TOP BAD FW IMAGE: mem[0][31:0]=%h (need 00010000 SP)",
               soc_top_inst0.axi_sram_ctrl_inst0.mem[0][31:0]);
      $display("     use the 32-bit fw.mem, not fw64.mem/fw128.mem");
      $finish;
    end
    if (!soc_top_inst0.axi_sram_ctrl_inst0.mem[0][32]) begin
      $display("==== SOC TOP BAD FW IMAGE: reset vector not thumb (bit0=0)");
      $finish;
    end
  end

  //diagnostics: lockup + periodic progress during the demo wait
  reg lockup_seen;
  always @(posedge clk) begin
    if (lockup && !lockup_seen) begin
      lockup_seen = 1'b1;
      $display("  [MON] M0 LOCKUP at t=%0t haddr=%h", $time, soc_top_inst0.haddr);
    end
  end

  //pseudo printf monitor + fir demo line checker
  always @(posedge clk) begin
    if (mon_we && (mon_addr[31:12] == (print_base >> 12))) begin
      ch = soc_top_inst0.hwdata[8*mon_addr[1:0] +: 8];
      if (ch == 8'h0) begin
        repeat (32) @(posedge clk);
        if (ab_test) begin
          if (lcol >= 3 && {line[0],line[1],line[2]} == "AB ") ab_lines = ab_lines + 1;
          if (lcol >= 7 && {line[0],line[1],line[2],line[3],line[4],line[5],line[6]} == "AB FAIL")
            $fatal(1, "Matched scheduler comparison failed");
          if (lcol >= 7 && {line[0],line[1],line[2],line[3],line[4],line[5],line[6]} == "AB PASS") begin
            if (ab_lines != 5) $fatal(1, "Missing AB measurements");
            $display("==== SOC SCHED AB ALL PASS ====");
            $finish;
          end
        end else begin
        //P05 sched image: no regular demos, finish as soon as the scheduler
        //self-test prints its verdict (keeps the simulation short).
        if (P_SCHED_EN && (lcol >= 5) &&
            ({line[0],line[1],line[2],line[3],line[4]} === "SCHED")) begin
          if ((lcol == 2) && (line[0] === "S") && (line[1] === " ")) begin
            //core-side truth: was a coefficient bank committed and what does it hold?
            $display("  [CORE] act_valid=%b bank=%b c0_2=%h c1_2=%h hist0=%h",
                     soc_top_inst0.fir_wrap_inst0.u_fir.g_core_quad.u_fixed_core.r_active_valid,
                     soc_top_inst0.fir_wrap_inst0.u_fir.g_core_quad.u_fixed_core.r_active_bank,
                     soc_top_inst0.fir_wrap_inst0.u_fir.g_core_quad.u_fixed_core.r_coeff_0[2],
                     soc_top_inst0.fir_wrap_inst0.u_fir.g_core_quad.u_fixed_core.r_coeff_1[2],
                     soc_top_inst0.fir_wrap_inst0.u_fir.g_core_quad.u_fixed_core.r_hist_0[0]);
          end
          if ((lcol >= 10) &&
              ({line[0],line[1],line[2],line[3],line[4],line[5],line[6],line[7],line[8],line[9]} === "SCHED PASS")) begin
            if (errs != 0) $fatal(1, "Scheduler completed after prior boot errors");
            scheduler_done = 1;
            if (!demo_done) begin
              $display("==== SOC SCHED SELFTEST ALL PASS ====");
              $finish;
            end
          end
          if ((lcol >= 10) &&
              ({line[0],line[1],line[2],line[3],line[4],line[5],line[6],line[7],line[8],line[9]} === "SCHED FAIL")) begin
            $display("");
            $display("==== SOC TOP FAIL: SCHED ====");
            $finish;
          end
          $display("  [SCHED] %0d bytes", lcol);
        end
        else if (!hello_done) begin
          if (soc_top_inst0.axi_sram_ctrl_inst0.mem[print_base/(P_DATA_DW/8)][31:0] === 32'h6C6C6548 &&
              soc_top_inst0.axi_sram_ctrl_inst0.mem[print_base/(P_DATA_DW/8)][63:32] === 32'h0000006F) begin
            $display("");
            $display("HELLO OK: bridge + crossbar + merge64 + 64b sram");
          end
          else begin
            $display("");
            $display("HELLO FAIL: mem[1024]=%h",
                     soc_top_inst0.axi_sram_ctrl_inst0.mem[1024]);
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
          if (expected_stream_samples != 0) begin
            if (stream_ar_count != 16 || stream_aw_count != 16)
              $fatal(1, "Expected 16 native-width DMA copies, AR=%0d AW=%0d", stream_ar_count, stream_aw_count);
            $display("STREAM AXI DW=%0d AR=%0d AW=%0d: native width verified",
                     P_DATA_DW, stream_ar_count, stream_aw_count);
          end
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
          //P05: the scheduler self-test firmware prints its own lines after the
          //demo block; accept them in sched builds instead of failing 'extra'.
          if (P_SCHED_EN && (lcol >= 5) &&
              ({line[0],line[1],line[2],line[3],line[4]} === "SCHED")) begin
            if ((lcol >= 10) &&
                ({line[0],line[1],line[2],line[3],line[4],line[5],line[6],line[7],line[8],line[9]} === "SCHED PASS"))
              $display("  [OK] SCHED PASS");
            else
              $display("  [SCHED] %0d bytes", lcol);
          end else begin
            errs = errs + 1;
            $display("  [FAIL] extra message after demo");
          end
        end
        end
        msgs = msgs + 1;
        lcol = 0;
      end
      else begin
        if (lcol < 128)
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
    scheduler_done = 0;
    msgs = 0;
    lcol = 0;
    errs = 0;
    @(posedge reset_n);
    while (!hello_done) @(posedge clk);
    $display("");
    $display("FIR demo test:");

    k = 0;
    while (!demo_done && (k < 2000000)) begin
      @(posedge clk);
      k = k + 1;
      if ((k == 100000) || (k == 200000) || (k == 300000) || (k == 500000) || (k == 1000000)) begin
        $display("");
        $display("  [MON] t=%0t k=%0d haddr=%h lockup=%b msgs=%0d", $time, k, soc_top_inst0.haddr, lockup, msgs);
        $display("    m0: arst=%0d rd_busy=%b rib=%b rr=%b rvd=%b", soc_top_inst0.axi_merge64_sram.ar_st,
                 soc_top_inst0.axi_merge64_sram.rd_busy, soc_top_inst0.axi_merge64_sram.rd_is_b,
                 soc_top_inst0.axi_merge64_sram.rd_rr, soc_top_inst0.axi_merge64_sram.rd_grant_a || soc_top_inst0.axi_merge64_sram.rd_grant_b);
        $display("    m0A: arv=%b arr=%b ad=%b | m0B: arv=%b arr=%b bd=%b rv=%b rrdy=%b rl=%b | m0S: arv=%b arr=%b rv=%b rrdy=%b rl=%b",
                 soc_top_inst0.axi_merge64_sram.a_arvalid, soc_top_inst0.axi_merge64_sram.a_arready, soc_top_inst0.axi_merge64_sram.a_ardone,
                 soc_top_inst0.axi_merge64_sram.b_arvalid, soc_top_inst0.axi_merge64_sram.b_arready, soc_top_inst0.axi_merge64_sram.b_ardone,
                 soc_top_inst0.axi_merge64_sram.b_rvalid, soc_top_inst0.axi_merge64_sram.b_rready, soc_top_inst0.axi_merge64_sram.b_rlast,
                 soc_top_inst0.axi_merge64_sram.s_arvalid, soc_top_inst0.axi_merge64_sram.s_arready,
                 soc_top_inst0.axi_merge64_sram.s_rvalid, soc_top_inst0.axi_merge64_sram.s_rready, soc_top_inst0.axi_merge64_sram.s_rlast);
        $display("    dma-rd: rd_st=%0d e_rb=%0d e_rleft=%0d e_rcnt=%0d rp=%0d wp=%0d | dma-wr: wr_st=%0d e_wb=%0d e_wleft=%0d e_wcnt=%0d",
                 soc_top_inst0.dma6_inst0.rd_st, soc_top_inst0.dma6_inst0.e_rb, soc_top_inst0.dma6_inst0.e_rleft,
                 soc_top_inst0.dma6_inst0.e_rcnt, soc_top_inst0.dma6_inst0.rp, soc_top_inst0.dma6_inst0.wp,
                 soc_top_inst0.dma6_inst0.wr_st, soc_top_inst0.dma6_inst0.e_wb, soc_top_inst0.dma6_inst0.e_wleft, soc_top_inst0.dma6_inst0.e_wcnt);
      end
    end
    if (!demo_done) begin
      errs = errs + 1;
      $display("  [FAIL] demo timeout (finishing early for debug)");
      $finish;
    end
    if (!demo_done) begin
      errs = errs + 1;
      $display("  [FAIL] demo timeout");
    end

    $display("");
    if (P_SCHED_EN) begin
      while (!scheduler_done) @(posedge clk);
      $display("  [OK] scheduler boot self-check completed");
    end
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

  //watchdog (relaxed: the 64b merge adds a few cycles per CPU access)
  initial begin
    #120_000_000;
    $display("");
    $display("==== SOC TOP TIMEOUT ====");
    $finish;
  end

endmodule

module tb_soc_top_dual128;
  tb_soc_top_dual64 #(.P_DATA_DW(128)) test();
endmodule

//P05 system case: identical to soc128 but with the block scheduler instantiated.
//Requires the -SchedTest firmware (firmware_P05/fw.mem) so sched_demo runs at boot.
module tb_soc_top_dual128_sched;
  tb_soc_top_dual64 #(.P_DATA_DW(128), .P_SCHED_EN(1)) test();
endmodule
