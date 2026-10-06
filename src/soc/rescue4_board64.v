`timescale 1ns/1ps
//rescue4_board64 : the CORRECT-pin rescue for the V1 board.
//V1 facts (from the official V1 example projects, LED_KEY.xdc / LED.xdc):
//   sys_clk  = M22   (NOT M21 -- that pin is dead on this board)
//   sys_rst_n= H7
//   led_1[0] = H6    led_1[1] = J6   (NOT G20/G21 or V16/V17)
//   uart_rx  = F3    uart_tx  = E3
//   50 MHz crystal (official uart example: BAUD_DIV 5208 for 9600 @ 50 MHz)
//
//design: explicit IBUF/IOBUF primitives ONLY -- no 'inout' inference games.
//  - M22 = s[65] -> IBUF -> BUFG = sys_clk
//  - blink (0.67 s half-period) -> H6 = s[141], J6 = s[143]   [expect LED slowdown]
//  - UART TX 'R' (0x52) @ 9600 -> E3 = s[2]                   [expect 'RRRR...']
//  - 9-stage ring -> ro_clk: hot scan + reference stopwatch/VIO
//  - M22 rising-edge counter over 2^22 ro_clk window -> VIO probe_in2
module rescue4_board64(
  inout wire [151:0] s
);

  //---- 9-stage LUT ring oscillator (~140-200 MHz, hot-scan domain) ----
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
  wire ro_clk;
  BUFG u_ro_bg (.I(rs[8]), .O(ro_clk));

  //---- V1 system clock: M22 = s[65] -> IBUF -> BUFG ----
  wire sys_clk_raw, sys_clk;
  IBUF u_sysib (.I(s[65]), .O(sys_clk_raw));
  BUFG u_sysbg (.I(sys_clk_raw), .O(sys_clk));

  //---- blink on sys_clk: 50 MHz -> 0.67 s per half-period ----
  reg [25:0] bcnt = 26'd0;
  always @(posedge sys_clk) bcnt <= bcnt + 1'b1;
  wire blink = bcnt[24];

  //---- UART TX beacon 'R' @ 9600 (50 MHz / 9600 = 5208) ----
  localparam integer UDIV = 5208;
  reg [12:0] udiv = 13'd0;
  reg [3:0]  ubit = 4'd10;              // 1..8 data, 9 stop, 10 idle->reload
  reg [9:0]  ushf = {1'b1, 8'h52, 1'b0}; // {stop, data('R'), start}
  reg        utx  = 1'b1;
  always @(posedge sys_clk) begin
    if (udiv == UDIV - 1) begin
      udiv <= 13'd0;
      if (ubit == 4'd10) begin
        ushf <= {1'b1, 8'h52, 1'b0};
        utx  <= 1'b0;                    // start bit
        ubit <= 4'd1;
      end else begin
        utx  <= ushf[ubit];
        ubit <= ubit + 1'b1;
      end
    end else begin
      udiv <= udiv + 1'b1;
    end
  end

  //---- explicit IO buffers (no inference): 3 drivers, M22 clock-in, rest hi-Z ----
  wire [151:0] s_rd;
  generate
    genvar k;
    for (k = 0; k < 152; k = k + 1) begin : g_io
      if (k == 65) begin : g_clk
        // M22: input-only, handled by IBUF+BUFG above.  (s_rd[65] stays unused)
      end else if (k == 2) begin : g_utx
        IOBUF u_io (.IO(s[k]), .I(utx),   .T(1'b0), .O(s_rd[k]));
      end else if (k == 141 || k == 143) begin : g_led
        IOBUF u_io (.IO(s[k]), .I(blink), .T(1'b0), .O(s_rd[k]));
      end else begin : g_z
        IOBUF u_io (.IO(s[k]), .I(1'b0),  .T(1'b1), .O(s_rd[k]));
      end
    end
  endgenerate

  //---- hot flags on ro_clk (reads via the explicit IOBUFs) ----
  reg  [151:0] cd;
  reg  [151:0] hot;
  reg  [31:0]  clr;
  integer i;
  always @(posedge ro_clk) begin
    clr <= clr + 1'b1;
    for (i = 0; i < 152; i = i + 1) begin
      cd[i] <= s_rd[i];
      if (cd[i] && !s_rd[i]) hot[i] <= 1'b1;
    end
    if (clr == 32'h7FFFFFFF) hot <= 152'd0;
  end

  //---- free-running ro counter (stopwatch) ----
  reg [31:0] ro_cnt;
  always @(posedge ro_clk) ro_cnt <= ro_cnt + 1'b1;

  //---- M22 rising-edge counter over a 2^22 ro_clk window ----
  //      (50 MHz M22 vs ~140 MHz ro  ->  lat ~ 1.5e6 = 0x16xxxx)
  reg [21:0] win;
  reg [31:0] m22_cnt;
  reg [31:0] m22_lat;
  reg        m22_d;
  wire m22_e = sys_clk_raw & ~m22_d;
  always @(posedge ro_clk) begin
    m22_d <= sys_clk_raw;
    if (win == 22'h3FFFFF) begin
      m22_lat <= m22_e ? (m22_cnt + 1'b1) : m22_cnt;
      m22_cnt <= 32'd0;
      win     <= 22'd0;
    end else begin
      win <= win + 1'b1;
      if (m22_e) m22_cnt <= m22_cnt + 1'b1;
    end
  end

  //---- VIO ----
  //  probe_in0 = {8'b0, hot[151:0]}
  //  probe_in1 = {ro_cnt[31:12], 4'b0, s_rd[7:0]}
  //  probe_in2 = m22_lat[31:0]   (M22 edges per 2^22 ro_clk cycles)
  vio_resc4 vio_resc4_u (
    .clk        (ro_clk),
    .probe_in0  ({8'b0, hot}),
    .probe_in1  ({ro_cnt[31:12], 4'b0, s_rd[7:0]}),
    .probe_in2  (m22_lat),
    .probe_out0 ()
  );

endmodule
