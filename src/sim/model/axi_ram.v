`timescale 1ns/1ps
module axi_ram #(
  parameter   integer P_IDW  = 1,
  parameter   integer P_SIZE = 16384
) (
  input   wire             clk,
  input   wire             reset_n,

  input   wire [P_IDW-1:0] s_awid,
  input   wire [31:0]      s_awaddr,
  input   wire [7:0]       s_awlen,
  input   wire [2:0]       s_awsize,
  input   wire [1:0]       s_awburst,
  input   wire             s_awvalid,
  output  wire             s_awready,
  input   wire [31:0]      s_wdata,
  input   wire [3:0]       s_wstrb,
  input   wire             s_wlast,
  input   wire             s_wvalid,
  output  wire             s_wready,
  output  wire [P_IDW-1:0] s_bid,
  output  wire [1:0]       s_bresp,
  output  wire             s_bvalid,
  input   wire             s_bready,

  input   wire [P_IDW-1:0] s_arid,
  input   wire [31:0]      s_araddr,
  input   wire [7:0]       s_arlen,
  input   wire [2:0]       s_arsize,
  input   wire [1:0]       s_arburst,
  input   wire             s_arvalid,
  output  wire             s_arready,
  output  wire [P_IDW-1:0] s_rid,
  output  wire [31:0]      s_rdata,
  output  wire [1:0]       s_rresp,
  output  wire             s_rlast,
  output  wire             s_rvalid,
  input   wire             s_rready
);

  reg [31:0]mem [0:P_SIZE-1];

  integer i;
  initial begin
    for (i = 0; i < P_SIZE; i = i + 1) mem[i] = 32'h0;
  end

  //write: AW latch -> beats (WSTRB) -> B
  reg [1:0]wstate; //0=idle 1=data 2=resp
  reg [31:0]waddr;
  reg [1:0]wburst;
  reg bv;
  reg [P_IDW-1:0]bid_r;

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
      bid_r <= {P_IDW{1'b0}};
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
            if (wburst == 2'b01) waddr <= waddr + 32'd4; //INCR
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
  reg [1:0]rstate; //0=idle 1=beats
  reg [31:0]raddr;
  reg [7:0]rleft;
  reg [1:0]rburst;
  reg [P_IDW-1:0]rid_r;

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
      rid_r <= {P_IDW{1'b0}};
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
              if (rburst == 2'b01) raddr <= raddr + 32'd4; //INCR
            end
          end
        end
        default: rstate <= 2'd0;
      endcase
    end
  end

endmodule
