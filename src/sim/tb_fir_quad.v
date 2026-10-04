`timescale 1ns/1ps

//quad-core gold-vector replay at 4 samples/cycle (P_SAMPLES_PER_CLK=4 on filt_fir)
//stream word k = {x[4k+3], x[4k+2], x[4k+1], x[4k]}
//result word k = {y[4k+3], y[4k+2], y[4k+1], y[4k]}   (zero tail, verified)
//   => y[n] lives in word w=n/4, lane seg=n%4 (seg 0 = y[4w])
//same vectors as tb_fir_vec -> src/sim/vec_fir/*.hex
module tb_fir_quad;

  localparam integer P_TAPS = 82;
  localparam integer NCOEF = 41;
  localparam integer NWORD = 33;      //33 input words = 132 samples -> y[0..127] valid
  localparam integer NCMP  = 128;     //compare y[0..127]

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

  wire ev_reload_missing, ev_reload_unexpected, ev_config_missing, ev_config_invalid;
  wire dc_ovf, cc_ovf, dc_inv, cc_inv;

  filt_fir #(
    .P_NUMERIC_MODE          (0),
    .P_SAMPLES_PER_CLK       (4),
    .P_TAPS                  (P_TAPS),
    .P_DATA_WIDTH            (16),
    .P_COEFF_WIDTH           (16),
    .P_OUTPUT_WIDTH          (16),
    .P_DATA_FRAC_BITS        (15),
    .P_COEFF_FRAC_BITS       (15),
    .P_OUTPUT_FRAC_BITS      (15)
  ) dut (
    .iw_clk(clk),
    .iw_rst(rst),
    .s_axis_data_tvalid(s_dvalid),
    .s_axis_data_tready(s_dready),
    .s_axis_data_tdata(s_ddata),
    .m_axis_data_tvalid(m_dvalid),
    .m_axis_data_tready(m_dready),
    .m_axis_data_tdata(m_ddata),
    .s_axis_reload_tvalid(s_rvalid),
    .s_axis_reload_tready(s_rready),
    .s_axis_reload_tdata(s_rdata),
    .s_axis_reload_tlast(s_rtlast),
    .s_axis_config_tvalid(s_cvalid),
    .s_axis_config_tready(s_cready),
    .s_axis_config_tdata(s_cdata),
    .s_axis_config_tlast(s_ctlast),
    .event_s_reload_tlast_missing(ev_reload_missing),
    .event_s_reload_tlast_unexpected(ev_reload_unexpected),
    .event_s_config_tlast_missing(ev_config_missing),
    .event_config_invalid(ev_config_invalid),
    .data_convert_overflow(dc_ovf),
    .coeff_convert_overflow(cc_ovf),
    .data_convert_invalid(dc_inv),
    .coeff_convert_invalid(cc_inv)
  );

  reg signed [15:0] coeff [0:40];
  reg signed [15:0] vin   [0:255];
  reg signed [15:0] vexp  [0:255];

  reg [63:0] out_word [0:40];
  integer out_cnt;

  reg [1:0] bp_cnt;
  reg       bp_on;
  always @(posedge clk) begin
    if (rst) begin
      bp_cnt <= 0;
      m_dready <= 1'b1;
    end else if (bp_on) begin
      bp_cnt <= bp_cnt + 1'b1;
      m_dready <= (bp_cnt != 2'd1);   //every 4th cycle deassert -> exercises hold path
    end else begin
      bp_cnt <= 0;
      m_dready <= 1'b1;
    end
  end

  always @(posedge clk) begin
    if (!rst && m_dvalid && m_dready && (out_cnt < 40)) begin
      out_word[out_cnt] <= m_ddata;
      out_cnt <= out_cnt + 1;
    end
  end

  function [15:0] yval;
    input integer n;
    integer w, sg;
    begin
      w  = n / 4;
      sg = n % 4;
      yval = out_word[w][sg*16 +: 16];
    end
  endfunction

  task push_coeff;
    input [15:0]d;
    input last;
    begin
      @(negedge clk);
      s_rvalid = 1;
      s_rdata = d;
      s_rtlast = last;
      @(posedge clk);
      while (!s_rready) @(posedge clk);
      @(negedge clk);
      s_rvalid = 0;
      s_rtlast = 0;
    end
  endtask

  task commit_coeff;
    begin
      @(negedge clk);
      s_cvalid = 1;
      s_cdata = 0;
      s_ctlast = 1;
      @(posedge clk);
      while (!s_cready) @(posedge clk);
      @(negedge clk);
      s_cvalid = 0;
      s_ctlast = 0;
    end
  endtask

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

  task feed_stream;
    integer t2;
    begin
      @(negedge clk);
      s_dvalid = 1;
      s_ddata = {vin[3], vin[2], vin[1], vin[0]};
      for (t2 = 0; t2 < NWORD; t2 = t2 + 1) begin
        @(posedge clk);
        while (!s_dready) @(posedge clk);
        if (t2 < NWORD - 1) begin
          @(negedge clk);
          s_ddata = {vin[4*t2+7], vin[4*t2+6], vin[4*t2+5], vin[4*t2+4]};
        end
      end
      @(negedge clk);
      s_dvalid = 0;
    end
  endtask

  integer i, n, t, guard;

  initial begin
    errs = 0;
    out_cnt = 0;
    bp_on = 0;
    s_dvalid = 0;
    s_ddata = 0;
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

    $readmemh("E:/ICT/src/sim/vec_fir/coeff.hex", coeff);
    $readmemh("E:/ICT/src/sim/vec_fir/input.hex", vin);
    $readmemh("E:/ICT/src/sim/vec_fir/expect.hex", vexp);

    $display("==== FIR QUAD TB START ====");

    for (i = 0; i < NCOEF; i = i + 1)
      push_coeff(coeff[i], (i == NCOEF - 1));
    commit_coeff;
    #200;

    if ($test$plusargs("cont")) begin
      feed_stream;
    end else begin
      for (t = 0; t < NWORD; t = t + 1) begin
        push_word({vin[4*t+3], vin[4*t+2], vin[4*t+1], vin[4*t]});
        if (t == 20)
          bp_on = 1;            //back-pressure phase from word 20 on
      end
    end

    guard = 0;
    while ((out_cnt < NWORD) && (guard < 100000)) begin
      @(posedge clk);
      guard = guard + 1;
    end

    if (out_cnt < NWORD) begin
      errs = errs + 1;
      $display("[FAIL] timeout: only %0d output words (expect >= %0d)", out_cnt, NWORD);
    end

    for (n = 0; n < NCMP; n = n + 1) begin
      if (yval(n) !== vexp[n]) begin
        errs = errs + 1;
        if (errs <= 20)
          $display("[MISMATCH] y[%0d]=%0d exp=%0d", n, $signed(yval(n)), $signed(vexp[n]));
      end
    end

    if (ev_reload_missing || ev_reload_unexpected || ev_config_missing || ev_config_invalid ||
        dc_ovf || cc_ovf || dc_inv || cc_inv)
      $display("[WARN] event/convert flags %b %b %b %b %b %b %b %b",
               ev_reload_missing, ev_reload_unexpected, ev_config_missing, ev_config_invalid,
               dc_ovf, cc_ovf, dc_inv, cc_inv);

    if (errs == 0)
      $display("==== FIR QUAD ALL PASS (%0d samples compared) ====", NCMP);
    else
      $display("==== FIR QUAD FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #2_000_000;
    $display("==== FIR QUAD TIMEOUT ====");
    $finish;
  end

endmodule
