`timescale 1ns/1ps
// Full board RTL, real CPU, production command loop (only UART printing and
// 500ms analog warmup omitted in this simulation firmware). UART RX is real.
module tb_soc_audio_uart;
  reg clk50=0,reset_n=0,rx=1;
  always #10 clk50=~clk50;
  wire tx,lockup,mclk,bclk,lrck,dac;
  soc_board_audio dut (.clk50(clk50),.reset_n(reset_n),.uart_rxd(rx),.uart_txd(tx),
    .lockup(lockup),.adc_din(1'b0),.audio_mclk(mclk),.audio_bclk(bclk),
    .audio_lrck(lrck),.dac_dout(dac));
  reg [2047:0] firmware_file;
  reg [31:0] fwimg[0:16383];
  integer i,j;
  initial begin
    if(!$value$plusargs("fw=%s",firmware_file))$fatal(1,"Missing command-loop firmware");
    for(i=0;i<16384;i=i+1)fwimg[i]=0;
    $readmemh(firmware_file,fwimg);
    for(i=0;i<4096;i=i+1)
      for(j=0;j<4;j=j+1)dut.core_inst0.axi_sram_ctrl_inst0.mem[i][32*j+:32]=fwimg[4*i+j];
    #400;reset_n=1;
  end
  localparam real BIT_NS=1000000000.0/115200.0;
  task send;
    input [7:0] c;
    integer b;
    begin
      @(negedge clk50);rx=0;#(BIT_NS);
      for(b=0;b<8;b=b+1)begin rx=c[b];#(BIT_NS);end
      rx=1;#(BIT_NS);
    end
  endtask
  reg stream_pass=0,bypass_seen=0,fir_seen=0,stop_seen=0,perf_done=0;
  reg ret_pass=0,e2e_pass=0;
  integer fir_boot_passes=0,snap_passes=0,burst_passes=0;
  reg [31:0] mon_addr=0;
  reg mon_we=0;
  reg [7:0] ch,chars[0:127];
  reg [1023:0] line_text=0;
  integer col=0,n;
  always @(posedge dut.clk)begin
    mon_addr<=dut.core_inst0.haddr;
    mon_we<=dut.core_inst0.hready && dut.core_inst0.htrans[1] && dut.core_inst0.hwrite;
    if(dut.core_inst0.rst_n_cpu && lockup!==0)$fatal(1,"Command-loop CPU lockup");
    if(mon_we && mon_addr[31:12]==20'h00003)begin
      ch=dut.core_inst0.hwdata[8*mon_addr[1:0]+:8];
      if(ch==0)begin
        $display("%0s",line_text);
        for(n=0;n<col-3;n=n+1)
          if({chars[n],chars[n+1],chars[n+2],chars[n+3]}=="FAIL")$fatal(1,"Audio firmware reported failure");
        for(n=0;n<col-6;n=n+1)
          if({chars[n],chars[n+1],chars[n+2],chars[n+3],chars[n+4],chars[n+5],chars[n+6]}=="TIMEOUT")$fatal(1,"Audio firmware timeout");
        if(line_text=="FIR N=64 err=0" || line_text=="FIR N=128 err=0" || line_text=="FIR N=256 err=0")fir_boot_passes=fir_boot_passes+1;
        if(line_text=="STREAM PASS")stream_pass=1;
        if(line_text=="AUDIO BYPASS ACTIVE")bypass_seen=1;
        if(line_text=="AUDIO FIR ACTIVE")fir_seen=1;
        if(line_text=="AUDIO SNAP PASS")snap_passes=snap_passes+1;
        if(line_text=="AUDIO STOPPED")stop_seen=1;
        if(line_text=="FIR RETRIGGER PASS")ret_pass=1;
        if(line_text=="FIR E2E PASS")e2e_pass=1;
        if(col>=7 && {chars[0],chars[1],chars[2],chars[3],chars[4],chars[5],chars[6]}=="  BURST" && line_text[31:0]=="PASS")burst_passes=burst_passes+1;
        if(line_text=="PERF DONE")perf_done=1;
        line_text=0;col=0;
      end else if(ch!=10)begin
        if(col>=127)$fatal(1,"Audio UART print overflow");
        chars[col]=ch;col=col+1;line_text={line_text[1015:0],ch};
      end
    end
  end
  reg [31:0] before_version,base_under;
  integer commands_only;
  initial begin
    commands_only=$test$plusargs("audio_commands_only");
    wait(stream_pass);
    if(fir_boot_passes!=3)$fatal(1,"Missing zero-error boot FIR runs");
    send("d");wait(bypass_seen && snap_passes==1);
    #500000;
    before_version=dut.core_inst0.fir_wrap_inst0.coeff_ver;
    base_under=dut.core_inst0.audio_tx_underruns_raw;
    if(dut.core_inst0.audio_rx_overruns_raw!=0 || base_under!=4)$fatal(1,"Audio did not reach steady state");
    send("a");wait(fir_seen && snap_passes==2);
    #300000;
    if(dut.core_inst0.fir_wrap_inst0.coeff_ver!==before_version)$fatal(1,"Bypass/FIR switch reloaded or cleared history");
    if(dut.core_inst0.audio_rx_overruns_raw!=0 || dut.core_inst0.audio_tx_underruns_raw!=base_under)$fatal(1,"Steady audio xrun");
    send("q");wait(snap_passes==3);
    if(dut.core_inst0.fir_wrap_inst0.audio_inputs_s==0 || dut.core_inst0.fir_wrap_inst0.audio_outputs_s==0)$fatal(1,"No audio samples reached shared FIR");
    send("x");wait(stop_seen);
    if(dut.core_inst0.audio_active || dut.core_inst0.audio_io_reset_n)$fatal(1,"Audio IO reset/ownership not released");
    if(commands_only)begin
      $display("SOC AUDIO UART COMMANDS ALL PASS: full boot, real d/a/q/x UART RX, steady audio, mode history, clean exit; performance suite excluded");
      $finish;
    end
    send("p");wait(perf_done);
    if(burst_passes!=4 || !ret_pass || !e2e_pass)$fatal(1,"Post-audio benchmark incomplete");
    $display("SOC AUDIO UART ALL PASS: full boot, d/a/q/x commands, steady audio, history-preserving mode switch, post-exit DMA/FIR performance checks");
    $finish;
  end
  initial begin #50000000;$fatal(1,"Audio command-loop watchdog");end
endmodule
