`timescale 1ns/1ps
//rescue2_board64 : rescue scanner v2.
//changes vs rescue1:
//  1) ring = 9 LUT stages (~150-300 MHz) -- the 3-stage ring was likely ~1 GHz,
//     far above the BUFG input spec (~710 MHz), so the BUFG may never have
//     toggled.  9 stages target a safe frequency.
//  2) crossover experiment on the four LED candidates:
//        V16 <- direct r9-clock counter blink   (no BUFG)
//        V17 <- BUFG  ro_clk   counter blink
//        G20 <- direct r9-clock counter blink
//        G21 <- BUFG  ro_clk   counter blink
//     whichever pair blinks tells us BOTH the clock path that works AND which
//     generation of LED pins this board has.
//  3) hot flags + VIO unchanged (find the REAL 50 MHz clock pin = the
//     permanently-hot candidate; typing sets the bridge-TXD pin's flag).
//
//candidate index -> FPGA pin (first 8): 0:M21 1:F3 2:E3 3:V16 4:V17 5:G20 6:G21 7:H7
module rescue2_board64(
  inout wire [151:0] s
);

  //---- 9-stage LUT ring oscillator (~200 MHz) ----
  (* dont_touch = "true", ALLOW_COMBINATORIAL_LOOPS = "yes" *) wire [8:0] rs;
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri0 (.O(rs[0]), .I0(rs[8]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri1 (.O(rs[1]), .I0(rs[0]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri2 (.O(rs[2]), .I0(rs[1]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri3 (.O(rs[3]), .I0(rs[2]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri4 (.O(rs[4]), .I0(rs[3]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri5 (.O(rs[5]), .I0(rs[4]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri6 (.O(rs[6]), .I0(rs[5]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri7 (.O(rs[7]), .I0(rs[6]));
  (* dont_touch = "true" *) LUT1 #(.INIT(2'b01)) ri8 (.O(rs[8]), .I0(rs[7]));

  wire ro_raw = rs[8];

  wire ro_clk;
  BUFG u_ro_bg (.I(ro_raw), .O(ro_clk));

  //---- two blink counters: one direct on ro_raw, one on BUFG ro_clk ----
  reg [31:0] cd_d;                        //direct (no BUFG), ~0.5 Hz toggle
  always @(posedge ro_raw) cd_d <= cd_d + 1'b1;
  wire blink_d = cd_d[28];

  reg [31:0] cd_b;                        //BUFG clock
  always @(posedge ro_clk) cd_b <= cd_b + 1'b1;
  wire blink_b = cd_b[28];

  //---- drive: V16<-direct, V17<-BUFG, G20<-direct, G21<-BUFG ----
  genvar k;
  generate
    for (k = 0; k < 152; k = k + 1) begin : g_pin
      if      (k == 3 || k == 5) assign s[k] = blink_d;
      else if (k == 4 || k == 6) assign s[k] = blink_b;
      else                       assign s[k] = 1'bz;
    end
  endgenerate

  //---- hot flags on the BUFG clock ----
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

  //---- VIO probes ----
  //  probe_in1[7:0]   = levels {H7, G21, G20, V17, V16, E3, F3, M21}
  //  probe_in1[31:12] = BUFG-domain counter slice (changes = ro_clk alive)
  wire [159:0] probe_hot  = {8'b0, hot};
  wire [31:0]  probe_stat = {cd_b[31:12], 4'b0, s[7:0]};

  vio_resc2 vio_resc2_u (
    .clk        (ro_clk),
    .probe_in0  (probe_hot),
    .probe_in1  (probe_stat),
    .probe_out0 ()
  );

endmodule
