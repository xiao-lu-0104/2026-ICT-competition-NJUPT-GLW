`timescale 1ns/1ps
module axi_sram_ctrl #(
  parameter   integer P_IDW  = 1,
  parameter   integer P_DW   = 32,         //32/64/128-bit port, including narrow transfers
  parameter   integer P_SIZE = 16384,      //words of P_DW bits: 16384x32 or 8192x64 = 64KB
  parameter           INIT_FILE = "none"   //board builds pass a firmware .mem path; simulation leaves "none" (TB preloads)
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
  input   wire [P_DW-1:0]  s_wdata,
  input   wire [P_DW/8-1:0]s_wstrb,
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
  output  wire [P_DW-1:0]  s_rdata,
  output  wire [1:0]       s_rresp,
  output  wire             s_rlast,
  output  wire             s_rvalid,
  input   wire             s_rready
);

  localparam  integer LP_BYTES = P_DW / 8;               //4/8/16: byte step per beat
  localparam  integer LP_OFF   = $clog2(LP_BYTES);

  (* ram_style = "block" *) reg [P_DW-1:0]mem [0:P_SIZE-1];

  //firmware preload: xilinx-style string parameter; synthesizes into BRAM INIT (board: pass fw.mem)
  initial begin
    if (INIT_FILE != "none") $readmemh(INIT_FILE, mem);
  end

  // RAM address/control state changes only on clk, including reset assertion.
  // reset_n is the domain reset: it must cover a clock edge. Reset cancels
  // in-flight AXI transactions; previously committed memory contents survive.
  // Suppress new handshakes during reset. Previously accepted writes may commit.
  // All masters/bridge endpoints share the domain flush at system reset.
  //write
  reg sw_active;
  reg [31:0]sw_addr;
  reg [2:0] sw_size;
  wire [LP_OFF:0] sw_step = {{LP_OFF{1'b0}},1'b1} << sw_size;
  reg sw_bad;
  reg b_valid;
  reg [1:0]b_resp_r;
  reg [P_IDW-1:0]b_id_r;

  assign s_awready = reset_n && !sw_active && !b_valid;
  assign s_wready = reset_n && sw_active;
  assign s_bid = b_id_r;
  assign s_bresp = b_resp_r;
  assign s_bvalid = reset_n && b_valid;

  always @(posedge clk) begin
    if (!reset_n) begin
      sw_active <= 1'b0;
      sw_addr <= 32'h0;
      sw_size <= LP_OFF;
      sw_bad <= 1'b0;
      b_valid <= 1'b0;
      b_resp_r <= 2'b00;
      b_id_r <= {P_IDW{1'b0}};
    end else begin
      if (b_valid && s_bready) b_valid <= 1'b0;
      if (!sw_active) begin
        if (s_awvalid) begin
          sw_active <= 1'b1;
          sw_addr <= s_awaddr;
          sw_size <= s_awsize;
          sw_bad <= (s_awaddr[31:16] != 16'h0000) || (s_awsize > LP_OFF);
          b_id_r <= s_awid;
        end
      end else begin
        if (s_wvalid) begin
          sw_addr <= sw_addr + sw_step;
          if (s_wlast) begin
            sw_active <= 1'b0;
            b_valid <= 1'b1;
            b_resp_r <= sw_bad ? 2'b10 : 2'b00;
          end
        end
      end
    end
  end

  // Commit only a previously accepted W beat. All RAM pins are driven by
  // clocked state; a reset edge can finish this accepted beat but cannot write
  // the next, unaccepted payload. B is accepted no earlier than its commit edge.
  reg ram_w_valid;
  reg [15:LP_OFF] ram_w_addr;
  reg [P_DW-1:0] ram_w_data;
  reg [LP_BYTES-1:0] ram_w_strb;
  always @(posedge clk) begin
    if (!reset_n) ram_w_valid <= 1'b0;
    else ram_w_valid <= sw_active && s_wvalid && !sw_bad;
    if (reset_n && sw_active && s_wvalid && !sw_bad) begin
      ram_w_addr <= sw_addr[15:LP_OFF];
      ram_w_data <= s_wdata;
      ram_w_strb <= s_wstrb;
    end
  end
  integer wb;
  always @(posedge clk) begin
    if (ram_w_valid) begin
      for (wb = 0; wb < LP_BYTES; wb = wb + 1)
        if (ram_w_strb[wb]) mem[ram_w_addr][8*wb +: 8] <= ram_w_data[8*wb +: 8];
    end
  end

  //read
  reg sr_active;
  reg [31:0]sr_addr;
  reg [2:0] sr_size;
  reg [7:0]sr_left;
  reg [P_DW-1:0]rd_reg;
  reg [1:0]r_resp_r;
  reg [P_IDW-1:0]r_id_r;

  wire [LP_OFF:0] sr_step = {{LP_OFF{1'b0}},1'b1} << sr_size;
  wire [31:0]sr_nxt = sr_addr + sr_step;

  assign s_arready = reset_n && !sr_active;
  assign s_rid = r_id_r;
  assign s_rdata = rd_reg;
  assign s_rresp = r_resp_r;
  assign s_rlast = sr_active && (sr_left == 8'd0);
  assign s_rvalid = reset_n && sr_active;

  always @(posedge clk) begin
    if (!reset_n) begin
      sr_active <= 1'b0;
      sr_addr <= 32'h0;
      sr_size <= LP_OFF;
      sr_left <= 8'h0;
      r_resp_r <= 2'b00;
      r_id_r <= {P_IDW{1'b0}};
    end else begin
      if (!sr_active) begin
        if (s_arvalid) begin
          sr_active <= 1'b1;
          sr_addr <= s_araddr;
          sr_size <= s_arsize;
          sr_left <= s_arlen;
          r_resp_r <= ((s_araddr[31:16] != 16'h0000) || (s_arsize > LP_OFF)) ? 2'b10 : 2'b00;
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
  wire [15:LP_OFF]rd_idx = sr_active ? sr_nxt[15:LP_OFF] : s_araddr[15:LP_OFF];
  // A reset may update this unobserved read latch; RVALID remains suppressed.
  // Do not gate BRAM EN with the asynchronous domain reset.
  wire rd_load = sr_active ? (s_rready && (sr_left != 8'd0)) : s_arvalid;

  always @(posedge clk) begin
    if (rd_load) rd_reg <= mem[rd_idx];
  end

endmodule
