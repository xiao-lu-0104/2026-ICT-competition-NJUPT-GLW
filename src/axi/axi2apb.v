`timescale 1ns/1ps
module axi2apb #( parameter IDW = 1)(
  input clk,
  input reset_n,

  input [IDW-1:0]s_awid,
  input [31:0]s_awaddr,
  input [7:0]s_awlen,
  input [2:0]s_awsize,
  input [1:0]s_awburst,
  input s_awvalid,
  output s_awready,
  input [31:0]s_wdata,
  input [3:0]s_wstrb,
  input s_wlast,
  input s_wvalid,
  output s_wready,
  output [IDW-1:0]s_bid,
  output [1:0]s_bresp,
  output s_bvalid,
  input s_bready,

  input [IDW-1:0]s_arid,
  input [31:0]s_araddr,
  input [7:0]s_arlen,
  input [2:0]s_arsize,
  input [1:0]s_arburst,
  input s_arvalid,
  output s_arready,
  output [IDW-1:0]s_rid,
  output [31:0]s_rdata,
  output [1:0]s_rresp,
  output s_rlast,
  output s_rvalid,
  input s_rready,

  //apb
  output psel,
  output penable,
  output pwrite,
  output [15:0]paddr,
  output [31:0]pwdata,
  output [3:0]pstrb,
  input [31:0]prdata,
  input pready,
  input pslverr
);

  localparam [1:0] R_IDLE=2'd0, R_SETUP=2'd1, R_ACCESS=2'd2, R_DATA=2'd3;
  localparam [2:0] W_IDLE=3'd0, W_AW=3'd1, W_SETUP=3'd2, W_ACCESS=3'd3, W_RESP=3'd4;

  //read
  reg [1:0]r_state;
  reg [31:0]r_addr;
  reg [7:0]r_left;
  reg [2:0]r_size;
  reg r_err;
  reg [31:0]r_data_r;
  reg [1:0]r_resp_r;
  reg [IDW-1:0]rid_r;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      r_state <= R_IDLE;
      r_addr <= 32'h0;
      r_left <= 8'h0;
      r_size <= 3'b010;
      r_err <= 1'b0;
      r_data_r <= 32'h0;
      r_resp_r <= 2'b00;
      rid_r <= 0;
    end else begin
      case (r_state)
        R_IDLE: begin
          if (s_arvalid && s_arready) begin
            r_addr <= s_araddr;
            r_left <= s_arlen;
            r_size <= s_arsize;
            rid_r <= s_arid;
            if (s_araddr[31:16] != 16'h4001) begin
              r_err <= 1'b1;
              r_resp_r <= 2'b11;
              r_data_r <= 32'h0;
              r_state <= R_DATA;
            end else begin
              r_err <= 1'b0;
              r_state <= R_SETUP;
            end
          end
        end
        R_SETUP: begin
          r_state <= R_ACCESS;
        end
        R_ACCESS: begin
          if (r_err || pready) begin
            if (!r_err) begin
              r_data_r <= prdata;
              r_resp_r <= pslverr ? 2'b10 : 2'b00;
            end
            r_state <= R_DATA;
          end
        end
        R_DATA: begin
          if (s_rready) begin
            if (r_left == 8'd0)
              r_state <= R_IDLE;
            else begin
              r_left <= r_left - 8'd1;
              r_addr <= r_addr + (32'd1 << r_size);
              r_state <= R_SETUP;
            end
          end
        end
        default: r_state <= R_IDLE;
      endcase
    end
  end

  //write
  reg [2:0]w_state;
  reg [31:0]w_addr;
  reg [7:0]w_left;
  reg [2:0]w_size;
  reg w_err;
  reg [31:0]w_data_r;
  reg [3:0]w_strb_r;
  reg [1:0]b_resp_r;
  reg [IDW-1:0]bid_r;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      w_state <= W_IDLE;
      w_addr <= 32'h0;
      w_left <= 8'h0;
      w_size <= 3'b010;
      w_err <= 1'b0;
      w_data_r <= 32'h0;
      w_strb_r <= 4'h0;
      b_resp_r <= 2'b00;
      bid_r <= 0;
    end else begin
      case (w_state)
        W_IDLE: begin
          if (s_awvalid && s_awready) begin
            w_addr <= s_awaddr;
            w_left <= s_awlen;
            w_size <= s_awsize;
            w_err <= (s_awaddr[31:16] != 16'h4001);
            bid_r <= s_awid;
            w_state <= W_AW;
          end
        end
        W_AW: begin
          if (s_wvalid && s_wready) begin
            w_data_r <= s_wdata;
            w_strb_r <= s_wstrb;
            w_state <= W_SETUP;
          end
        end
        W_SETUP: begin
          w_state <= W_ACCESS;
        end
        W_ACCESS: begin
          if (w_err || pready) begin
            if (w_left == 8'd0) begin
              b_resp_r <= w_err ? 2'b11 : (pslverr ? 2'b10 : 2'b00);
              w_state <= W_RESP;
            end else begin
              w_left <= w_left - 8'd1;
              w_addr <= w_addr + (32'd1 << w_size);
              w_state <= W_AW;
            end
          end
        end
        W_RESP: begin
          if (s_bready)
            w_state <= W_IDLE;
        end
        default: w_state <= W_IDLE;
      endcase
    end
  end

  //axi out
  assign s_awready = (w_state == W_IDLE) && (r_state == R_IDLE) && !s_arvalid;
  assign s_wready = (w_state == W_AW);
  assign s_bid = bid_r;
  assign s_bresp = b_resp_r;
  assign s_bvalid = (w_state == W_RESP);

  assign s_arready = (r_state == R_IDLE) && (w_state == W_IDLE);
  assign s_rid = rid_r;
  assign s_rvalid = (r_state == R_DATA);
  assign s_rdata = r_data_r;
  assign s_rresp = r_resp_r;
  assign s_rlast = (r_state == R_DATA) && (r_left == 8'd0);

  //apb out
  assign psel = ((r_state == R_SETUP) || (r_state == R_ACCESS)) && !r_err || ((w_state == W_SETUP) || (w_state == W_ACCESS)) && !w_err;
  assign penable = ((r_state == R_ACCESS) && !r_err) || ((w_state == W_ACCESS) && !w_err);
  assign pwrite = (w_state == W_SETUP) || (w_state == W_ACCESS);
  assign paddr = (w_state == W_SETUP) || (w_state == W_ACCESS) ? w_addr[15:0] : r_addr[15:0];
  assign pwdata = w_data_r;
  assign pstrb = w_strb_r;

endmodule
