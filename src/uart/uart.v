`timescale 1ns/1ps
module uart #( parameter CLK_FRE = 50_000_000, parameter BAUDRATE = 115200)(
  input clk,
  input reset_n,

  //apb
  input psel,
  input penable,
  input pwrite,
  input [15:0]paddr,
  input [31:0]pwdata,
  input [3:0]pstrb,
  output [31:0]prdata,
  output pready,
  output pslverr,

  //uart
  input rxd,
  output txd,
  output irq
);

  localparam TX_DIV = CLK_FRE/BAUDRATE;
  localparam RX_HALF = CLK_FRE/BAUDRATE/2;
  localparam [1:0] RX_IDLE=2'd0, RX_START=2'd1, RX_DATA=2'd2, RX_STOP=2'd3;

  wire tx_start = psel && penable && pwrite && (paddr[3:2] == 2'd0);
  wire rx_rd = psel && penable && !pwrite && (paddr[3:2] == 2'd0);

  //tx
  reg [15:0]tx_cnt;
  reg [3:0]tx_bit;
  reg [9:0]tx_sh;
  reg tx_busy;

  assign txd = tx_busy ? tx_sh[0] : 1'b1;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tx_busy <= 1'b0;
      tx_cnt <= 16'h0;
      tx_bit <= 4'h0;
      tx_sh <= 10'h3FF;
    end else if (!tx_busy) begin
      tx_cnt <= 16'h0;
      tx_bit <= 4'h0;
      if (tx_start) begin
        tx_sh <= {1'b1, pwdata[7:0], 1'b0};
        tx_busy <= 1'b1;
      end
    end else begin
      if (tx_cnt == TX_DIV - 16'd1) begin
        tx_cnt <= 16'h0;
        tx_sh <= {1'b1, tx_sh[9:1]};
        if (tx_bit == 4'd9)
          tx_busy <= 1'b0;
        else
          tx_bit <= tx_bit + 4'd1;
      end else
        tx_cnt <= tx_cnt + 16'd1;
    end
  end

  //rx
  reg [1:0]rxd_sync;
  reg [1:0]rx_state;
  reg [15:0]rx_cnt;
  reg [2:0]rx_bit;
  reg [7:0]rx_sh;
  reg [7:0]rx_data_r;
  reg rx_vld;
  reg rx_ovr;

  wire rx_fedge = rxd_sync[1] && !rxd_sync[0];

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rxd_sync <= 2'b11;
      rx_state <= RX_IDLE;
      rx_cnt <= 16'h0;
      rx_bit <= 3'h0;
      rx_sh <= 8'h0;
      rx_data_r <= 8'h0;
      rx_vld <= 1'b0;
      rx_ovr <= 1'b0;
    end else begin
      rxd_sync <= {rxd_sync[0], rxd};
      if (rx_rd) begin
        rx_vld <= 1'b0;
        rx_ovr <= 1'b0;
      end
      case (rx_state)
        RX_IDLE: begin
          if (rx_fedge) begin
            rx_cnt <= RX_HALF - 16'd1;
            rx_state <= RX_START;
          end
        end
        RX_START: begin
          if (rx_cnt == 16'h0) begin
            if (!rxd_sync[1]) begin
              rx_cnt <= TX_DIV - 16'd1;
              rx_bit <= 3'h0;
              rx_state <= RX_DATA;
            end else
              rx_state <= RX_IDLE;
          end else
            rx_cnt <= rx_cnt - 16'd1;
        end
        RX_DATA: begin
          if (rx_cnt == 16'h0) begin
            rx_sh <= {rxd_sync[1], rx_sh[7:1]};
            rx_cnt <= TX_DIV - 16'd1;
            if (rx_bit == 3'd7)
              rx_state <= RX_STOP;
            else
              rx_bit <= rx_bit + 3'd1;
          end else
            rx_cnt <= rx_cnt - 16'd1;
        end
        RX_STOP: begin
          if (rx_cnt == 16'h0) begin
            if (rxd_sync[1]) begin
              rx_data_r <= rx_sh;
              rx_vld <= 1'b1;
              if (rx_vld)
                rx_ovr <= 1'b1;
            end
            rx_state <= RX_IDLE;
          end else
            rx_cnt <= rx_cnt - 16'd1;
        end
        default: rx_state <= RX_IDLE;
      endcase
    end
  end

  //apb
  assign prdata = (paddr[3:2] == 2'd0) ? {24'h0, rx_data_r} : (paddr[3:2] == 2'd1) ? {29'h0, rx_ovr, rx_vld, tx_busy} : 32'h0;
  assign pready = 1'b1;
  assign pslverr = 1'b0;
  assign irq = rx_vld;

endmodule
