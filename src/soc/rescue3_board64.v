`timescale 1ns/1ps
//rescue3_board64 : F23 candidate-clock beacon.
//context: on this board M21 (documented 50 MHz clock) is DEAD (verified: constant 0),
//but F23 (s[73]) shows CONTINUOUS activity in the hot scan.  If the crystal is
//actually wired to F23 on this batch, feeding F23 into BUFG should wake everything:
//  - blink on the f23 clock drives ALL six user-LED candidates:
//      s[3]=V16 s[4]=V17 s[5]=G20 s[6]=G21 s[125]=D5 s[126]=D6
//  - UART TX beacon, repeating 'R' (0x52) @ 115200 *assuming F23 = 50 MHz*, on E3 = s[2]
//  - ring oscillator (9 stages, ~140-200 MHz, verified alive in rescue2) still runs
//    the hot scan and a free counter
//  - F23 edge counter measured over a fixed ro_clk window (VIO probe_in2):
//      window = 2^22 ro_clk cycles; F23 = 50 MHz & ro = 140 MHz -> count ~1.50e6
//      (riddle of the true F23 frequency solved in one reading)
//candidate index -> pin: 0:M21 1:F3 2:E3 3:V16 4:V17 5:G20 6:G21 7:H7 ... 73:F23
module rescue3_board64(
  inout wire [151:0] s
);

  //---- 9-stage LUT ring oscillator (known-good from rescue2) ----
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

  //---- candidate board clock: F23 (s[73]) -> IBUF -> BUFG ----
  //  XDC: set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets {s[73]}]
  wire f23_clk;
  BUFG u_f23_bg (.I(s[73]), .O(f23_clk));

  //---- blink on the f23 domain -> six LED candidates ----
  reg [25:0] bcnt = 26'd0;
  always @(posedge f23_clk) bcnt <= bcnt + 1'b1;
  wire blink = bcnt[24];               // 50 MHz: 0.67 s half-period

  //---- UART TX beacon 'R' @ 115200 (assumes 50 MHz) ----
  //  frame: start(0), 8'h52 ('R', LSB first), stop(1).  bit time = 434 f23 clocks.
  localparam integer UDIV = 434;
  reg [15:0] udiv = 16'd0;
  reg [3:0]  ubit = 4'd10;             // 0 unused; 1..8 data; 9 stop; 10 idle->reload
  reg [9:0]  ushf = {1'b1, 8'h52, 1'b0}; // {stop, data, start}
  reg        utx  = 1'b1;
  always @(posedge f23_clk) begin
    if (udiv == UDIV - 1) begin
      udiv <= 16'd0;
      if (ubit == 4'd10) begin
        ushf <= {1'b1, 8'h52, 1'b0};
        utx  <= 1'b0;                  // start bit
        ubit <= 4'd1;
      end else begin
        utx  <= ushf[ubit];            // data bits, then stop
        ubit <= ubit + 1'b1;
      end
    end else begin
      udiv <= udiv + 1'b1;
    end
  end

  //---- drive the pins ----
  genvar k;
  generate
    for (k = 0; k < 152; k = k + 1) begin : g_pin
      if      (k == 2)  assign s[k] = utx;      // E3 UART TX
      else if (k == 3 || k == 4 || k == 5 || k == 6 || k == 125 || k == 126)
                        assign s[k] = blink;    // six LED candidates
      else              assign s[k] = 1'bz;
    end
  endgenerate

  //---- hot flags on ro_clk (unchanged from rescue2) ----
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

  //---- free-running ro counter (stopwatch) ----
  reg [31:0] ro_cnt;
  always @(posedge ro_clk) ro_cnt <= ro_cnt + 1'b1;

  //---- F23 rising-edge counter over a fixed ro_clk window (2^22 cycles) ----
  reg [21:0] win;
  reg [31:0] f23_cnt;
  reg [31:0] f23_lat;
  reg        f23_d;
  wire f23_e = s[73] & ~f23_d;          // rising edge seen by ro_clk
  always @(posedge ro_clk) begin
    f23_d <= s[73];
    if (win == 22'h3FFFFF) begin
      f23_lat <= f23_e ? (f23_cnt + 1'b1) : f23_cnt;
      f23_cnt <= 32'd0;
      win     <= 22'd0;
    end else begin
      win <= win + 1'b1;
      if (f23_e) f23_cnt <= f23_cnt + 1'b1;
    end
  end

  //---- VIO probes ----
  //  probe_in0 = {8'b0, hot[151:0]}
  //  probe_in1 = {ro_cnt[31:12], 4'b0, s[7:0]}     -- stopwatch + key pin snapshot
  //  probe_in2 = f23_lat[31:0]                     -- F23 edges per 2^22 ro_clk
  vio_resc3 vio_resc3_u (
    .clk        (ro_clk),
    .probe_in0  ({8'b0, hot}),
    .probe_in1  ({ro_cnt[31:12], 4'b0, s[7:0]}),
    .probe_in2  (f23_lat),
    .probe_out0 ()
  );

endmodule
