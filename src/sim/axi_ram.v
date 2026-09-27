`timescale 1ns/1ps
module axi_ram #( parameter IDW = 1, parameter SIZE = 16384)(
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
  input s_rready
);

  reg [31:0]mem [0:SIZE-1];

  integer i;
  initial begin
    for (i = 0; i < SIZE; i = i + 1) mem[i] = 32'h0;
  end

  //write: AW latch -> beats (WSTRB) -> B
  reg [1:0]wstate;                       //0=idle 1=data 2=resp
  reg [31:0]waddr;
  reg [1:0]wburst;
  reg bv;
  reg [IDW-1:0]bid_r;

  assign s_awready = (wstate == 2'd0);
  assign s_wready = (wstate == 2'd1);
  assign s_bid = bid_r;
  assign s_bresp = 2'b00;
  assign s_bvalid = bv;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      wstate <= 2'd0;
      waddr <= 32'h0;
      wburst <= 2'b01;
      bv <= 1'b0;
      bid_r <= {IDW{1'b0}};
    end else begin
      if (bv && s_bready) bv <= 1'b0;
      case (wstate)
        2'd0: begin
          if (s_awvalid) begin
            waddr <= s_awaddr;
            wburst <= s_awburst;
            bid_r <= s_awid;
            wstate <= 2'd1;
          end
        end
        2'd1: begin
          if (s_wvalid) begin
            if (s_wstrb[0]) mem[waddr[15:2]][7:0] <= s_wdata[7:0];
            if (s_wstrb[1]) mem[waddr[15:2]][15:8] <= s_wdata[15:8];
            if (s_wstrb[2]) mem[waddr[15:2]][23:16] <= s_wdata[23:16];
            if (s_wstrb[3]) mem[waddr[15:2]][31:24] <= s_wdata[31:24];
            if (wburst == 2'b01) waddr <= waddr + 32'd4;     //INCR
            if (s_wlast) begin
              wstate <= 2'd2;
              bv <= 1'b1;
            end
          end
        end
        2'd2: begin
          if (!bv) wstate <= 2'd0;
        end
        default: wstate <= 2'd0;
      endcase
    end
  end

  //read: AR latch -> R beats
  reg [1:0]rstate;                       //0=idle 1=beats
  reg [31:0]raddr;
  reg [7:0]rleft;
  reg [1:0]rburst;
  reg [IDW-1:0]rid_r;

  assign s_arready = (rstate == 2'd0);
  assign s_rid = rid_r;
  assign s_rvalid = (rstate == 2'd1);
  assign s_rdata = mem[raddr[15:2]];
  assign s_rresp = 2'b00;
  assign s_rlast = (rstate == 2'd1) && (rleft == 8'd0);

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rstate <= 2'd0;
      raddr <= 32'h0;
      rleft <= 8'h0;
      rburst <= 2'b01;
      rid_r <= {IDW{1'b0}};
    end else begin
      case (rstate)
        2'd0: begin
          if (s_arvalid) begin
            raddr <= s_araddr;
            rleft <= s_arlen;
            rburst <= s_arburst;
            rid_r <= s_arid;
            rstate <= 2'd1;
          end
        end
        2'd1: begin
          if (s_rvalid && s_rready) begin
            if (rleft == 8'd0) begin
              rstate <= 2'd0;
            end else begin
              rleft <= rleft - 8'd1;
              if (rburst == 2'b01) raddr <= raddr + 32'd4;   //INCR
            end
          end
        end
        default: rstate <= 2'd0;
      endcase
    end
  end

endmodule
