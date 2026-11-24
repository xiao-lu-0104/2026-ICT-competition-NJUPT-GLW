`timescale 1ns/1ps
// Actual RTL function equivalence; the unchanged legacy sizing function is
// the oracle. Cover all byte offsets, all caps, all burst modes and short tails.
module tb_dma_audio_prefill;
  dma6_audio dut(.clk(1'b0),.reset_n(1'b0));
  integer size,addr,cfg,lng,cap,rem,j,cases=0;
  reg [31:0] rng=32'h1fa9382b;
  reg [8:0] old_side,expected,got;
  task check;
    input [31:0] a,r;
    input [1:0] c;
    input l;
    input [2:0] s;
    input [5:0] limit;
    begin
      old_side=dut.calc_side(a,r,c,l,s);
      expected=(old_side>limit)?limit:old_side;
      got=dut.calc_prefill(a,r,c,l,s,limit);
      if(got!==expected || got<1 || got>63)
        $fatal(1,"Prefill mismatch addr=%h rem=%h cfg=%d long=%d size=%d cap=%d exp=%d got=%d",a,r,c,l,s,limit,expected,got);
      cases=cases+1;
    end
  endtask
  initial begin
    for(size=2;size<=4;size=size+1)
      for(addr=0;addr<4096;addr=addr+1)
        for(cfg=0;cfg<4;cfg=cfg+1)
          for(lng=0;lng<2;lng=lng+1)
            for(cap=1;cap<=63;cap=cap+1)
              check(addr,32'hffffffff,cfg,lng,size,cap);
    for(size=2;size<=4;size=size+1)
      for(j=0;j<12;j=j+1)
        for(rem=0;rem<=256;rem=rem+1)
          for(cfg=0;cfg<4;cfg=cfg+1)
            for(lng=0;lng<2;lng=lng+1)
              for(cap=1;cap<=63;cap=cap+1)
                check((j<6)?j:(4096-(j-5)),rem,cfg,lng,size,cap);
    for(j=0;j<100000;j=j+1)begin
      rng={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
      check({rng[15:0],rng[31:16]},rng,rng[5:4],rng[0],2+(rng%3),1+(rng%63));
    end
    $display("DMA AUDIO PREFILL ALL PASS: %0d actual-RTL old/new equivalence cases; bounded prefill matches legacy min",cases);
    $finish;
  end
endmodule
