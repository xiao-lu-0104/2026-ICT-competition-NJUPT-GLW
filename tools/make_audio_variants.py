"""Generate isolated audio variants; never edit the frozen grading modules.

The audio candidate uses P_SCHED_EN=0: CPU block mode and continuous audio
share the same FIR exclusively. Original scheduler remains in grading L054.
Regeneration checks each replacement occurs exactly once.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def replace(s, old, new):
    if s.count(old) != 1:
        raise SystemExit(f"Audio generation anchor changed: {old[:80]!r}")
    return s.replace(old, new, 1)


def main():
    # Size the next AXI burst in beats, avoiding byte-add -> page-subtract ->
    # variable shift on the critical e_rb/e_wb path. AXI bursts are aligned and
    # never cross a 4KiB boundary. At the boundary the next page is full again.
    d = (ROOT / "src/axi/dma6.v").read_text()
    d = replace(d, "module dma6 #(", "module dma6_audio #(")
    # The queue holds at most 63 beats. Cap the nominal burst BEFORE the
    # remaining-count/page comparisons, removing the extra serial min() from
    # calc_side -> prefill -> w_need_r. This does not add a pipeline cycle.
    d = replace(d, "  reg [8:0] wnext_b_r, w_need_r;", "  reg [8:0] wnext_b_r;\n  reg [5:0] w_need_r;")
    d = replace(d, "  //master\n", """  // min(calc_side(...), limit), with limit in 1..63. The zero->one
  // correction commutes with min(limit) because the limit is nonzero.
  function [5:0] calc_prefill;
    input [31:0] addr, rem;
    input [1:0] bcfg;
    input lng;
    input [2:0] beat_size;
    input [5:0] limit;
    reg [5:0] side;
    reg [10:0] b_l;
    begin
      if (lng) side=limit;
      else case (bcfg)
        0: side=1; 1: side=4; 2: side=8; default: side=16;
      endcase
      if (side>limit) side=limit;
      if (rem[31:6]==0 && rem[5:0]<side) side=rem[5:0];
      case (beat_size)
        4: b_l=(13'h1000-{1'b0,addr[11:0]})>>4;
        3: b_l=(13'h1000-{1'b0,addr[11:0]})>>3;
        default: b_l=(13'h1000-{1'b0,addr[11:0]})>>2;
      endcase
      if (b_l[10:6]==0 && b_l[5:0]<side) side=b_l[5:0];
      calc_prefill=(side==0)?6'd1:side;
    end
  endfunction

  //master
