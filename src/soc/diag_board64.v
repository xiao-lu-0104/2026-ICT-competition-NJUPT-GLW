`timescale 1ns/1ps
//diag_board64 : bench diagnostic bit for the Wukong board serial bring-up.
//Three independent observables:
//  led_lock  (G21) : MMCM (clk_gen_dual64) locked
//  led_alive (G20) : ~1.5 Hz blink from the raw 50 MHz board clock
//  uart             : 115200 8N1 from clk50 (divisor 434)
//                     - sends 'U' (0x55) every 0.5 s while idle
//                     - echoes any received byte back (echo suppresses 'U' for 0.5 s)
//bench interpretation:
//  * 'U' stream visible      -> FPGA TX pin reaches the USB bridge (E3 correct)
//  * typed chars echo back   -> FPGA RX pin reaches the USB bridge (F3 correct)
//  * led_lock lit / led_alive blinking -> MMCM locks / board clock alive
module diag_board64(
  input  wire clk50,      //M21, 50 MHz oscillator
  input  wire reset_n,    //H7 push button, active low
  input  wire uart_rxd,   //F3
  output wire uart_txd,   //E3
  output wire led_lock,   //G21
  output wire led_alive   //G20
);

  //-- MMCM lock observable (70/126 MHz outputs unused in this diagnostic bit) --
  wire clk70;
  wire clk126;
  wire locked;
  clk_gen_dual64 clkgen_inst0 (
    .clk_in   (clk50),
    .reset_n  (reset_n),
    .clk      (clk70),
    .clk_fast (clk126),
    .locked   (locked)
  );
  assign led_lock = locked;

  //-- raw 50 MHz heartbeat --
  reg [24:0] alive_cnt;
  always @(posedge clk50 or negedge reset_n)
    if (!reset_n) alive_cnt <= 25'd0;
    else          alive_cnt <= alive_cnt + 1'b1;
  assign led_alive = alive_cnt[24];   //~1.5 Hz toggle

  //-- UART engine (all in the clk50 domain) --
  reg [8:0]  bcnt;        //baud cycle counter (TX phase, synced at each byte)
  reg [9:0]  tsr;         //{stop, d[7:0], start}
  reg [3:0]  tbit;
  reg        tbusy;

  reg [1:0]  rxst;        //0 idle, 1 start check, 2 data, 3 stop
  reg [2:0]  rxcnt;
  reg [8:0]  rxdl;
  reg [7:0]  rxsr;

  reg [7:0]  pend;        //echo byte pending
  reg        pend_v;
  reg [24:0] ptmr;        //0.5 s 'U' pattern timer

  wire bt             = (bcnt == 9'd0);
  wire echo_commit    = ~tbusy & pend_v;
  wire pattern_commit = ~tbusy & ~pend_v & (ptmr == 25'd0);

  always @(posedge clk50 or negedge reset_n) begin
    if (!reset_n) begin
      bcnt   <= 9'd433;
      tsr    <= 10'h3FF;
      tbit   <= 4'd0;
      tbusy  <= 1'b0;
      rxst   <= 2'd0;
      rxcnt  <= 3'd0;
      rxdl   <= 9'd0;
      rxsr   <= 8'hFF;
      pend   <= 8'h00;
      pend_v <= 1'b0;
      ptmr   <= 25'd0;
    end else begin
      //---- baud phase counter: re-synced to 434-cycle period at each new byte ----
      if (echo_commit | pattern_commit) bcnt <= 9'd433;
      else                              bcnt <= bt ? 9'd433 : (bcnt - 1'b1);

      //---- TX ----
      if (!tbusy) begin
        if (pend_v) begin
          tsr <= {1'b1, pend, 1'b0};    tbusy <= 1'b1; tbit <= 4'd0; pend_v <= 1'b0;
        end else if (ptmr == 25'd0) begin
          tsr <= {1'b1, 8'h55, 1'b0};   tbusy <= 1'b1; tbit <= 4'd0;
        end
      end else if (bt) begin
        if (tbit == 4'd9) tbusy <= 1'b0;
        else begin tsr <= {1'b1, tsr[9:1]}; tbit <= tbit + 1'b1; end
      end

      //---- pattern timer (0.5 s) ----
      if (echo_commit | pattern_commit) ptmr <= 25'd24_999_999;
      else if (ptmr != 25'd0)           ptmr <= ptmr - 1'b1;

      //---- RX (mid-bit sampling, 16x-style but at 434 cyc/bit) ----
      case (rxst)
        2'd0: if (!uart_rxd) begin rxst <= 2'd1; rxdl <= 9'd216; end
        2'd1: begin
          if (rxdl == 9'd0) begin
            if (!uart_rxd) begin            //still low at start-bit center -> real start
              rxst  <= 2'd2;
              rxdl  <= 9'd433;              //sample bit0 at 1.5 bit periods
              rxcnt <= 3'd0;
            end else rxst <= 2'd0;
          end else rxdl <= rxdl - 1'b1;
        end
        2'd2: begin
          if (rxdl == 9'd0) begin
            rxsr <= {uart_rxd, rxsr[7:1]};
            rxdl <= 9'd433;
            if (rxcnt == 3'd7) rxst <= 2'd3;
            else               rxcnt <= rxcnt + 1'b1;
          end else rxdl <= rxdl - 1'b1;
        end
        2'd3: begin
          if (rxdl == 9'd0) begin
            if (uart_rxd && !pend_v) begin pend <= rxsr; pend_v <= 1'b1; end
            rxst <= 2'd0;
          end else rxdl <= rxdl - 1'b1;
        end
      endcase
    end
  end

  assign uart_txd = tbusy ? tsr[0] : 1'b1;

endmodule
