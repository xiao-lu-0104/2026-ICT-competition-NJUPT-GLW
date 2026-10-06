`timescale 1ns/1ps
//rescue1_board64 : clock-less rescue scanner for the Wukong board bring-up.
//background: the board's 50 MHz oscillator is NOT (or no longer) on M21 --
//everything clocked by clk50 (all previous bits) sits frozen, and the JTAG
//debug hub cannot even be detected because its clock is dead.
//
//this design uses NO board clock at all:
//  - a 3-stage LUT ring oscillator provides a free-running internal clock
//  - 152 candidate pins are sampled for falling edges; "hot" flags (activity
//    within the last few seconds) are readable over JTAG via VIO -> the REAL
//    50 MHz clock input will be the permanently-hot pin, and typing in the
//    serial terminal sets the flag of the real bridge-TXD pin
//  - V16/V17/G20/G21 are additionally driven with a ~1 Hz blink, so if the
//    debug hub still cannot talk, the eyes alone tell whether the user LEDs
//    live on the V2-generation pins
//
//candidate index -> FPGA pin (first 8; full table in constraints/rescue1_board64.xdc):
//  0:M21  1:F3  2:E3  3:V16  4:V17  5:G20  6:G21  7:H7
module rescue1_board64(
  inout wire [151:0] s
);

  //---- 3-stage LUT ring oscillator (dont_touch, comb loop allowed) ----
  (* dont_touch = "true", ALLOW_COMBINATORIAL_LOOPS = "yes" *) wire r0;
  (* dont_touch = "true", ALLOW_COMBINATORIAL_LOOPS = "yes" *) wire r1;
  (* dont_touch = "true", ALLOW_COMBINATORIAL_LOOPS = "yes" *) wire r2;
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri0 (.O(r0), .I0(r2));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri1 (.O(r1), .I0(r0));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri2 (.O(r2), .I0(r1));

  wire ro_clk;
  BUFG u_ro_bg (.I(r2), .O(ro_clk));

  //---- free-running counter (also proves the ring is alive when read twice) ----
  reg [31:0] cnt;
  always @(posedge ro_clk) cnt <= cnt + 1'b1;

  //---- drive V16/V17/G20/G21 (indices 3..6) with a slow blink; all others high-Z ----
  wire blink = cnt[28];
  genvar k;
  generate
    for (k = 0; k < 152; k = k + 1) begin : g_pin
      if (k >= 3 && k <= 6)
        assign s[k] = blink;
      else
        assign s[k] = 1'bz;
    end
  endgenerate

  //---- hot flags: falling edge on any candidate, window ~few seconds ----
  reg  [151:0] cd;
  reg  [151:0] hot;
  reg  [31:0]  clr;
  integer i;
  always @(posedge ro_clk) begin
    clr <= clr + 1'b1;
    for (i = 0; i < 152; i = i + 1) begin
      cd[i] <= s[i];
      if (cd[i] && !s[i]) hot[i] <= 1'b1;
    end
    if (clr == 32'h7FFFFFFF) hot <= 152'd0;
  end

  //---- VIO probes (over JTAG) ----
  //  probe_in1[7:0]  = live levels {H7, G21, G20, V17, V16, E3, F3, M21}
  //  probe_in1[31:12]= fast free-running counter slice (changes = ring alive)
  wire [159:0] probe_hot  = {8'b0, hot};
  wire [31:0]  probe_stat = {cnt[31:12], 4'b0, s[7:0]};

  vio_resc vio_resc_u (
    .clk        (ro_clk),
    .probe_in0  (probe_hot),
    .probe_in1  (probe_stat),
    .probe_out0 ()
  );

endmodule
