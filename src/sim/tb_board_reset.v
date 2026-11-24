`timescale 1ns/1ps
// Real MMCME2/BUFG model: button reset must flush logic without stopping clocks.
module tb_board_reset #(parameter real P_CPU_DIVIDE=0.0);
  reg clk50=0, reset_n=0;
  always #10 clk50=~clk50;
  wire tx,led;
  soc_top_board64 #(.P_DATA_DW(128),.P_CLK_FAST_HZ(130000000),.P_SCHED_EN(1),.P_CPU_DIVIDE(P_CPU_DIVIDE)) dut(
    .clk50(clk50),.reset_n(reset_n),.uart_rxd(1'b1),.uart_txd(tx),.lockup(led));
  reg [31:0] fw32[0:16383];
  reg [1023:0] fw_file;
  integer i,cpu_edges=0,data_edges=0,c0,d0;
  always @(posedge dut.clk) cpu_edges=cpu_edges+1;
  always @(posedge dut.clk_fast) data_edges=data_edges+1;
  real cpu_t0, cpu_period, data_t0, data_period;
  initial begin
    wait(dut.locked===1'b1);
    repeat(3) @(posedge dut.clk);
    cpu_t0=$realtime; @(posedge dut.clk); cpu_period=$realtime-cpu_t0;
    if (cpu_period < ((P_CPU_DIVIDE==0.0 ? 18.5 : P_CPU_DIVIDE)/1.3)-0.01 ||
        cpu_period > ((P_CPU_DIVIDE==0.0 ? 18.5 : P_CPU_DIVIDE)/1.3)+0.01)
      $fatal(1,"MMCM CPU divider frequency mismatch");
    @(posedge dut.clk_fast);data_t0=$realtime;
    @(posedge dut.clk_fast);data_period=$realtime-data_t0;
    if (data_period<7.682 || data_period>7.702) $fatal(1,"Data clock changed");
    $display("CLOCK PERIOD cpu=%0.3fns data=%0.3fns",cpu_period,data_period);
  end
  initial begin
    for(i=0;i<16384;i=i+1) fw32[i]=0;
    if (!$value$plusargs("fw=%s",fw_file)) $fatal(1,"Board reset test needs fw.mem");
    $readmemh(fw_file,fw32);
    for(i=0;i<4096;i=i+1)
      dut.core_inst0.axi_sram_ctrl_inst0.mem[i]={fw32[4*i+3],fw32[4*i+2],fw32[4*i+1],fw32[4*i]};
    // Lock while the logic reset button is still held.
    wait(dut.locked===1'b1);
    repeat(8) @(posedge clk50);
    c0=cpu_edges;d0=data_edges;
    repeat(10) @(posedge clk50);
    if(cpu_edges-c0<10 || data_edges-d0<20) $fatal(1,"Clock stopped while button held");
    if(dut.core_inst0.rst_n_cpu!==0 || dut.core_inst0.rst_n_dat!==0) $fatal(1,"Logic escaped reset");
    #3;reset_n=1;
    #1;
    if(dut.core_inst0.rst_n_cpu!==0 || dut.core_inst0.rst_n_dat!==0) $fatal(1,"Unsynchronized reset release");
    repeat(10) @(posedge clk50);
    if(dut.core_inst0.rst_n_cpu!==1 || dut.core_inst0.rst_n_dat!==1) $fatal(1,"Reset release stuck");
    // Reassert after the CPU has started, with non-clock-aligned button timing.
    #3;reset_n=0;
    repeat(8) @(posedge clk50);
    if(dut.locked!==1) $fatal(1,"Button reset restarted MMCM");
    if(dut.core_inst0.rst_n_cpu!==0 || dut.core_inst0.rst_n_dat!==0) $fatal(1,"Domain reset not asserted");
    if(dut.core_inst0.axi_async_bridge_inst0.u_ar.wbin_r!==0 ||
       dut.core_inst0.axi_async_bridge_inst0.u_ar.rbin_r!==0) $fatal(1,"FIFO reset did not flush");
    c0=cpu_edges;d0=data_edges;
    repeat(10) @(posedge clk50);
    if(cpu_edges-c0<10 || data_edges-d0<20) $fatal(1,"Repeated reset stopped clocks");
    #3;reset_n=1;
    repeat(10) @(posedge clk50);
    if(dut.core_inst0.rst_n_cpu!==1 || dut.core_inst0.rst_n_dat!==1) $fatal(1,"Second release stuck");
    // A short external pulse must still become full reset cycles in both domains.
    @(negedge clk50); #2; reset_n=0;
    #2; reset_n=1;
    #1;
    if(dut.core_inst0.rst_n_cpu!==0 || dut.core_inst0.rst_n_dat!==0)
      $fatal(1,"Short pulse was not stretched by reset synchronizers");
    repeat(10) @(posedge clk50);
    if(dut.locked!==1 || dut.core_inst0.rst_n_cpu!==1 || dut.core_inst0.rst_n_dat!==1)
      $fatal(1,"Recovery from short reset pulse failed");
    $display("BOARD RESET CLOCK ALL PASS");$finish;
  end
  initial begin #500000;$fatal(1,"Board reset clock watchdog timeout");end
endmodule

module tb_board_reset72; tb_board_reset #(.P_CPU_DIVIDE(18.0)) test(); endmodule
