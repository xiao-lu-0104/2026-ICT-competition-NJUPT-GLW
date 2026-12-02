`timescale 1ns/1ps
// Real Cortex-M0 executes general-mode C code. Exercise UART RX framing,
// per-word acknowledgements, CRC rejection/commit, all-tap impulse validation,
// and the binary simulated-sensor response. UART is accelerated to 16 clocks
// per bit for functional testing; these timings are not board latency scores.
module tb_soc_general;
  reg clk=0,fast=0,reset_n=0,rx=1;
  always #6.971154 clk=~clk;
  always #3.846154 fast=~fast;
  wire tx,lockup;
  soc_top_dual64 #(.P_DATA_DW(128),.P_SCHED_EN(1)) dut (
    .clk(clk),.clk_fast(fast),.reset_n(reset_n),
    .uart_rxd(rx),.uart_txd(tx),.lockup(lockup));
  reg [2047:0] firmware_file;
  reg [31:0] fwimg[0:16383];
  integer i,j;
  initial begin
    if(!$value$plusargs("fw=%s",firmware_file)) $fatal(1,"Missing firmware");
    for(i=0;i<16384;i=i+1)fwimg[i]=0;
    $readmemh(firmware_file,fwimg);
    for(i=0;i<4096;i=i+1) for(j=0;j<4;j=j+1)
      dut.axi_sram_ctrl_inst0.mem[i][32*j+:32]=fwimg[4*i+j];
    force dut.uart_inst0.div_r=16;
    #200;reset_n=1;
  end
  localparam real BIT_NS=16*7.692308;
  task send;
    input [7:0] c; integer bit_index;
    begin
      @(negedge fast);rx=0;#(BIT_NS);
      for(bit_index=0;bit_index<8;bit_index=bit_index+1)begin rx=c[bit_index];#(BIT_NS);end
      rx=1;#(BIT_NS);
    end
  endtask
  task receive;
    output [7:0] c; integer bit_index;
    begin
      @(negedge tx);#(BIT_NS*1.5);
      for(bit_index=0;bit_index<8;bit_index=bit_index+1)begin c[bit_index]=tx;#(BIT_NS);end
      if(tx!==1) $fatal(1,"UART response stop bit");
    end
  endtask
  task hex_word;
    input [31:0] value; input integer digits;
    integer k; reg [3:0] nibble;
    begin
      for(k=digits-1;k>=0;k=k-1)begin
        nibble=(value>>(4*k))&15;
        send(nibble<10 ? 8'h30+nibble : 8'h41+nibble-10);
      end
      send(10);
    end
  endtask
  reg [31:0] mon_addr=0;
  reg mon_we=0;
  reg [7:0] ch,chars[0:127];
  reg [1023:0] text_line=0;
  integer col=0,n,ack_count=0,ready_count=0,abort_count=0,pass_count=0;
  reg loop_ready=0,general_pass=0,latency_ready=0;
  always @(posedge clk)begin
    mon_addr<=dut.haddr;
    mon_we<=dut.hready && dut.htrans[1] && dut.hwrite;
    if(dut.rst_n_cpu && lockup!==0)$fatal(1,"General firmware CPU lockup");
    if(mon_we && mon_addr[31:12]==20'h00003)begin
      ch=dut.hwdata[8*mon_addr[1:0]+:8];
      if(ch==0)begin
        $display("%0s",text_line);
        for(n=0;n<col-3;n=n+1)
          if({chars[n],chars[n+1],chars[n+2],chars[n+3]}=="FAIL")$fatal(1,"Firmware verification failed");
        if(text_line=="GENERAL FIR PASS")general_pass=1;
        if(text_line=="GENERAL COMMAND LOOP READY")loop_ready=1;
        if(text_line=="COEFF82 READY")ready_count=ready_count+1;
        if(col>=11 && {chars[0],chars[1],chars[2],chars[3],chars[4],chars[5],chars[6],chars[7],chars[8],chars[9],chars[10]}=="COEFF82 ACK") ack_count=ack_count+1;
        if(text_line=="COEFF82 ABORT: CRC")abort_count=abort_count+1;
        if(text_line=="COEFF82 PASS: 82 taps and impulse verified")pass_count=pass_count+1;
        if(text_line=="LATENCY READY N=4 Q15 h0=16384 h1=-8192 h81=4096")latency_ready=1;
        text_line=0;col=0;
      end else if(ch!=10)begin
        if(col>=127)$fatal(1,"Print line overflow");
        chars[col]=ch;col=col+1;text_line={text_line[1015:0],ch};
      end
    end
  end
  function [31:0] crc_byte;
    input [31:0] crc;input [7:0] byte_value;
    reg [31:0] value;integer bit_index;
    begin
      value=crc^byte_value;
      for(bit_index=0;bit_index<8;bit_index=bit_index+1)
        value=value[0] ? ((value>>1)^32'hedb88320) : (value>>1);
      crc_byte=value;
    end
  endfunction
  reg [15:0] coefficients[0:81];
  reg [31:0] crc,prior_version;
  reg [7:0] result_bytes[0:7];
  integer phase,k;
  initial begin
    wait(loop_ready);
    if(!general_pass)$fatal(1,"CPU general convolution did not pass");
    if(dut.fir_wrap_inst0.steady_samples_s!==72 || dut.fir_wrap_inst0.steady_cycles_s!==36)
      $fatal(1,"CPU general mode steady counters");
    prior_version=dut.fir_wrap_inst0.coeff_ver;
    for(k=0;k<82;k=k+1)coefficients[k]=(k==81)?32767:(-1000+k*29);
    for(phase=0;phase<3;phase=phase+1)begin
      if(phase==2) for(k=0;k<82;k=k+1)
        coefficients[k]=-550+((k<41?k:81-k)*97)%1100;
      crc=32'hffffffff; send("c");wait(ready_count==phase+1);
      for(k=0;k<82;k=k+1)begin
        hex_word(coefficients[k],4);
        crc=crc_byte(crc,coefficients[k][7:0]);
        crc=crc_byte(crc,coefficients[k][15:8]);
        wait(ack_count==phase*82+k+1);
      end
      hex_word((crc^32'hffffffff)^(phase==0?1:0),8);
      if(phase==0)begin
        wait(abort_count==1);
        if(dut.fir_wrap_inst0.coeff_ver!==prior_version)$fatal(1,"Bad CRC changed committed coefficients");
      end else begin
        wait(pass_count==phase);
        for(k=0;k<82;k=k+1)
          if(dut.fir_wrap_inst0.coeff_stage[k]!==coefficients[k])$fatal(1,"UART coefficient index %0d",k);
        if(dut.fir_wrap_inst0.general_mode_r !== (phase==1))
          $fatal(1,"Loaded coefficients selected the wrong compute mode");
        if(dut.fir_wrap_inst0.steady_samples_s!==(phase==1?60:48) ||
           dut.fir_wrap_inst0.steady_cycles_s!==(phase==1?30:12))
          $fatal(1,"Coefficient mode steady counters");
      end
    end
    send("t");wait(latency_ready);
    fork
      begin
        // x={12345,-23456,30000,-10000}, little endian
        send(8'h39);send(8'h30);send(8'h60);send(8'ha4);
        send(8'h30);send(8'h75);send(8'hf0);send(8'hd8);
      end
      begin
        for(j=0;j<8;j=j+1)receive(result_bytes[j]);
      end
    join
    // RNE convolution: {6172,-14814,20864,-12500}.
    if({result_bytes[1],result_bytes[0]}!==16'd6172 ||
       {result_bytes[3],result_bytes[2]}!==(-16'sd14814) ||
       {result_bytes[5],result_bytes[4]}!==16'd20864 ||
       {result_bytes[7],result_bytes[6]}!==(-16'sd12500))
      $fatal(1,"UART sensor response reference mismatch %h %h %h %h %h %h %h %h",
        result_bytes[0],result_bytes[1],result_bytes[2],result_bytes[3],
        result_bytes[4],result_bytes[5],result_bytes[6],result_bytes[7]);
    $display("SOC GENERAL ALL PASS: CPU convolution, 82 UART coefficients, CRC rejection, both compute modes, impulse, steady counters and UART response");
    $finish;
  end
  initial begin #100000000;$fatal(1,"General CPU watchdog");end
  always #5000000 $display("GENERAL CPU progress t=%0t haddr=%h FIR_busy=%b state=%d",
      $time,dut.haddr,dut.fir_wrap_inst0.busy_r,dut.fir_wrap_inst0.f_state);
endmodule
