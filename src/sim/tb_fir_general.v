`timescale 1ns/1ps
// Independent 64-bit convolution scoreboard. Tests all 82 independent taps,
// two-pass accumulation, ties-to-even, saturation, history clear and stalls.
module tb_fir_general;
  reg clk=0; always #5 clk=~clk;
  reg rst=1, hclr=0;
  reg iv=0, ovready=1, rv=0, rl=0, cv=0, cl=0;
  reg [63:0] idata=0;
  reg [15:0] rd=0;
  reg [31:0] cd=0;
  wire ir, ov, rr, cr, em, eu, cm, ci;
  wire [63:0] od;
  filt_fir_fixed_core_quad #(.P_DATA_FRAC_BITS(15),
    .P_COEFF_FRAC_BITS(15),.P_OUTPUT_FRAC_BITS(15)) dut (
    .iw_clk(clk),.iw_rst(rst),.iw_hist_clr(hclr),
    .s_axis_data_tvalid(iv),.s_axis_data_tready(ir),.s_axis_data_tdata(idata),
    .m_axis_data_tvalid(ov),.m_axis_data_tready(ovready),.m_axis_data_tdata(od),
    .s_axis_reload_tvalid(rv),.s_axis_reload_tready(rr),
    .s_axis_reload_tdata(rd),.s_axis_reload_tlast(rl),
    .s_axis_config_tvalid(cv),.s_axis_config_tready(cr),
    .s_axis_config_tdata(cd),.s_axis_config_tlast(cl),
    .event_s_reload_tlast_missing(em),.event_s_reload_tlast_unexpected(eu),
    .event_s_config_tlast_missing(cm),.event_config_invalid(ci));
  localparam SAMPLES=512, GROUPS=SAMPLES/4;
  reg signed [15:0] x[0:SAMPLES-1], h[0:81], expect_y[0:SAMPLES-1];
  reg signed [63:0] acc;
  integer i,j,n,g,received=0,tick=0,window_start=0,window_end=0;
  integer seed=1009, profile, general, stalls=0, checking=0, cases=0;
  reg [63:0] held;
  reg was_stalled=0;
  real err_energy, ref_energy, ref_sample, diff, relative_rms;
  function [15:0] quantize;
    input signed [63:0] a;
    reg signed [63:0] q;
    reg [14:0] rem;
    begin
      q=a >>> 15; rem=a[14:0];
      if (rem>16384 || (rem==16384 && q[0])) q=q+1;
      if(q>32767) quantize=16'h7fff;
      else if(q< -32768) quantize=16'h8000;
      else quantize=q[15:0];
    end
  endfunction
  always @(posedge clk) begin
    tick=tick+1;
    if(!rst && !hclr) begin
      if(em || eu || cm || ci) $fatal(1,"Unexpected coefficient protocol event");
      if(was_stalled && (!ov || od!==held)) $fatal(1,"Output changed under backpressure");
      was_stalled=ov && !ovready; held=od;
      if(checking && ov && ovready) begin
        if(received>=GROUPS) $fatal(1,"Extra output");
        for(integer lane=0;lane<4;lane=lane+1)
          if(od[16*lane+:16] !== expect_y[received*4+lane])
            $fatal(1,"Mismatch profile=%0d group=%0d lane=%0d got=%0d expected=%0d",
              profile,received,lane,$signed(od[16*lane+:16]),expect_y[received*4+lane]);
        if(received==8) window_start=tick;
        if(received==120) window_end=tick;
        received=received+1;
      end
    end else was_stalled=0;
  end
  always @(negedge clk) begin
    if(stalls) ovready=((tick%7)!=2 && (tick%7)!=3 && (tick%19)!=5);
    else ovready=1;
  end
  task run_case;
    input integer mode, kind, use_stalls, reload_bank;
    integer sent, guard;
    begin
      general=mode; profile=kind; stalls=0; checking=0;
      @(negedge clk); hclr=1;
      @(negedge clk); hclr=0;
      if(reload_bank) begin
        for(i=0;i<82;i=i+1) begin
          if(kind==0) h[i]=(i==0)?4096:((i==81)?-8192:((i==40)?1234:0));
          else if(kind==3) h[i]=32767;
          else if(kind==5) h[i]=-32768;
          else if(kind==6) h[i]=(i<41)?32767:-32768;
          else if(kind==4) h[i]=(i==0)?16384:0;
          else h[i]=($random(seed)%1201);
        end
        if(!mode) for(i=0;i<41;i=i+1) h[81-i]=h[i];
        for(i=0;i<(mode?82:41);i=i+1) begin
          @(negedge clk); rv=1; rd=h[i]; rl=(i==(mode?81:40));
          @(posedge clk); while(!rr) @(posedge clk);
        end
        @(negedge clk); rv=0; rl=0; cv=1; cl=1; cd=mode;
        @(posedge clk); while(!cr) @(posedge clk);
        @(negedge clk); cv=0; cl=0;
      end
      err_energy=0; ref_energy=0;
      for(n=0;n<SAMPLES;n=n+1) begin
        x[n]=(kind==3 || kind==5 || kind==6)?32767:
          ((kind==4)?((n%4==0)?1:((n%4==1)?3:((n%4==2)?-1:-3))):($random(seed)%16001));
        acc=0;
        for(j=0;j<82;j=j+1) if(n>=j) acc=acc+$signed(x[n-j])*$signed(h[j]);
        expect_y[n]=quantize(acc);
        // RMS against an unrounded convolution with the same Q1.15 input
        // and coefficients; only nonsaturating profiles use this metric.
        ref_sample=acc;
        ref_sample=ref_sample/32768.0;
        diff=$itor($signed(expect_y[n]))-ref_sample;
        err_energy=err_energy+diff*diff;
        ref_energy=ref_energy+ref_sample*ref_sample;
      end
      received=0; checking=1; stalls=use_stalls;
      @(negedge clk); iv=1;
      for(sent=0;sent<GROUPS;sent=sent+1) begin
        idata={x[sent*4+3],x[sent*4+2],x[sent*4+1],x[sent*4]};
        @(posedge clk); while(!ir) @(posedge clk);
        @(negedge clk);
      end
      iv=0; guard=0;
      while(received<GROUPS && guard<5000) begin @(negedge clk); guard=guard+1; end
      if(received!=GROUPS) $fatal(1,"Output timeout");
      if(!use_stalls) begin
        if(window_end-window_start != 112*(mode?2:1)) $fatal(1,"Steady throughput cadence");
        $display("STEADY mode=%0d window=[group8,group120) samples=448 MAC_cycles=%0d samples_per_cycle=%0f",
          mode,window_end-window_start,448.0/(window_end-window_start));
      end
      if(kind!=3 && kind!=4 && kind!=5 && kind!=6) begin
        relative_rms=$sqrt(err_energy/ref_energy);
        if(relative_rms>=0.001) $fatal(1,"Relative RMS >= 0.1 percent: %f",relative_rms);
        $display("RRMSE mode=%0d profile=%0d ratio=%0f percent=%0f",mode,kind,relative_rms,100.0*relative_rms);
      end
      $display("CASE PASS mode=%0d profile=%0d stalls=%0d reload=%0d samples=%0d",
        mode,kind,use_stalls,reload_bank,SAMPLES);
      checking=0; stalls=0; cases=cases+1;
      repeat(12) @(negedge clk);
    end
  endtask
  initial begin
    repeat(5) @(negedge clk); rst=0;
    run_case(1,0,0,1); // coefficients at both endpoints and center, nonsymmetric
    run_case(1,1,1,1); // independent random coefficients, output stalls
    run_case(1,1,0,0); // history clear retains all 82 committed coefficients
    run_case(0,2,0,1); // return to the original four-wide fast mode
    run_case(0,2,1,0);
    run_case(1,3,1,1); // signed accumulation/saturation, no intermediate clipping
    run_case(1,4,1,1); // explicit +/-0.5 and +/-1.5 ties round to even
    run_case(1,5,1,1); // negative saturation
    run_case(1,6,1,1); // large opposing partial sums must cancel before quantization
    run_case(0,2,0,1); // return from general mode
    $display("FIR GENERAL ALL PASS cases=%0d",cases); $finish;
  end
  initial begin #2000000; $fatal(1,"Global timeout"); end
endmodule
