`timescale 1ns/1ps

//minimal isolation: ramp + all-ones coefficients, 25 stream words,
//m_ready held high the whole time (reproduces the fir_wrap quad failure?)
module tb_quad_mini;

  localparam integer NWORD = 25;

  reg clk;
  reg rst;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  reg  [63:0] s_ddata;
  reg         s_dvalid;
  wire        s_dready;
  wire [63:0] m_ddata;
  wire        m_dvalid;
  reg         m_dready;

  reg  s_rvalid;
  wire s_rready;
  reg  signed [15:0] s_rdata;
  reg  s_rtlast;

  reg  s_cvalid;
  wire s_cready;
  reg  [31:0] s_cdata;
  reg  s_ctlast;

  filt_fir_fixed_core_quad #(
    .P_TAPS(82), .P_DATA_WIDTH(16), .P_COEFF_WIDTH(16), .P_OUTPUT_WIDTH(16),
    .P_DATA_FRAC_BITS(0), .P_COEFF_FRAC_BITS(0), .P_OUTPUT_FRAC_BITS(0)
  ) dut (
    .iw_clk(clk), .iw_rst(rst),
    .s_axis_data_tvalid(s_dvalid), .s_axis_data_tready(s_dready), .s_axis_data_tdata(s_ddata),
    .m_axis_data_tvalid(m_dvalid), .m_axis_data_tready(m_dready), .m_axis_data_tdata(m_ddata),
    .s_axis_reload_tvalid(s_rvalid), .s_axis_reload_tready(s_rready),
    .s_axis_reload_tdata(s_rdata), .s_axis_reload_tlast(s_rtlast),
    .s_axis_config_tvalid(s_cvalid), .s_axis_config_tready(s_cready),
    .s_axis_config_tdata(s_cdata), .s_axis_config_tlast(s_ctlast),
    .event_s_reload_tlast_missing(), .event_s_reload_tlast_unexpected(),
    .event_s_config_tlast_missing(), .event_config_invalid()
  );

  reg [63:0] out_word [0:40];
  integer out_cnt;
  reg [15:0] xramp [0:127];
  integer yref [0:127];
  reg [63:0] wfeed [0:31];
  integer fcnt;
  integer kk;

  always @(posedge clk)
    if (dut.w_data_fire) begin
      $write("[h%0d]", fcnt);
      for (kk = 0; kk < 22; kk = kk + 1)
        $write(" %h", dut.r_hist_0[kk]);
      $write(" | L20..23 %h %h %h %h\n",
             dut.g_engine[0].g_lane[20].w_left, dut.g_engine[0].g_lane[21].w_left,
             dut.g_engine[0].g_lane[22].w_left, dut.g_engine[0].g_lane[23].w_left);
      fcnt = fcnt + 1;
    end

  always @(posedge clk)
    if (!rst && m_dvalid && m_dready && (out_cnt < 40)) begin
      $display("[mini] t=%0t idx=%0d word=%h", $time, out_cnt, m_ddata);
      out_word[out_cnt] <= m_ddata;
      out_cnt <= out_cnt + 1;
    end

  function [15:0] yval;
    input integer n;
    begin
      yval = out_word[n/4][(n%4)*16 +: 16];
    end
  endfunction

  task push_word;
    input [63:0]d;
    begin
      @(negedge clk);
      s_dvalid = 1;
      s_ddata = d;
      @(posedge clk);
      while (!s_dready) @(posedge clk);
      @(negedge clk);
      s_dvalid = 0;
    end
  endtask

  task feed_continuous;
    integer t2;
    begin
      // wrap-like: m_ready is LOW before feeding and rises in the SAME
      // cycle as the first valid; data words advance every cycle
      @(negedge clk);
      s_dvalid = 1;
      s_ddata = wfeed[0];
      m_dready = 1'b1;
      for (t2 = 0; t2 < NWORD; t2 = t2 + 1) begin
        @(posedge clk);
        while (!s_dready) @(posedge clk);
        if (t2 < NWORD - 1) begin
          @(negedge clk);
          s_ddata = wfeed[t2 + 1];
        end
      end
      @(negedge clk);
      s_dvalid = 0;
    end
  endtask

  integer i, t, guard, dsum;
  reg [31:0] rd;
  integer lastd;

  initial begin
    errs = 0;
    out_cnt = 0;
    fcnt = 0;
    lastd = 0;
    s_dvalid = 0;
    s_ddata = 0;
    m_dready = 0;             //wrap-like: ready rises with the first valid
    s_rvalid = 0;
    s_rdata = 0;
    s_rtlast = 0;
    s_cvalid = 0;
    s_cdata = 0;
    s_ctlast = 0;
    rst = 1;
    #100;
    rst = 0;
    #100;
    if ($test$plusargs("interleaved") || $test$plusargs("contready"))
      m_dready = 1;
    if ($test$plusargs("ramp")) begin
      for (i = 0; i < 128; i = i + 1) xramp[i] = i + 1;
      for (i = 0; i < 128; i = i + 1) begin
        dsum = 0;
        for (t = 0; t <= 81; t = t + 1)
          if ((i - t) >= 0) dsum = dsum + xramp[i - t];
        yref[i] = dsum;
      end
      for (t = 0; t < NWORD; t = t + 1)
        wfeed[t] = {xramp[4*t+3], xramp[4*t+2], xramp[4*t+1], xramp[4*t]};
      $display("==== QUAD MINI TB START (RAMP DATA) ====");
    end else begin
      for (i = 0; i < 128; i = i + 1) xramp[i] = (i == 0) ? 16'd1 : 16'd0;   //pulse x[0]=1
      for (i = 0; i < 128; i = i + 1) begin
        dsum = 0;
        for (t = 0; t <= 81; t = t + 1)
          if ((i - t) >= 0) dsum = dsum + xramp[i - t];
        yref[i] = dsum;
      end
      //replay the exact stream captured from fir_wrap
      $readmemh("E:/ICT/src/sim/vec_fir/wrap_feed.hex", wfeed);
      $display("==== QUAD MINI TB START (25 words, continuous feed, m_ready rises with 1st valid) ====");
    end

    //41 coefficients all equal 1
    for (i = 0; i < 41; i = i + 1) begin
      @(negedge clk); s_rvalid = 1; s_rdata = 1; s_rtlast = (i == 40);
      @(posedge clk); while (!s_rready) @(posedge clk);
      @(negedge clk); s_rvalid = 0; s_rtlast = 0;
    end
    @(negedge clk); s_cvalid = 1; s_cdata = 0; s_ctlast = 1;
    @(posedge clk); while (!s_cready) @(posedge clk);
    @(negedge clk); s_cvalid = 0; s_ctlast = 0;
    #200;

    if ($test$plusargs("interleaved")) begin
      for (t = 0; t < NWORD; t = t + 1)
        push_word(wfeed[t]);
    end else begin
      feed_continuous;
    end
    guard = 0;
    while ((out_cnt < NWORD) && (guard < 100000)) begin
      @(posedge clk);
      guard = guard + 1;
    end

    for (i = 0; i < 4*NWORD; i = i + 1) begin
      if (yval(i) !== yref[i][15:0]) begin
        errs = errs + 1;
        if (errs <= 100)
          $display("[MISMATCH] y[%0d]=%0d expect %0d d=%0d dd=%0d", i, $signed(yval(i)), yref[i],
                   $signed(yval(i)) - yref[i],
                   ($signed(yval(i)) - yref[i]) - lastd);
        lastd = $signed(yval(i)) - yref[i];
      end
    end

    if (errs == 0) $display("==== QUAD MINI ALL PASS ====");    else $display("==== QUAD MINI FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #2_000_000;
    $display("==== QUAD MINI TIMEOUT ====");
    $finish;
  end

endmodule