""")
    d = replace(d, """        w_need_r <= (calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size) > prefill) ?
                    prefill : calc_side(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size);""",
                "        w_need_r <= calc_prefill(e_wdst, e_wcnt, e_wbcfg, e_wlong, e_size, prefill[5:0]);")
    for side, address, beats in [("r", "e_rsrc", "e_rb"), ("w", "e_wdst", "e_wb")]:
        old = f"""  wire [12:0] {side}add_l = {{1'b0, {address}[11:0]}} + {side}burst_bytes;
  wire [12:0] {side}boundary = 13'h1000 - {{1'b0, {side}add_l[11:0]}};
  wire [10:0] {side}b_l = (e_size == 4) ? {side}boundary[12:4] :
                     (e_size == 3) ? {side}boundary[12:3] : {side}boundary[12:2];"""
        new = f"""  wire [10:0] {side}page = (e_size==4) ? 11'd256 : (e_size==3) ? 11'd512 : 11'd1024;
  wire [10:0] {side}page_left = (e_size==4) ? (11'd256-{{3'b0,{address}[11:4]}}) :
                                  (e_size==3) ? (11'd512-{{2'b0,{address}[11:3]}}) :
                                               (11'd1024-{{1'b0,{address}[11:2]}});
  wire [10:0] {side}page_after = {side}page_left - {{2'b0,{beats}}};
  wire [10:0] {side}b_l = ({side}page_after==0) ? {side}page : {side}page_after;"""
        d = replace(d, old, new)
    (ROOT / "src/audio/dma6_audio.v").write_text("// Generated audio-only DMA boundary arithmetic candidate.\n" + d)
    # Only the second synchronizer stage feeds receive logic. A third history
    # register detects edges without exposing the metastability capture stage.
    u = (ROOT / "src/uart/uart.v").read_text()
    u = replace(u, "module uart #(", "module uart_audio #(")
    u = replace(u, "  reg [1:0]rxd_sync;", '  (* ASYNC_REG="TRUE" *) reg [1:0]rxd_sync;\n  reg rxd_last;')
    u = replace(u, "rxd_sync[1] && !rxd_sync[0]", "rxd_last && !rxd_sync[1]")
    u = replace(u, "      rxd_sync <= 2'b11;", "      rxd_sync <= 2'b11;\n      rxd_last <= 1'b1;")
    u = replace(u, "      rxd_sync <= {rxd_sync[0], rxd};", "      rxd_sync <= {rxd_sync[0], rxd};\n      rxd_last <= rxd_sync[1];")
    (ROOT / "src/audio/uart_audio.v").write_text("// Generated audio-only UART CDC fix.\n" + u)
    s = (ROOT / "src/axi/fir_wrap.v").read_text()
    s = replace(s, "module fir_wrap #(", "module fir_wrap_audio #(")
    s = replace(s, "  input   wire             sc_err\n", """  input   wire             sc_err,
  input wire [63:0] audio_input_data,
  input wire audio_input_valid,
  output wire audio_input_ready,
  output wire [63:0] audio_output_data,
  output wire audio_output_valid,
  input wire audio_output_ready,
  output wire audio_active, audio_bypass, audio_snap_req,
  input wire audio_snap_busy, audio_snap_valid,
  input wire [31:0] audio_rx_overruns, audio_tx_underruns
""")
    s = replace(s, "F_DRAIN=3'd6;", "F_DRAIN=3'd6, F_AUDIO=3'd7;")
    anchor = "  //fir core stream ports\n"
    s = replace(s, anchor, """  // Audio CSR page 0x200, separate from legacy low-six-bit aliases.
  // This candidate is built with scheduler disabled. Enable is queued until
  // an existing CPU block has committed its output; disable aborts audio and
  // invalidates core history/coeff state before CPU ownership is restored.
  reg audio_request, audio_bypass_r, audio_session;
  reg [31:0] audio_inputs, audio_outputs, audio_inputs_s, audio_outputs_s;
  wire audio_ctrl_write = bus_wr && sw_addr[11:0]==12'h200;
  assign audio_active = audio_session && f_state==F_AUDIO;
  assign audio_bypass = audio_bypass_r;
  assign audio_snap_req = bus_wr && sw_addr[11:0]==12'h210 && wmask_l[0] && wdat_l[0];
  always @(posedge clk) begin
    if (!reset_n) begin audio_request<=0; audio_bypass_r<=1; end
    else if (audio_ctrl_write && wmask_l[0]) begin
      audio_request<=wdat_l[0]; audio_bypass_r<=wdat_l[1];
    end
    if (!reset_n || !audio_active) begin audio_inputs<=0; audio_outputs<=0; end
    else begin
      if (audio_input_valid && audio_input_ready) audio_inputs<=audio_inputs+4;
      if (audio_output_valid && audio_output_ready) audio_outputs<=audio_outputs+4;
    end
    if (!reset_n) begin audio_inputs_s<=0; audio_outputs_s<=0; end
    else if (audio_snap_req && !audio_snap_busy) begin
      audio_inputs_s<=audio_inputs; audio_outputs_s<=audio_outputs;
    end
  end

""" + anchor)
    s = replace(s, "      coeff_ver <= 32'd0;", "      coeff_ver <= 32'd0;\n      audio_session <= 1'b0;")
    s = replace(s, "      if (f_state == F_IDLE) begin\n        if ((start_d || sch_start_d) && !busy_r) begin", """      if (audio_session && !audio_request) begin
        f_state<=F_IDLE; busy_r<=0; done_r<=0; core_rst_r<=1;
        init_done<=0; coeff_dirty<=1; audio_session<=0;
      end else if (f_state == F_IDLE) begin
        if (audio_request && !busy_r) begin
          audio_session<=1; busy_r<=1; done_r<=0;
          coeff_idx<=0; core_rst_r<=1; rst_cnt<=0;
          init_done<=0; coeff_dirty<=1; f_state<=F_RESET;
        end else if ((start_d || sch_start_d) && !busy_r) begin""")
    s = replace(s, "          f_state <= F_RUN;\n          init_done <= 1'b1;", "          f_state <= audio_session ? F_AUDIO : F_RUN;\n          init_done <= 1'b1;")
    old = """                    (busy_r && (s_awaddr[31:12] == 20'h40000) &&
                     (s_awaddr[11:8] == 4'h1) && (s_awaddr[7:2] <= 6'd40));"""
    new = old[:-1].replace("(busy_r &&", "((busy_r || audio_request || audio_session) &&", 1) + """ ||
                    ((audio_request || audio_session) && s_awaddr[31:12]==20'h40000 &&
                     s_awaddr[11:8]==0 && s_awaddr[5:2]==0);"""
    s = replace(s, old, new)
    s = replace(s, "    end else if (read_addr[11:8] == 4'h3) begin", """    end else if (read_addr[11:8] == 4'h2) begin
      case (read_addr[7:2])
        0: rd_mux32={30'd0,audio_bypass_r,audio_request};
        1: rd_mux32={27'd0,audio_snap_valid,audio_snap_busy,audio_bypass_r,audio_active,audio_request};
        2: rd_mux32=audio_rx_overruns;
        3: rd_mux32=audio_tx_underruns;
        4: rd_mux32=0;
        5: rd_mux32=audio_inputs_s;
        6: rd_mux32=audio_outputs_s;
        7: rd_mux32=32'h0000_0100;
        default: rd_mux32=0;
      endcase
    end else if (read_addr[11:8] == 4'h3) begin""")
    s = replace(s, "  //fir core\n", """  wire core_s_ready, core_m_valid;
  wire [63:0] core_m_data;
  assign s_axis_data_tready = !audio_session && core_s_ready;
  assign m_axis_data_tvalid = !audio_session && core_m_valid;
  assign m_axis_data_tdata = core_m_data;
  assign audio_input_ready = audio_active && core_s_ready;
  assign audio_output_valid = audio_active && core_m_valid;
  assign audio_output_data = core_m_data;

  //fir core (one physical four-lane instance for CPU blocks and audio)
""")
    for old, new in [
        (".s_axis_data_tvalid(s_axis_data_tvalid)", ".s_axis_data_tvalid(audio_active ? audio_input_valid : s_axis_data_tvalid)"),
        (".s_axis_data_tready(s_axis_data_tready)", ".s_axis_data_tready(core_s_ready)"),
        (".s_axis_data_tdata(s_axis_data_tdata)", ".s_axis_data_tdata(audio_active ? audio_input_data : s_axis_data_tdata)"),
        (".m_axis_data_tvalid(m_axis_data_tvalid)", ".m_axis_data_tvalid(core_m_valid)"),
        (".m_axis_data_tready(m_axis_data_tready)", ".m_axis_data_tready(audio_active ? audio_output_ready : m_axis_data_tready)"),
        (".m_axis_data_tdata(m_axis_data_tdata)", ".m_axis_data_tdata(core_m_data)"),
    ]:
        s = replace(s, old, new)
    (ROOT / "src/audio/fir_wrap_audio.v").write_text("// Generated by tools/make_audio_variants.py; audio candidate only.\n" + s)

    s = (ROOT / "src/soc/soc_top_dual64.v").read_text()
    s = replace(s, "module soc_top_dual64 #(", "module soc_top_audio #(")
    s = replace(s, "  uart #(\n", "  uart_audio #(\n")
    s = replace(s, "  dma6 #(\n", "  dma6_audio #(\n")
    s = replace(s, "  output  wire  lockup\n", """  output  wire  lockup,
  input wire audio_bclk, audio_lrck, adc_din,
  input wire audio_logic_clk, bclk_sample_enable, bclk_fall_enable,
  output wire dac_dout
""")
    anchor = "  wire rst_n_dat = rst_dat_s2;\n"
    s = replace(s, anchor, anchor + """  wire audio_active, audio_bypass, audio_snap_req, audio_snap_busy, audio_snap_valid;
  wire [63:0] audio_input_data, audio_output_data;
  wire audio_input_valid, audio_input_ready, audio_output_valid, audio_output_ready;
  wire [15:0] audio_rx_data, audio_tx_data;
  wire audio_rx_valid, audio_rx_ready, audio_tx_valid, audio_tx_ready;
  wire [31:0] audio_rx_overruns_raw, audio_tx_underruns_raw;
  wire [31:0] audio_rx_overruns, audio_tx_underruns;
  // Registered mode reset source; no state decoder in an asynchronous reset
  // path. The IO block then releases reset synchronously in each domain.
  reg audio_io_reset_n;
  always @(posedge clk_fast or negedge rst_n_dat) begin
    if (!rst_n_dat) audio_io_reset_n<=0;
    else audio_io_reset_n<=audio_active;
  end
  i2s_audio_master_io audio_io (
    .reset_n(audio_io_reset_n), .data_clk(clk_fast),
    .audio_mclk(audio_logic_clk), .audio_bclk(audio_bclk), .bclk_sample_enable(bclk_sample_enable), .bclk_fall_enable(bclk_fall_enable),
    .audio_lrck(audio_lrck), .adc_din(adc_din), .dac_dout(dac_dout),
    .rx_data(audio_rx_data), .rx_valid(audio_rx_valid), .rx_ready(audio_rx_ready),
    .tx_data(audio_tx_data), .tx_valid(audio_tx_valid), .tx_ready(audio_tx_ready),
    .audio_rx_overruns(audio_rx_overruns_raw), .audio_tx_underruns(audio_tx_underruns_raw)
  );
  audio_quad_stream audio_stream (
    .clk(clk_fast), .rst(!rst_n_dat || !audio_active), .bypass(audio_bypass),
    .s_data(audio_rx_data), .s_valid(audio_rx_valid), .s_ready(audio_rx_ready),
    .m_data(audio_tx_data), .m_valid(audio_tx_valid), .m_ready(audio_tx_ready),
    .fir_s_data(audio_input_data), .fir_s_valid(audio_input_valid), .fir_s_ready(audio_input_ready),
    .fir_m_data(audio_output_data), .fir_m_valid(audio_output_valid), .fir_m_ready(audio_output_ready)
  );
  audio_status_snapshot audio_snapshot (
    .data_clk(clk_fast), .data_reset_n(rst_n_dat), .audio_clk(audio_logic_clk), .reset_n(reset_n),
    .request(audio_snap_req), .source_rx_overruns(audio_rx_overruns_raw),
    .source_tx_underruns(audio_tx_underruns_raw), .busy(audio_snap_busy), .valid(audio_snap_valid),
    .rx_overruns(audio_rx_overruns), .tx_underruns(audio_tx_underruns)
  );
""")
    s = replace(s, "  fir_wrap #(\n", "  fir_wrap_audio #(\n")
    s = replace(s, "    .o_done(fir_done_pulse),", """    .o_done(fir_done_pulse),
    .audio_input_data(audio_input_data), .audio_input_valid(audio_input_valid), .audio_input_ready(audio_input_ready),
    .audio_output_data(audio_output_data), .audio_output_valid(audio_output_valid), .audio_output_ready(audio_output_ready),
    .audio_active(audio_active), .audio_bypass(audio_bypass), .audio_snap_req(audio_snap_req),
    .audio_snap_busy(audio_snap_busy), .audio_snap_valid(audio_snap_valid),
    .audio_rx_overruns(audio_rx_overruns), .audio_tx_underruns(audio_tx_underruns),""")
    (ROOT / "src/audio/soc_top_audio.v").write_text("// Generated by tools/make_audio_variants.py; audio candidate only.\n" + s)
    s = (ROOT / "src/audio/i2s_audio_io.v").read_text()
    s = replace(s, "module i2s_audio_io #(", "module i2s_audio_master_io #(")
    s = replace(s, "  input wire audio_bclk,", "  input wire audio_mclk, audio_bclk,\n  input wire bclk_sample_enable, bclk_fall_enable,")
    s = replace(s, "  reg clock_seen, word_active, previous_lrck;", """  // Oversample the external serial DATA bit. It is stable for four MCLK
  // periods. Sample the shift register in phase2->3, one MCLK after BCLK
  // rises, so the two-stage synchronizer has settled even for ADC tCO=40ns.
  (* ASYNC_REG="TRUE" *) reg adc_s1, adc_s2;
  always @(posedge audio_mclk) begin
    if (!audio_reset_s2) begin adc_s1<=0;adc_s2<=0;end
    else begin adc_s1<=adc_din;adc_s2<=adc_s1;end
  end
  reg clock_seen, word_active, previous_lrck;""")
    s = replace(s, "wire [23:0] adc_word = {input_shift[22:0], adc_din};", "wire [23:0] adc_word = {input_shift[22:0], adc_s2};")
    s = s.replace("posedge audio_bclk", "posedge audio_mclk").replace(".w_clk(audio_bclk)", ".w_clk(audio_mclk)").replace(".r_clk(audio_bclk)", ".r_clk(audio_mclk)")
    # Readiness crossings use the already synchronized LOCAL reset. Raw mode
    # reset drives only one reset synchronizer per receiving clock domain.
    for old in ["      audio_ready_s1 <= 0; audio_ready_s2 <= 0;\n",
                "      data_ready_s1 <= 0; data_ready_s2 <= 0;\n",
                "      audio_ready_s1 <= audio_reset_s2; audio_ready_s2 <= audio_ready_s1;\n",
                "      data_ready_s1 <= data_reset_s2; data_ready_s2 <= data_ready_s1;\n"]:
        s = replace(s, old, "")
    s = replace(s, "  wire data_enabled =", """  always @(posedge data_clk) begin
    if (!data_reset_s2) begin audio_ready_s1<=0;audio_ready_s2<=0;end
    else begin audio_ready_s1<=audio_reset_s2;audio_ready_s2<=audio_ready_s1;end
  end
  always @(posedge audio_mclk) begin
    if (!audio_reset_s2) begin data_ready_s1<=0;data_ready_s2<=0;end
    else begin data_ready_s1<=data_reset_s2;data_ready_s2<=data_ready_s1;end
  end
  wire data_enabled =""")
    s = s.replace("//Counters belong to audio_bclk.", "//Counters belong to audio_mclk.")
    s = replace(s, "wire left_start = audio_enabled", "wire left_start = bclk_sample_enable && audio_enabled")
    s = replace(s, "wire adc_complete = audio_enabled", "wire adc_complete = bclk_sample_enable && audio_enabled")
    s = replace(s, "    end else begin\n      clock_seen <= 1;", "    end else if (bclk_sample_enable) begin\n      clock_seen <= 1;")
    # Counter/state flops feeding a snapshot must change only on MCLK edges,
    # including when the data-domain mode request asserts the IO reset.
    s = replace(s, "  always @(posedge audio_mclk or negedge reset_n) begin\n    if (!reset_n) begin\n      clock_seen", "  always @(posedge audio_mclk) begin\n    if (!audio_reset_s2) begin\n      clock_seen")
    s = replace(s, "  always @(negedge audio_bclk or negedge reset_n) begin\n    if (!reset_n) dac_dout <= 0;", """  (* ASYNC_REG="TRUE" *) reg dac_reset_s1, dac_reset_s2;
  always @(negedge audio_bclk or negedge reset_n) begin
    if (!reset_n) begin dac_reset_s1<=0;dac_reset_s2<=0;end
    else begin dac_reset_s1<=1;dac_reset_s2<=dac_reset_s1;end
  end
  always @(negedge audio_bclk or negedge dac_reset_s2) begin
    if (!dac_reset_s2) dac_dout <= 0;""")
    (ROOT / "src/audio/i2s_audio_master_io.v").write_text("// Generated master-clock/enable variant; FIFO clocks are MCLK, not output BCLK.\n" + s)
    s = (ROOT / "src/firmware/main.c").read_text()
    control = (ROOT / "src/audio/audio_control.inc").read_text()
    s = replace(s, "int main(void)\n", control + "\nint main(void)\n")
    s = replace(s, "#ifdef FW_LATENCY_ONLY\n", "#ifdef FW_AUDIO_SELFTEST\n  audio_cpu_selftest();\n  while (1) { }\n#elif defined(FW_LATENCY_ONLY)\n")
    s = replace(s, "      if ((c == 'p') || (c == 'P'))", """      if ((c=='p'||c=='P'||c=='e'||c=='E'||c=='w'||c=='W'||c=='k'||c=='K') && audio_stop()) continue;
      if (c=='a'||c=='A') audio_start(0u);
      else if (c=='d'||c=='D') audio_start(1u);
      else if (c=='x'||c=='X') {if (!audio_stop()) print_str("AUDIO STOPPED");}
      else if (c=='q'||c=='Q') audio_status();
      else if ((c == 'p') || (c == 'P'))""")
    s = replace(s, "static void help_line(void)\n{", "static void help_line(void)\n{\n  print_str(\"AUDIO: a=FIR d=bypass x=stop q=snapshot\");")
    (ROOT / "src/audio/main_audio.c").write_text("/* Generated audio candidate; grading main.c unchanged. */\n" + s)
    print("AUDIO VARIANTS GENERATED; frozen modules unchanged; use four-lane core, scheduler disabled")


if __name__ == "__main__":
    main()
