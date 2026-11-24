`timescale 1ns/1ps
module tb_fir_audio_owner;
  reg clk=0,reset_n=0;
  always #3.846 clk=~clk;
  reg [31:0] awaddr=0,wdata=0,araddr=0;
  reg awvalid=0,wvalid=0,bready=0,arvalid=0,rready=0;
  wire awready,wready,bvalid,arready,rvalid;
  wire [1:0] bresp,rresp;
  wire [31:0] rdata;
  wire active,bypass,snap_req;
  wire [63:0] ain,aout;
  wire aiv,air,aov,aor;
  reg [15:0] sample_data=0;
  reg sample_valid=0,output_ready=0;
  wire sample_ready,output_valid;
  wire [15:0] output_data;
  reg random_stalls=0;
  reg [15:0] rng=16'h5317;
  reg [15:0] vin[0:255],vexp[0:255],coeff[0:40];
  integer received=0;
  reg [31:0] rd;
  integer i;
  fir_wrap_audio #(.P_FIR_SPC(4),.P_DW(32),.P_SCHED_EN(0)) dut (
    .clk(clk),.reset_n(reset_n),.o_done(),
    .s_awid(1'b0),.s_awaddr(awaddr),.s_awlen(8'd0),.s_awsize(3'd2),.s_awburst(2'b01),
    .s_awvalid(awvalid),.s_awready(awready),
    .s_wdata(wdata),.s_wstrb(4'hf),.s_wlast(1'b1),.s_wvalid(wvalid),.s_wready(wready),
    .s_bid(),.s_bresp(bresp),.s_bvalid(bvalid),.s_bready(bready),
    .s_arid(1'b0),.s_araddr(araddr),.s_arlen(8'd0),.s_arsize(3'd2),.s_arburst(2'b01),
    .s_arvalid(arvalid),.s_arready(arready),.s_rid(),.s_rdata(rdata),.s_rresp(rresp),
    .s_rlast(),.s_rvalid(rvalid),.s_rready(rready),
    .sc_req(),.sc_src(),.sc_dst(),.sc_len(),.sc_ctrl(),.sc_ready(1'b0),.sc_done(1'b0),.sc_err(1'b0),
    .audio_input_data(ain),.audio_input_valid(aiv),.audio_input_ready(air),
    .audio_output_data(aout),.audio_output_valid(aov),.audio_output_ready(aor),
    .audio_active(active),.audio_bypass(bypass),.audio_snap_req(snap_req),
    .audio_snap_busy(1'b0),.audio_snap_valid(1'b1),.audio_rx_overruns(32'd5),.audio_tx_underruns(32'd7)
  );
  audio_quad_stream bridge (
    .clk(clk),.rst(!reset_n || !active),.bypass(bypass),
    .s_data(sample_data),.s_valid(sample_valid),.s_ready(sample_ready),
    .m_data(output_data),.m_valid(output_valid),.m_ready(output_ready),
    .fir_s_data(ain),.fir_s_valid(aiv),.fir_s_ready(air),
    .fir_m_data(aout),.fir_m_valid(aov),.fir_m_ready(aor)
  );
  task wr;
    input [31:0] addr,data;
    input [1:0] expect_resp;
    begin
      @(negedge clk);awaddr=addr;awvalid=1;
      @(posedge clk);while(!awready)@(posedge clk);
      @(negedge clk);awvalid=0;wdata=data;wvalid=1;
      @(posedge clk);while(!wready)@(posedge clk);
      @(negedge clk);wvalid=0;bready=1;
      @(posedge clk);while(!bvalid)@(posedge clk);
      if(bresp!==expect_resp)$fatal(1,"Audio AXI write addr=%h resp=%h expected=%h",addr,bresp,expect_resp);
      @(negedge clk);bready=0;
    end
  endtask
  task read;
    input [31:0] addr;
    output [31:0] value;
    begin
      @(negedge clk);araddr=addr;arvalid=1;
      @(posedge clk);while(!arready)@(posedge clk);
      @(negedge clk);arvalid=0;
      while(!rvalid)@(negedge clk);
      value=rdata;
      if(rresp!==0)$fatal(1,"Audio AXI read response");
      rready=1;@(posedge clk);@(negedge clk);rready=0;
    end
  endtask
  task check_cpu_output;
    integer n;
    reg [31:0] value;
    begin
      for(n=0;n<16;n=n+2)begin
        read(32'h40000800+n*2,value);
        if(value!=={vexp[n+1],vexp[n]})$fatal(1,"CPU result changed across audio ownership n=%0d",n);
      end
    end
  endtask
  task push;
    input integer n;
    begin
      @(negedge clk);sample_data=vin[n];sample_valid=1;
      @(posedge clk);while(!sample_ready)@(posedge clk);
      @(negedge clk);sample_valid=0;
    end
  endtask
  always @(negedge clk) if(random_stalls)begin
    rng<={rng[14:0],rng[15]^rng[13]^rng[12]^rng[10]};
    output_ready<=rng[0]||rng[4];
  end
  always @(posedge clk) if(reset_n && output_valid && output_ready)begin
    if(output_data!==((received>=40 && received<80)?vin[received]:vexp[received]))
      $fatal(1,"Owned audio convolution n=%0d got=%h",received,output_data);
    received<=received+1;
  end
  initial begin
    $readmemh("E:/ICT/src/sim/vec_fir/coeff.hex",coeff);
    $readmemh("E:/ICT/src/sim/vec_fir/input.hex",vin);
    $readmemh("E:/ICT/src/sim/vec_fir/expect.hex",vexp);
    repeat(8)@(negedge clk);reset_n=1;
    for(i=0;i<41;i=i+1)wr(32'h40000100+i*4,{16'd0,coeff[i]},0);
    // Back-to-back writes expose the one-cycle request->busy interval.
    // The coefficient AW must already be rejected when request is pending,
    // even though the FIR engine has not asserted busy until this edge.
    @(negedge clk);awaddr=32'h40000200;awvalid=1;
    @(posedge clk);while(!awready)@(posedge clk);
    @(negedge clk);awvalid=0;wdata=1;wvalid=1;
    @(posedge clk);while(!wready)@(posedge clk);
    @(negedge clk);wvalid=0;bready=1;awaddr=32'h40000100;awvalid=1;
    @(posedge clk);if(!awready)$fatal(1,"Pending coefficient AW not accepted for response");
    @(negedge clk);awvalid=0;wdata=32'hDEAD;wvalid=1;
    @(posedge clk);while(!wready)@(posedge clk);
    @(negedge clk);wvalid=0;
    @(posedge clk);while(!bvalid)@(posedge clk);
    if(bresp!==2)$fatal(1,"Pending audio request allowed coefficient write: resp=%h",bresp);
    @(negedge clk);bready=0;
    wr(32'h40000200,0,0);
    wait(!dut.audio_session && !dut.busy_r);
    read(32'h40000100,rd);
    if(rd!=={16'd0,coeff[0]})$fatal(1,"Rejected pending write changed coefficient");
    for(i=0;i<16;i=i+2)wr(32'h40000400+i*2,{vin[i+1],vin[i]},0);
    wr(32'h4000000c,16,0);
    wr(32'h40000000,1,0);
    // Request while a CPU block is running: do not steal its in-flight data.
    wr(32'h40000200,1,0);
    wait(active);
    check_cpu_output();
    wr(32'h40000000,1,2); // START is rejected during continuous audio.
    wr(32'h40000100,32'h1234,2); // Coefficients must not change mid-stream.
    read(32'h4000021c,rd);if(rd!==32'h100)$fatal(1,"Audio CSR version");
    @(negedge clk);random_stalls=1;
    for(i=0;i<128;i=i+1)begin
      if(i==40)wr(32'h40000200,3,0);
      if(i==80)wr(32'h40000200,1,0);
      push(i);
    end
    wait(received==128);
    @(negedge clk);random_stalls=0;output_ready=0;
    wr(32'h40000210,1,0);
    read(32'h40000214,rd);if(rd!==128)$fatal(1,"Audio input snapshot count %0d",rd);
    read(32'h40000218,rd);if(rd!==128)$fatal(1,"Audio output snapshot count %0d",rd);
    read(32'h40000208,rd);if(rd!==5)$fatal(1,"Audio RX snapshot decode");
    read(32'h4000020c,rd);if(rd!==7)$fatal(1,"Audio TX snapshot decode");
    push(128);push(129); // Abort an incomplete four-sample group.
    wr(32'h40000200,0,0);wait(!active);
    repeat(5)@(negedge clk);
    if(dut.audio_session || dut.init_done || !dut.coeff_dirty)$fatal(1,"Audio exit did not invalidate core ownership/history");
    wr(32'h40000000,1,0);
    rd=0;while(!rd[1])read(32'h40000004,rd);
    check_cpu_output();
    if(dut.coeff_ver!==3)$fatal(1,"Unexpected coefficient commits %0d",dut.coeff_ver);
    $display("FIR AUDIO OWNER ALL PASS: CPU->audio at block boundary, 128 samples, bypass history, AXI rejection, snapshots, partial-group stop, CPU restore");
    $finish;
  end
  initial begin #2000000;$fatal(1,"Audio owner watchdog");end
endmodule
