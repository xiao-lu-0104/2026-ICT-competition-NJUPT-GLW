`timescale 1ns/1ps
// Real Cortex-M0 + AXI/CDC + audio ownership CSR + DMA/FIR restore test.
module tb_soc_audio_smoke;
  reg clk=0,clk_fast=0,mclk=0,reset_n=0;
  always #(500000000.0/71724138.0) clk=~clk;
  always #3.846 clk_fast=~clk_fast;
  always #40.69 mclk=~mclk;
  reg [7:0] phase=0;
  always @(posedge mclk) phase<=phase+1'b1;
  wire txd,lockup,dac;
  soc_top_audio #(.P_DATA_DW(128),.P_SCHED_EN(0)) dut (
    .clk(clk),.clk_fast(clk_fast),.reset_n(reset_n),
    .uart_rxd(1'b1),.uart_txd(txd),.lockup(lockup),
    .audio_bclk(phase[1]),.audio_lrck(phase[7]),.adc_din(1'b0),.dac_dout(dac),
    .audio_logic_clk(mclk),.bclk_sample_enable(phase[1:0]==2),.bclk_fall_enable(phase[1:0]==3));
  reg [2047:0] firmware_file;
  reg [31:0] fwimg[0:16383];
  integer i,j,activations=0;
  reg was_active=0;
  initial begin
    if(!$value$plusargs("fw=%s",firmware_file))$fatal(1,"Missing audio smoke firmware");
    for(i=0;i<16384;i=i+1)fwimg[i]=0;
    $readmemh(firmware_file,fwimg);
    for(i=0;i<4096;i=i+1)
      for(j=0;j<4;j=j+1)dut.axi_sram_ctrl_inst0.mem[i][32*j+:32]=fwimg[4*i+j];
    #100;reset_n=1;
  end
  always @(posedge clk_fast)begin
    was_active<=dut.audio_active;
    if(dut.audio_active && !was_active)activations<=activations+1;
  end
  reg [31:0] mon_addr=0;
  reg mon_we=0;
  reg [7:0] ch;
  reg [1023:0] line_text=0;
  integer chars=0;
  always @(posedge clk)begin
    mon_addr<=dut.haddr;
    mon_we<=dut.hready && dut.htrans[1] && dut.hwrite;
    if(reset_n && lockup!==0)$fatal(1,"Audio CPU lockup");
    if(mon_we && mon_addr[31:12]==20'h00002)begin
      ch=dut.hwdata[8*mon_addr[1:0]+:8];
      if(ch==0)begin
        $display("%0s",line_text);
        if(line_text=="AUDIO CPU CTRL PASS")begin
          if(activations!=1 || dut.audio_active || dut.fir_wrap_inst0.audio_session)
            $fatal(1,"CPU ownership was not acquired/restored");
          $display("SOC AUDIO CPU ALL PASS: real MMIO, request/ack snapshot, mode switch, DMA/FIR verification after audio exit");
          $finish;
        end
        line_text=0;chars=0;
      end else if(ch!=10)begin
        if(chars>=127)$fatal(1,"Audio print line overflow");
        line_text={line_text[1015:0],ch};chars=chars+1;
      end
    end
  end
  initial begin #50000000;$fatal(1,"Audio CPU smoke watchdog");end
endmodule
