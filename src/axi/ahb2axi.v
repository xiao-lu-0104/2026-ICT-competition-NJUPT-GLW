`timescale 1ns/1ps
module ahb2axi #(
  parameter   integer P_IDW = 1
) (
  input   wire             clk,
  input   wire             reset_n,

  input   wire [31:0]      haddr,
  input   wire [1:0]       htrans,
  input   wire [2:0]       hsize,
  input   wire             hwrite,
  input   wire [31:0]      hwdata,
  output  wire [31:0]      hrdata,
  output  wire             hreadyout,
  output  wire             hresp,

  input   wire             awready,
  output  wire [P_IDW-1:0] awid,
  output  wire [31:0]      awaddr,
  output  wire [7:0]       awlen,
  output  wire [2:0]       awsize,
  output  wire [1:0]       awburst,
  output  wire             awvalid,

  input   wire             wready,
  output  wire [31:0]      wdata,
  output  wire [3:0]       wstrb,
  output  wire             wlast,
  output  wire             wvalid,

  input   wire [P_IDW-1:0] bid,
  input   wire [1:0]       bresp,
  input   wire             bvalid,
  output  wire             bready,

  output  wire [P_IDW-1:0] arid,
  output  wire [31:0]      araddr,
  output  wire [7:0]       arlen,
  output  wire [2:0]       arsize,
  output  wire [1:0]       arburst,
  output  wire             arvalid,
  input   wire             arready,

  input   wire [P_IDW-1:0] rid,
  input   wire [31:0]      rdata,
  input   wire [1:0]       rresp,
  input   wire             rlast,
  input   wire             rvalid,
  output  wire             rready
);

  localparam [2:0] R_IDLE=3'd0, R_AR=3'd1, R_DATA=3'd2, R_OK=3'd3, R_ERR1=3'd4, R_ERR2=3'd5;
  localparam [2:0] W_IDLE=3'd0, W_DATA=3'd1, W_RESP=3'd2, W_OK=3'd3, W_ERR1=3'd4, W_ERR2=3'd5;

  //read
  reg [2:0]r_state;
  reg [31:0]r_addr;
  reg [2:0]r_size;
  reg [31:0]r_data_q;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      r_state <= R_IDLE;
      r_addr <= 32'h0;
      r_size <= 3'b010;
      r_data_q <= 32'h0;
    end else begin
      case (r_state)
        R_IDLE: begin
          if (hreadyout && htrans[1] && !hwrite) begin
            r_addr <= haddr;
            r_size <= hsize;
            r_state <= R_AR;
          end
        end
        R_AR: begin
          if (arready)
            r_state <= R_DATA;
        end
        R_DATA: begin
          if (rvalid) begin
            r_data_q <= rdata;
            if (rresp == 2'b00)
              r_state <= R_OK;
            else
              r_state <= R_ERR1;
          end
        end
        R_OK: begin
          if (htrans[1] && !hwrite) begin
            r_addr <= haddr;
            r_size <= hsize;
            r_state <= R_AR;
          end else
            r_state <= R_IDLE;
        end
        R_ERR1:
          r_state <= R_ERR2; //err1
        R_ERR2: begin
          if (htrans[1] && !hwrite) begin
            r_addr <= haddr;
            r_size <= hsize;
            r_state <= R_AR;
          end else
            r_state <= R_IDLE;
        end
        default:
          r_state <= R_IDLE;
      endcase
    end
  end

  //write
  reg [2:0]w_state;
  reg [31:0]w_addr;
  reg [2:0]w_size;
  reg aw_q;
  reg w_q;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      w_state <= W_IDLE;
      w_addr <= 32'h0;
      w_size <= 3'b010;
      aw_q <= 1'b0;
      w_q <= 1'b0;
    end else begin
      case (w_state)
        W_IDLE: begin
          aw_q <= 1'b0;
          w_q <= 1'b0;
          if (hreadyout && htrans[1] && hwrite) begin
            w_addr <= haddr;
            w_size <= hsize;
            w_state <= W_DATA;
          end
        end
        W_DATA: begin
          if (awvalid && awready)
            aw_q <= 1'b1;
          if (wvalid && wready)
            w_q <= 1'b1;
          if ((aw_q | (awvalid && awready)) && (w_q | (wvalid && wready)))
            w_state <= W_RESP;
        end
        W_RESP: begin
          if (bvalid) begin
            if (bresp == 2'b00)
              w_state <= W_OK;
            else
              w_state <= W_ERR1;
          end
        end
        W_OK: begin
          if (htrans[1] && hwrite) begin
            w_addr <= haddr;
            w_size <= hsize;
            aw_q <= 1'b0;
            w_q <= 1'b0;
            w_state <= W_DATA;
          end else
            w_state <= W_IDLE;
        end
        W_ERR1:
          w_state <= W_ERR2; //err1
        W_ERR2: begin
          if (htrans[1] && hwrite) begin
            w_addr <= haddr;
            w_size <= hsize;
            aw_q <= 1'b0;
            w_q <= 1'b0;
            w_state <= W_DATA;
          end else
            w_state <= W_IDLE;
        end
        default:
          w_state <= W_IDLE;
      endcase
    end
  end

  //output
  assign arvalid = (r_state == R_AR);
  assign arid = {P_IDW{1'b0}};
  assign araddr = r_addr;
  assign arlen = 8'h00;
  assign arsize = r_size;
  assign arburst = 2'b01;
  assign rready = (r_state == R_DATA);

    //write
  assign awvalid = (w_state == W_DATA) && !aw_q;
  assign awid = {P_IDW{1'b0}};
  assign awaddr = w_addr;
  assign awlen = 8'h00;
  assign awsize = w_size;
  assign awburst = 2'b01;
  assign wvalid = (w_state == W_DATA) && !w_q;
  assign wdata = hwdata;
  assign wlast = 1'b1;
  assign bready = (w_state == W_RESP);

  reg [3:0]wstrb_c;

  always @(*) begin
    case (w_size)
      3'b000:
        wstrb_c = 4'b0001 << w_addr[1:0]; //byte
      3'b001:
        wstrb_c = w_addr[1] ? 4'b1100 : 4'b0011; //half_word
      default:
        wstrb_c = 4'b1111; //word
    endcase
  end
  assign wstrb = wstrb_c;

  assign hrdata = r_data_q;
  assign hreadyout = (w_state != W_IDLE) ? (w_state == W_OK || w_state == W_ERR2) :
                     (r_state != R_IDLE) ? (r_state == R_OK || r_state == R_ERR2) : 1'b1;
  assign hresp = (w_state == W_ERR1 || w_state == W_ERR2 || r_state == R_ERR1 || r_state == R_ERR2);

endmodule
