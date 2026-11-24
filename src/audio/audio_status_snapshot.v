`timescale 1ns/1ps
// Bundled-data request/ack snapshot. Source holds both counters until the next
// request. Physical bundled-data timing must be checked in the full design.
module audio_status_snapshot (
  input wire data_clk, input wire data_reset_n,
  input wire audio_clk, input wire reset_n,
  input wire request,
  input wire [31:0] source_rx_overruns, source_tx_underruns,
  output reg busy, output reg valid,
  output reg [31:0] rx_overruns, tx_underruns
);
  reg req_toggle, ack_toggle, req_seen;
  reg [63:0] source_hold;
  (* ASYNC_REG="TRUE" *) reg req_s1, req_s2, ack_s1, ack_s2;
  (* ASYNC_REG="TRUE" *) reg reset_s1, reset_s2;
  always @(posedge audio_clk or negedge reset_n) begin
    if (!reset_n) begin reset_s1<=0; reset_s2<=0; end
    else begin reset_s1<=1; reset_s2<=reset_s1; end
  end
  always @(posedge audio_clk) begin
    if (!reset_s2) begin
      req_s1<=0; req_s2<=0; req_seen<=0; ack_toggle<=0; source_hold<=0;
    end else begin
      req_s1<=req_toggle; req_s2<=req_s1;
      if (req_s2!=req_seen) begin
        source_hold<={source_tx_underruns,source_rx_overruns};
        req_seen<=req_s2; ack_toggle<=req_s2;
      end
    end
  end
  always @(posedge data_clk) begin
    if (!data_reset_n) begin
      req_toggle<=0; ack_s1<=0; ack_s2<=0;
      busy<=0; valid<=0; rx_overruns<=0; tx_underruns<=0;
    end else begin
      ack_s1<=ack_toggle; ack_s2<=ack_s1;
      if (request && !busy) begin
        req_toggle<=~req_toggle; busy<=1; valid<=0;
      end
      if (busy && ack_s2==req_toggle) begin
        {tx_underruns,rx_overruns}<=source_hold;
        busy<=0; valid<=1;
      end
    end
  end
endmodule
