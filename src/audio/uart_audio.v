// Generated audio-only UART CDC fix.
`timescale 1ns/1ps
module uart_audio #(
  parameter   integer P_CLK_FRE  = 70_000_000,
  parameter   integer P_BAUDRATE = 115200
) (
  input   wire        clk,
  input   wire        reset_n,

  //apb
  input   wire        psel,
  input   wire        penable,
  input   wire        pwrite,
  input   wire [15:0] paddr,
  input   wire [31:0] pwdata,
  input   wire [3:0]  pstrb,
  output  wire [31:0] prdata,
  output  wire        pready,
  output  wire        pslverr,

  //uart
  input   wire        rxd,
  output  wire        txd,
  output  wire        irq
);

  localparam DEF_DIV = P_CLK_FRE/P_BAUDRATE;
  localparam [1:0] RX_IDLE=2'd0, RX_START=2'd1, RX_DATA=2'd2, RX_STOP=2'd3;

  wire tx_start = psel && penable && pwrite && (paddr[3:2] == 2'd0);
  wire rx_rd = psel && penable && !pwrite && (paddr[3:2] == 2'd0);
  wire stat_rd = psel && penable && !pwrite && (paddr[3:2] == 2'd1);
  wire div_wr = psel && penable && pwrite && (paddr[3:2] == 2'd2);

  //baudrate divider (default 115200)
  reg [15:0]div_r;

  //16-entry tx/rx fifos
  reg [7:0]tx_mem [0:15];
  reg [3:0]tx_wp, tx_rp;
  reg [4:0]tx_n;
  reg tx_ovr;
  reg [7:0]rx_mem [0:15];
  reg [3:0]rx_wp, rx_rp;
  reg [4:0]rx_n;
  reg rx_ovr;

  //single-cycle command pulses
  reg tx_start_d, rx_rd_d, div_wr_d;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tx_start_d <= 1'b0;
      rx_rd_d <= 1'b0;
      div_wr_d <= 1'b0;
    end else begin
      tx_start_d <= tx_start;
      rx_rd_d <= rx_rd;
      div_wr_d <= div_wr;
    end
  end
  wire tx_start_p = tx_start && !tx_start_d;
  wire rx_rd_p = rx_rd && !rx_rd_d;
  wire div_wr_p = div_wr && !div_wr_d;

  wire tx_full = (tx_n == 5'd16);
  wire tx_nempty = (tx_n != 5'd0);
  wire rx_full = (rx_n == 5'd16);
  wire rx_vld = (rx_n != 5'd0);
  wire tx_push = tx_start_p && !tx_full;
  wire rx_pop = rx_rd_p && rx_vld;

  always @(posedge clk) begin
    if (tx_push) tx_mem[tx_wp] <= pwdata[7:0];
  end

  //tx
  reg [15:0]tx_cnt;
  reg [3:0]tx_bit;
  reg [9:0]tx_sh;
  reg tx_busy;
  wire tx_pop = !tx_busy && tx_nempty;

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
      if (tx_nempty) begin
        tx_sh <= {1'b1, tx_mem[tx_rp], 1'b0};
        tx_busy <= 1'b1;
      end
    end else begin
      if (tx_cnt == div_r - 16'd1) begin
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

  //tx fifo + divider register
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tx_wp <= 4'h0;
      tx_rp <= 4'h0;
      tx_n <= 5'h0;
      tx_ovr <= 1'b0;
      div_r <= DEF_DIV[15:0];
    end else begin
      if (tx_push) tx_wp <= tx_wp + 4'd1;
      if (tx_pop) tx_rp <= tx_rp + 4'd1;
      case ({tx_push, tx_pop})
        2'b10: tx_n <= tx_n + 5'd1;
        2'b01: tx_n <= tx_n - 5'd1;
        default: tx_n <= tx_n;
      endcase
      if (tx_start_p && tx_full) tx_ovr <= 1'b1;
      if (stat_rd) tx_ovr <= 1'b0;
      if (div_wr_p) div_r <= (pwdata[15:0] < 16'd4) ? 16'd4 : pwdata[15:0];
    end
  end

  //rx
  (* ASYNC_REG="TRUE" *) reg [1:0]rxd_sync;
  reg rxd_last;
  reg [1:0]rx_state;
  reg [15:0]rx_cnt;
  reg [2:0]rx_bit;
  reg [7:0]rx_sh;

  wire rx_fedge = rxd_last && !rxd_sync[1];
  wire rx_push = (rx_state == RX_STOP) && (rx_cnt == 16'h0) && rxd_sync[1] && !rx_full;

  always @(posedge clk) begin
    if (rx_push) rx_mem[rx_wp] <= rx_sh;
  end

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rxd_sync <= 2'b11;
      rxd_last <= 1'b1;
      rx_state <= RX_IDLE;
      rx_cnt <= 16'h0;
      rx_bit <= 3'h0;
      rx_sh <= 8'h0;
    end else begin
      rxd_sync <= {rxd_sync[0], rxd};
      rxd_last <= rxd_sync[1];
      case (rx_state)
        RX_IDLE: begin
          if (rx_fedge) begin
            rx_cnt <= {1'b0, div_r[15:1]} - 16'd1;
            rx_state <= RX_START;
          end
        end
        RX_START: begin
          if (rx_cnt == 16'h0) begin
            if (!rxd_sync[1]) begin
              rx_cnt <= div_r - 16'd1;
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
            rx_cnt <= div_r - 16'd1;
            if (rx_bit == 3'd7)
              rx_state <= RX_STOP;
            else
              rx_bit <= rx_bit + 3'd1;
          end else
            rx_cnt <= rx_cnt - 16'd1;
        end
        RX_STOP: begin
          if (rx_cnt == 16'h0)
            rx_state <= RX_IDLE; //rx_push
          else
            rx_cnt <= rx_cnt - 16'd1;
        end
        default: rx_state <= RX_IDLE;
      endcase
    end
  end

  //rx fifo
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rx_wp <= 4'h0;
      rx_rp <= 4'h0;
      rx_n <= 5'h0;
      rx_ovr <= 1'b0;
    end else begin
      if (rx_push) rx_wp <= rx_wp + 4'd1;
      if (rx_pop) rx_rp <= rx_rp + 4'd1;
      case ({rx_push, rx_pop})
        2'b10: rx_n <= rx_n + 5'd1;
        2'b01: rx_n <= rx_n - 5'd1;
        default: rx_n <= rx_n;
      endcase
      if ((rx_state == RX_STOP) && (rx_cnt == 16'h0) && rxd_sync[1] && rx_full) rx_ovr <= 1'b1;
      if (rx_rd_p) rx_ovr <= 1'b0;
    end
  end

  //apb
  assign prdata = (paddr[3:2] == 2'd0) ? {24'h0, rx_vld ? rx_mem[rx_rp] : 8'h0}
                : (paddr[3:2] == 2'd1) ? {26'b0, tx_ovr, rx_full, tx_full, rx_ovr, rx_vld, tx_busy}
                : (paddr[3:2] == 2'd2) ? {16'h0, div_r}
                : 32'h0;
  assign pready = 1'b1;
  assign pslverr = 1'b0;
  reg irq_q;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) irq_q <= 1'b0;
    else irq_q <= rx_vld;
  end
  assign irq = irq_q;

endmodule
