`timescale 1ns/1ps

//core-level replay of the fir_demo vectors (signed, full-scale data)
//vectors from tools/fir_vec2hex.py -> src/sim/vec_fir/*.hex
module tb_fir_vec;

  localparam integer P_TAPS = 82;
  localparam integer NCOEF = 41;
  localparam integer NSAMP = 64;

  reg clk;
  reg rst;
  integer errs;

  initial clk = 0;
  always #10 clk = ~clk;

  reg s_dvalid;
  wire s_dready;
  reg signed [15:0]s_ddata;

  wire m_dvalid;
  reg m_dready;
  wire signed [15:0]m_ddata;

  reg s_rvalid;
  wire s_rready;
  reg signed [15:0]s_rdata;
  reg s_rtlast;

  reg s_cvalid;
  wire s_cready;
  reg [31:0]s_cdata;
  reg s_ctlast;

  wire ev_reload_missing;
  wire ev_reload_unexpected;
  wire ev_config_missing;
  wire ev_config_invalid;

  filt_fir #(
    .P_TAPS                 (P_TAPS),
    .P_DATA_WIDTH           (16),
    .P_COEFF_WIDTH          (16),
    .P_OUTPUT_WIDTH         (16),
    .P_DATA_FRAC_BITS       (15),
    .P_COEFF_FRAC_BITS      (15),
    .P_OUTPUT_FRAC_BITS     (15),
    .P_CLOCK_FREQUENCY_HZ   (50_000_000),
    .P_INPUT_SAMPLE_RATE_HZ (25_000_000)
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
    .event_config_invalid(ev_config_invalid)
  );

  reg signed [15:0] coeff [0:40];
  reg signed [15:0] vin [0:255];
  reg signed [15:0] vexp [0:255];
  reg signed [15:0] out_buf [0:63];
  integer out_cnt;

  always @(posedge clk) begin
    if (m_dvalid && m_dready && (out_cnt < NSAMP)) begin
      out_buf[out_cnt] <= m_ddata;
      out_cnt <= out_cnt + 1;
    end
  end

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

  task push_data;
    input [15:0]d;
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

  integer i, n, guard, fd;

  initial begin
    errs = 0;
    out_cnt = 0;
    s_dvalid = 0;
    s_ddata = 0;
    m_dready = 1;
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

    $display("==== FIR VEC TB START ====");

    for (i = 0; i < NCOEF; i = i + 1)
      push_coeff(coeff[i], (i == NCOEF - 1));
    commit_coeff;
    #200;

    for (n = 0; n < NSAMP; n = n + 1)
      push_data(vin[n]);

    guard = 0;
    while ((out_cnt < NSAMP) && (guard < 100000)) begin
      @(posedge clk);
      guard = guard + 1;
    end

    if (out_cnt < NSAMP) begin
      errs = errs + 1;
      $display("[FAIL] timeout: only %0d outputs", out_cnt);
    end

    for (i = 0; i < NSAMP; i = i + 1) begin
      if (out_buf[i] !== vexp[i]) begin
        errs = errs + 1;
        if (errs <= 20)
          $display("[MISMATCH] out[%0d]=%0d exp=%0d",
                   i, $signed(out_buf[i]), $signed(vexp[i]));
      end
    end

    fd = $fopen("E:/ICT/src/sim/vec_fir/hw_out.txt", "w");
    for (i = 0; i < NSAMP; i = i + 1)
      $fwrite(fd, "%0d\n", $signed(out_buf[i]));
    $fclose(fd);

    if (ev_reload_missing || ev_reload_unexpected || ev_config_missing || ev_config_invalid)
      $display("[WARN] event flags %b %b %b %b",
               ev_reload_missing, ev_reload_unexpected, ev_config_missing, ev_config_invalid);

    if (errs == 0)
      $display("==== FIR VEC ALL PASS ====");
    else
      $display("==== FIR VEC FAIL: %0d ====", errs);
    $finish;
  end

  initial begin
    #1_000_000;
    $display("==== FIR VEC TIMEOUT ====");
    $finish;
  end

endmodule
