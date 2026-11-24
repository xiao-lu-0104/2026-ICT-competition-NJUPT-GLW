`timescale 1ns/1ps
// Verify real asynchronous RX through the audio-only CDC repair, including
// all byte values, clock phase variation and +/-1.5% transmitter baud error.
module tb_uart_audio;
  reg clk=0, reset_n=0, rxd=1;
  always #(1000.0/260.0) clk=~clk;
  reg psel=0, penable=0;
  reg [15:0] paddr=0;
  wire [31:0] prdata;
  wire txd,irq,pready,pslverr;
  uart_audio #(.P_CLK_FRE(130000000)) dut (
    .clk(clk),.reset_n(reset_n),.psel(psel),.penable(penable),
    .pwrite(1'b0),.paddr(paddr),.pwdata(32'b0),.pstrb(4'b0),
    .prdata(prdata),.pready(pready),.pslverr(pslverr),
    .rxd(rxd),.txd(txd),.irq(irq));
  integer received=0,i,epoch,k;
  real bit_time;
  task receive_byte;
    input [7:0] expected;
    integer timeout;
    begin
      paddr=4;timeout=0;
      while(!prdata[1] && timeout<2000)begin @(negedge clk);timeout=timeout+1;end
      if(timeout==2000)$fatal(1,"RX byte missing: %h",expected);
      @(negedge clk);paddr=0;psel=1;penable=0;
      @(negedge clk);penable=1;
      if(prdata[7:0]!==expected || !pready || pslverr)
        $fatal(1,"UART mismatch expected %h got %h",expected,prdata);
      @(negedge clk);psel=0;penable=0;
      repeat(3)@(negedge clk);
      paddr=4;#1;
      if(prdata[1] || prdata[2])$fatal(1,"RX stale byte or overflow");
      received=received+1;
    end
  endtask
  task send_byte;
    input [7:0] value;
    begin
      rxd=0;#(bit_time);
      for(k=0;k<8;k=k+1)begin rxd=value[k];#(bit_time);end
      rxd=1;#(bit_time);
    end
  endtask
  initial begin
    #113;reset_n=1;
    for(epoch=0;epoch<3;epoch=epoch+1)begin
      bit_time=(1000000000.0/115200.0)*(epoch==0?1.0:(epoch==1?0.985:1.015));
      for(i=0;i<256;i=i+1)begin
        #(0.37+(i%13)*0.51);
        send_byte(i[7:0]);receive_byte(i[7:0]);
      end
    end
    // An interrupted partial frame must not appear after reset.
    rxd=0;#(bit_time*3.2);reset_n=0;#31;rxd=1;#113;reset_n=1;
    #(bit_time*11);paddr=4;#1;
    if(prdata[1])$fatal(1,"Partial frame survived reset");
    send_byte(8'hA5);receive_byte(8'hA5);
    if(received!=769)$fatal(1,"Wrong UART coverage");
    $display("UART AUDIO ALL PASS: 769 bytes, all byte values at nominal and +/-1.5%% baud, asynchronous phases, interrupted-frame reset");
    $finish;
  end
  initial begin #100000000;$fatal(1,"UART test watchdog");end
endmodule
