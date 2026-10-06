`timescale 1ns/1ps
//scan_board64 : JTAG-driven pin scanner for the Wukong board bring-up.
//purpose: find the real FPGA pins for the USB bridge UART and the user LEDs
//         on this board batch, and verify the 50 MHz clock, without relying
//         on any LED / serial / documented mapping.
//
//how it works:
//  - auto sweep: every 3 s the design advances one candidate pin; during that
//    slot the selected pin transmits  "P<kk> "  (kk = candidate index, 115200 8N1)
//    as fast as possible. If the PC terminal ever shows "P<kk>", then
//    candidates[kk] is the real bridge-RX pin (FPGA -> PC direction).
//  - every candidate pin also feeds a falling-edge activity detector; the
//    "hot" flags (activity within the last ~335 ms) are readable via VIO
//    (JTAG). Type characters in the terminal, then read the VIO -> typing on
//    the real bridge-TX pin sets that pin's flag (PC -> FPGA direction).
//  - probe_in1 low bits: [0]=H7 level, [1]=cand[15] (E3) level,
//    [2]=cand[19] (F3) level, [31:16]=free-running clock counter (changes if
//    the M21 50 MHz oscillator is alive).
//
//candidate index -> FPGA pin (BGA ball):
//   0:A2   1:A3   2:A4   3:A5   4:B1   5:B2   6:B4   7:B5   8:C4   9:D1
//  10:D4  11:D5  12:D6  13:E1  14:E2  15:E3  16:E5  17:E6  18:F2  19:F3
//  20:F4  21:G1  22:G2  23:G4  24:G5  25:G6  26:G7  27:G8  28:H1  29:H2
//  30:H4  31:H6  32:J1  33:J4  34:J6  35:J8  36:K1  37:K2  38:L2  39:L3
//  40:L4  41:M1  42:M2  43:M4  44:M5  45:M7  46:N1  47:N2  48:N3  49:N4
//  50:N6  51:P1  52:P3  53:P4  54:R1  55:R2  56:R3  57:T2  58:T3  59:T4
//  60:T5  61:U1  62:U2  63:U4  64:U5  65:V16 66:V17 67:G20 68:G21
module scan_board64(
  input  wire clk50,          //M21 50 MHz oscillator
  input  wire h7,             //SW2/KEY0 reset button level (probe only)
  inout  wire [68:0] cand     //69 candidate pins (see table above)
);

  //---- clock liveness counter ----
  reg [25:0] tick;
  always @(posedge clk50) tick <= tick + 1'b1;

  //---- 3 s slot generator (50 MHz * 3 = 150,000,000 cycles) ----
  reg [27:0] slot_t;
  reg [6:0]  slot;
  always @(posedge clk50) begin
    if (slot_t == 28'd149_999_999) begin
      slot_t <= 28'd0;
      slot   <= (slot == 7'd68) ? 7'd0 : (slot + 1'b1);
    end else begin
      slot_t <= slot_t + 1'b1;
    end
  end

  //---- UART transmitter @115200 8N1 (divisor 434), message ROM "P<kk> " ----
  reg        tbusy;
  reg [9:0]  tsr;          //{stop, d[7:0], start}
  reg [3:0]  tbit;
  reg [8:0]  bcnt;
  reg [1:0]  phase;
  reg [7:0]  nextb;

  always @(*) begin
    case (phase)
      2'd0:    nextb = 8'h50;                    //'P'
      2'd1:    nextb = 8'h30 + (slot / 7'd10);
      2'd2:    nextb = 8'h30 + (slot % 7'd10);
      default: nextb = 8'h20;                    //' '
    endcase
  end

  always @(posedge clk50) begin
    if (!tbusy) begin
      tsr   <= {1'b1, nextb, 1'b0};
      tbusy <= 1'b1;
      tbit  <= 4'd0;
      bcnt  <= 9'd433;
      phase <= (phase == 2'd3) ? 2'd0 : (phase + 2'd1);
    end else if (bcnt == 9'd0) begin
      bcnt <= 9'd433;
      if (tbit == 4'd9) tbusy <= 1'b0;
      else begin
        tsr  <= {1'b1, tsr[9:1]};
        tbit <= tbit + 1'b1;
      end
    end else begin
      bcnt <= bcnt - 1'b1;
    end
  end

  wire tx_serial = tbusy ? tsr[0] : 1'b1;

  //---- drive: selected candidate transmits, all others high-Z ----
  genvar k;
  generate
    for (k = 0; k < 69; k = k + 1) begin : g_drive
      assign cand[k] = (slot == k) ? tx_serial : 1'bz;
    end
  endgenerate

  //---- activity detector: falling edges on any candidate, ~335 ms window ----
  reg [68:0] hot;
  reg [68:0] cd;
  reg [23:0] clr;
  integer i;
  always @(posedge clk50) begin
    clr <= clr + 1'b1;
    for (i = 0; i < 69; i = i + 1) begin
      cd[i] <= cand[i];
      if (cd[i] && !cand[i]) hot[i] <= 1'b1;
    end
    if (clr == 24'hFFFFFF) hot <= 69'd0;
  end

  //---- VIO probes ----
  wire [79:0] probe_hot  = {11'd0, hot};
  wire [31:0] probe_stat = {tick[25:10], 13'd0, cand[19], cand[15], h7};

  vio_scan vio_scan_u (
    .clk        (clk50),
    .probe_in0  (probe_hot),
    .probe_in1  (probe_stat),
    .probe_out0 ()
  );

endmodule
