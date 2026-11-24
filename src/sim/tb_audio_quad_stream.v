`timescale 1ns/1ps
module tb_audio_quad_stream;
  reg clk = 0;
  always #3.846 clk = ~clk;
  reg rst = 1, bypass = 1;
  reg [15:0] s_data = 0;
  reg s_valid = 0;
  wire s_ready;
  wire [15:0] m_data;
  wire m_valid;
  reg m_ready = 0;
  wire [63:0] fs_data, fm_data;
  wire fs_valid, fs_ready, fm_valid, fm_ready;
  wire core_s_ready, core_m_valid;
  reg allow_input = 1, allow_result = 1, random_stalls = 0;
  reg [31:0] rng = 32'h13579bdf;
  reg reload_valid = 0, reload_last = 0, config_valid = 0;
  reg [15:0] reload_data = 0;
  wire reload_ready, config_ready;
  wire er0, er1, ec0, ec1;
  integer epoch = 0, received = 0, accepted = 0, groups_in = 0, groups_out = 0;
  integer total_checked = 0, cycles = 0;
  reg held_out = 0, held_fir = 0;
  reg [15:0] held_out_data;
  reg [63:0] held_fir_data;
  assign fs_ready = core_s_ready && allow_input;
  assign fm_valid = core_m_valid && allow_result;
  audio_quad_stream dut (
    .clk(clk), .rst(rst), .bypass(bypass),
    .s_data(s_data), .s_valid(s_valid), .s_ready(s_ready),
    .m_data(m_data), .m_valid(m_valid), .m_ready(m_ready),
    .fir_s_data(fs_data), .fir_s_valid(fs_valid), .fir_s_ready(fs_ready),
    .fir_m_data(fm_data), .fir_m_valid(fm_valid), .fir_m_ready(fm_ready)
  );
  // Actual production four-lane arithmetic, symmetric 82 taps and Q15.
  filt_fir_fixed_core_quad #(
    .P_TAPS(82), .P_DATA_FRAC_BITS(15), .P_COEFF_FRAC_BITS(15),
    .P_OUTPUT_FRAC_BITS(15)
  ) fir (
    .iw_clk(clk), .iw_rst(rst), .iw_hist_clr(1'b0),
    .s_axis_data_tdata(fs_data), .s_axis_data_tvalid(fs_valid && allow_input),
    .s_axis_data_tready(core_s_ready),
    .m_axis_data_tdata(fm_data), .m_axis_data_tvalid(core_m_valid),
    .m_axis_data_tready(fm_ready && allow_result),
    .s_axis_reload_tdata(reload_data), .s_axis_reload_tvalid(reload_valid),
    .s_axis_reload_tready(reload_ready), .s_axis_reload_tlast(reload_last),
    .s_axis_config_tdata(32'd0), .s_axis_config_tvalid(config_valid),
    .s_axis_config_tready(config_ready), .s_axis_config_tlast(1'b1),
    .event_s_reload_tlast_missing(er0), .event_s_reload_tlast_unexpected(er1),
    .event_s_config_tlast_missing(ec0), .event_config_invalid(ec1)
  );
  function signed [15:0] sample;
    input integer n;
    begin sample = n * 7919 + epoch * 31337 + 16383; end
  endfunction
  function [15:0] coefficient;
    input integer k;
    begin
      case (k)
        0,81: coefficient = 16384;
        20,61: coefficient = 8192;
        40,41: coefficient = 4096;
        default: coefficient = 0;
      endcase
    end
  endfunction
  function group_mode;
    input integer n;
    begin group_mode = ((n/4) % 3) != 1; end
  endfunction
  // Independent full convolution and signed division/remainder rounding.
  function [15:0] expected;
    input integer n;
    integer k;
    reg signed [63:0] acc, q, remn, term;
    begin
      acc = 0;
      for (k = 0; k < 82; k = k + 1) begin
        if (n >= k) begin
          term = sample(n-k);
          acc = acc + term * coefficient(k);
        end
      end
      q = acc / 32768;
      remn = acc % 32768;
      if (remn < 0) remn = -remn;
      if (remn > 16384 || (remn == 16384 && (q % 2 != 0)))
        q = q + ((acc < 0) ? -1 : 1);
      if (q > 32767) q = 32767;
      if (q < -32768) q = -32768;
      expected = group_mode(n) ? sample(n) : q[15:0];
    end
  endfunction
  always @(negedge clk) begin
    if (random_stalls) begin
      rng <= {rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
      m_ready <= rng[0] || rng[3];
      allow_input <= rng[2];
      allow_result <= rng[4];
    end
  end
  always @(posedge clk) begin
    cycles <= cycles + 1;
    if (rst) begin
      received <= 0; accepted <= 0; groups_in <= 0; groups_out <= 0;
      held_out <= 0; held_fir <= 0;
    end else begin
      if (er0 || er1 || ec0 || ec1) $fatal(1,"Unexpected coefficient event");
      if (held_out && (!m_valid || m_data !== held_out_data))
        $fatal(1,"Audio output changed under backpressure");
      if (held_fir && (!fs_valid || fs_data !== held_fir_data))
        $fatal(1,"FIR input changed under backpressure");
      held_out <= m_valid && !m_ready; held_out_data <= m_data;
      held_fir <= fs_valid && !fs_ready; held_fir_data <= fs_data;
      if (s_valid && s_ready) accepted <= accepted + 1;
      if (fs_valid && fs_ready) groups_in <= groups_in + 1;
      if (fm_valid && fm_ready) groups_out <= groups_out + 1;
      if (m_valid && m_ready) begin
        if (received >= accepted || m_data !== expected(received))
          $fatal(1,"Audio epoch=%0d n=%0d got=%h expected=%h",epoch,received,m_data,expected(received));
        received <= received + 1;
        total_checked <= total_checked + 1;
      end
    end
  end
  task initialize;
    integer k;
    begin
      @(negedge clk);
      random_stalls = 0; rst = 1; s_valid = 0;
      reload_valid = 0; config_valid = 0; m_ready = 0;
      allow_input = 1; allow_result = 1;
      repeat (4) @(negedge clk);
      epoch = epoch + 1; rst = 0;
      for (k = 0; k < 41; k = k + 1) begin
        reload_data = coefficient(k); reload_valid = 1; reload_last = k == 40;
        @(posedge clk); while (!reload_ready) @(posedge clk);
        @(negedge clk);
      end
      reload_valid = 0; reload_last = 0; config_valid = 1;
      @(posedge clk); while (!config_ready) @(posedge clk);
      @(negedge clk); config_valid = 0;
    end
  endtask
  task push;
    input integer n;
    begin
      @(negedge clk);
      s_data = sample(n); s_valid = 1;
      // Mid-group toggles must not change the mode captured at its first beat.
      bypass = (n % 4 == 0) ? group_mode(n) : !group_mode(n);
      @(posedge clk); while (!s_ready) @(posedge clk);
      @(negedge clk); s_valid = 0;
    end
  endtask
  task run_stream;
    integer n;
    begin
      @(negedge clk); random_stalls = 1;
      for (n = 0; n < 128; n = n + 1) begin
        repeat (n % 5) @(negedge clk);
        push(n);
      end
      wait (received == 128);
      @(negedge clk); random_stalls = 0; m_ready = 1;
      repeat (30) @(negedge clk);
      if (accepted != 128 || received != 128 || groups_in != 32 || groups_out != 32)
        $fatal(1,"Audio accounting in=%0d out=%0d groups=%0d/%0d",accepted,received,groups_in,groups_out);
    end
  endtask
  integer n;
  initial begin
    initialize(); run_stream();
    initialize(); push(0); push(1); // Reset an incomplete group.
    initialize(); run_stream();
    initialize(); allow_input = 0;
    for (n=0;n<4;n=n+1) push(n);
    repeat (20) @(negedge clk);
    if (!fs_valid || fs_ready) $fatal(1,"ISSUE stall not reached");
    initialize(); run_stream();
    initialize(); allow_result = 0;
    for (n=0;n<4;n=n+1) push(n);
    wait (core_m_valid); repeat (10) @(negedge clk);
    initialize(); run_stream();
    initialize();
    for (n=0;n<4;n=n+1) push(n);
    wait (m_valid); repeat (10) @(negedge clk);
    initialize(); run_stream();
    $display("AUDIO QUAD STREAM ALL PASS: %0d samples, real 82-tap FIR, bypass history, mode boundaries, stalls, reset in all four stages",total_checked);
    $finish;
  end
  initial begin #2000000; $fatal(1,"Audio quad watchdog"); end
endmodule
