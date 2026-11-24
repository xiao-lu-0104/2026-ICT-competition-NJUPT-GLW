`timescale 1ns/1ps
module round_case #(parameter IW=8, OW=4, SH=3, ACTUAL=0)(output reg done=0, output integer count=0);
 reg signed [IW-1:0] x;
 wire signed [OW-1:0] got, previous;
 fixed_round_shift_saturate_p10_candidate #(.P_IN_WIDTH(IW),.P_OUT_WIDTH(OW),.P_SHIFT(SH)) dut(x,got);
 fixed_round_shift_saturate_legacy #(.P_IN_WIDTH(IW),.P_OUT_WIDTH(OW),.P_SHIFT(SH)) ref_dut(x,previous);
 localparam signed [63:0] MAXV=(64'sd1 << (OW-1))-1;
 localparam signed [63:0] MINV=-(64'sd1 << (OW-1));
 localparam signed [63:0] DEN=64'sd1 << SH;
 reg signed [63:0] v,q,r,magrem,expect;
 integer i,j;
 task check;
 input [IW-1:0] value;
 begin
  x=value; #1;
  if(got!==previous) $fatal(1,"P10 legacy mismatch IW=%0d OW=%0d SH=%0d x=%h new=%h old=%h",IW,OW,SH,x,got,previous);
  if (SH==0 || (SH<IW && OW<=IW)) begin
   // Independent signed division (toward zero), exact remainder, ties-even.
   v=x; q=v/DEN;r=v%DEN;magrem=(r<0)?-r:r;
   if(SH!=0 && ((2*magrem>DEN) || (2*magrem==DEN && (q%2)!=0))) q=q+(v<0 ? -1 : 1);
   expect=(q>MAXV)?MAXV:(q<MINV)?MINV:q;
   if(got!==expect[OW-1:0])$fatal(1,"P10 mathematical mismatch IW=%0d OW=%0d SH=%0d x=%h got=%h expect=%h",IW,OW,SH,x,got,expect);
  end
  count=count+1;
 end
 endtask
 initial begin
  if(ACTUAL) begin
   check(48'h800000000000);check(48'h7fffffffffff);
   for(i=-32770;i<=32770;i=i+1)begin
    v=$signed(i)*64'sd32768;check(v);
    v=$signed(i)*64'sd32768+16383;check(v);
    v=$signed(i)*64'sd32768+16384;check(v);
    v=$signed(i)*64'sd32768+16385;check(v);
    v=$signed(i)*64'sd32768+32767;check(v);
   end
   for(j=0;j<10000;j=j+1)check({$random,$random});
  end else for(i=-(1<<(IW-1));i<(1<<(IW-1));i=i+1)check(i);
  done=1;
 end
endmodule
module tb_round_equivalence;
 wire [890:0] done;
 wire [31:0] counts[0:890];
 wire actual_done, widen_done;
 wire [31:0] actual_count,widen_count;
 genvar i,o,s;
 generate for(i=1;i<=9;i=i+1)begin:gw
  for(o=1;o<=9;o=o+1)begin:go
   for(s=0;s<=10;s=s+1)begin:gs
    localparam integer IDX=((i-1)*9+(o-1))*11+s;
    if(o<=i && s<=i+1)begin:valid
     round_case #(.IW(i),.OW(o),.SH(s)) c(done[IDX],counts[IDX]);
    end else begin:skip
     assign done[IDX]=1'b1;assign counts[IDX]=0;
    end
   end
  end
 end endgenerate
 round_case #(.IW(48),.OW(16),.SH(15),.ACTUAL(1)) actual(actual_done,actual_count);
 // Preserve the legacy wider shifted-output slice behavior, including X bits.
 round_case #(.IW(8),.OW(12),.SH(3)) widen(widen_done,widen_count);
 integer total,k;
 initial begin
  wait((&done) && actual_done && widen_done); #1;
  total=actual_count+widen_count;
  for(k=0;k<891;k=k+1)total=total+counts[k];
  $display("ROUND PARAMETER EQUIVALENCE ALL PASS cases=%0d actual48=%0d",total,actual_count);$finish;
 end
 initial begin #1000000;$fatal(1,"Round equivalence watchdog");end
endmodule
