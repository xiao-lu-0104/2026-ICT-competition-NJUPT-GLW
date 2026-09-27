`timescale 1ns/1ps
module axi_sram_ctrl #( parameter IDW = 1, parameter SIZE = 16384)(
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

  (* ram_style = "block" *) reg [31:0]mem [0:SIZE-1];

  //write
  reg sw_active;
  reg [31:0]sw_addr;
  reg sw_bad;
  reg b_valid;
  reg [1:0]b_resp_r;
  reg [IDW-1:0]b_id_r;

  assign s_awready = !sw_active && !b_valid;
  assign s_wready = sw_active;
  assign s_bid = b_id_r;
  assign s_bresp = b_resp_r;
  assign s_bvalid = b_valid;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      sw_active <= 1'b0;
      sw_addr <= 32'h0;
      sw_bad <= 1'b0;
      b_valid <= 1'b0;
      b_resp_r <= 2'b00;
      b_id_r <= {IDW{1'b0}};
    end else begin
      if (b_valid && s_bready) b_valid <= 1'b0;
      if (!sw_active) begin
        if (s_awvalid) begin
          sw_active <= 1'b1;
          sw_addr <= s_awaddr;
          sw_bad <= (s_awaddr[31:16] != 16'h0000);
          b_id_r <= s_awid;
        end
      end else begin
        if (s_wvalid) begin
          sw_addr <= sw_addr + 32'd4;
          if (s_wlast) begin
            sw_active <= 1'b0;
            b_valid <= 1'b1;
            b_resp_r <= sw_bad ? 2'b10 : 2'b00;
          end
        end
      end
    end
  end

  always @(posedge clk) begin
    if (sw_active && s_wvalid && !sw_bad) begin
      if (s_wstrb[0]) mem[sw_addr[15:2]][7:0] <= s_wdata[7:0];
      if (s_wstrb[1]) mem[sw_addr[15:2]][15:8] <= s_wdata[15:8];
      if (s_wstrb[2]) mem[sw_addr[15:2]][23:16] <= s_wdata[23:16];
      if (s_wstrb[3]) mem[sw_addr[15:2]][31:24] <= s_wdata[31:24];
    end
  end

  //read
  reg sr_active;
  reg [31:0]sr_addr;
  reg [7:0]sr_left;
  reg [31:0]rd_reg;
  reg [1:0]r_resp_r;
  reg [IDW-1:0]r_id_r;

  wire [31:0]sr_nxt = sr_addr + 32'd4;

  assign s_arready = !sr_active;
  assign s_rid = r_id_r;
  assign s_rdata = rd_reg;
  assign s_rresp = r_resp_r;
  assign s_rlast = sr_active && (sr_left == 8'd0);
  assign s_rvalid = sr_active;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      sr_active <= 1'b0;
      sr_addr <= 32'h0;
      sr_left <= 8'h0;
      r_resp_r <= 2'b00;
      r_id_r <= {IDW{1'b0}};
    end else begin
      if (!sr_active) begin
        if (s_arvalid) begin
          sr_active <= 1'b1;
          sr_addr <= s_araddr;
          sr_left <= s_arlen;
          r_resp_r <= (s_araddr[31:16] != 16'h0000) ? 2'b10 : 2'b00;
          r_id_r <= s_arid;
        end
      end else begin
        if (s_rvalid && s_rready) begin
          if (sr_left == 8'd0) begin
            sr_active <= 1'b0;
          end else begin
            sr_addr <= sr_nxt;
            sr_left <= sr_left - 8'd1;
          end
        end
      end
    end
  end

  //read reg (no reset, bram friendly)
  wire [13:0]rd_idx = sr_active ? sr_nxt[15:2] : s_araddr[15:2];
  wire rd_load = sr_active ? (s_rvalid && s_rready && (sr_left != 8'd0)) : s_arvalid;

  always @(posedge clk) begin
    if (rd_load) rd_reg <= mem[rd_idx];
  end

endmodule
