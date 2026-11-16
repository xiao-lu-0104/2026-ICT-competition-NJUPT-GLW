`timescale 1ns/1ps
//P05: fixed two-page block scheduler for the quad FIR.
//It owns the DMA <-> FIR cadence for back-to-back blocks:
//  DMA: SRAM[src + blk*stride] -> FIR IN page (p)
//  FIR: run one block on page p
//  DMA: FIR OUT page (p) -> SRAM[dst + blk*stride]
//  p toggles every block; CONT is asserted from block 1 on when requested,
//  so the core keeps coefficients and history across blocks.
//Register window: FIR 0x4000_0300..0x031F (addr[11:8]==3), 32-bit CPU writes.
//Errors stop the chain: no new block is accepted, the in-flight DMA burst set
//finishes by protocol (dma6 drains promised beats), STATUS.ERR stays set.
module fir_sched #(
  parameter integer P_SPC = 4               //samples per 16-bit stream word
)(
  input  wire        clk,
  input  wire        reset_n,

  //CPU register window (byte address inside the FIR 0x4000_0000 page)
  input  wire        bus_wr,                //write data phase active
  input  wire [31:0] bus_addr,
  input  wire [31:0] bus_wdata,
  input  wire [3:0]  bus_wstrb,
  output reg  [31:0] bus_rdata,             //read mux value for [11:8]==3

  //FIR local handshake (data domain, same clk)
  output reg         fir_start,             //one-cycle start pulse
  output reg  [8:0]  fir_blen,              //samples for this block
  output reg         fir_blen_wr,           //one-cycle BLEN update
  output reg         fir_cont,              //CONT level for this block
  output reg         fir_in_page,
  output reg         fir_out_page,
  input  wire        fir_busy,
  input  wire        fir_done,              //one-cycle completion pulse

  //DMA virtual-channel request (to dma6)
  output reg         dma_req,
  output reg  [31:0] dma_src,
  output reg  [31:0] dma_dst,
  output reg  [31:0] dma_len,               //bytes, 16B aligned
  output reg  [31:0] dma_ctrl,
  input  wire        dma_ready,
  input  wire        dma_done,
  input  wire        dma_err
);

  //---- register map (offsets by addr[5:2]) ----
  localparam [3:0] R_CTRL=4'd0, R_STATUS=4'd1, R_SRC=4'd2, R_DST=4'd3,
                   R_STRIDE=4'd4, R_BLEN=4'd5, R_NBLK=4'd6, R_DONE=4'd7;

  reg [31:0] r_src, r_dst, r_stride, r_nblk;
  reg [31:0] r_blen;                        //samples
  reg        r_cont;                        //CONT from block 1 on
  reg        r_ien;                         //reserved: irq enable (status only)
  reg        done_r, err_r;
  reg        busy_w;
  reg        ctrl_start_r;
  reg [31:0] done_blks;

  wire [3:0] reg_idx = bus_addr[5:2];
  wire       in_win  = (bus_addr[11:8] == 4'h3);

  //CPU write (single cycle per beat; scheduler window is one 32-bit register)
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      r_src <= 32'h0; r_dst <= 32'h0; r_stride <= 32'h0;
      r_nblk <= 32'h0; r_blen <= 32'd504; r_cont <= 1'b0; r_ien <= 1'b0;
    end else if (bus_wr && in_win) begin
      case (reg_idx)
        R_CTRL: begin
          if (bus_wstrb[0]) r_cont <= bus_wdata[2];
          if (bus_wstrb[1]) r_ien  <= bus_wdata[9];
        end
        R_SRC:    if (bus_wstrb[0]) r_src    <= bus_wdata;
        R_DST:    if (bus_wstrb[0]) r_dst    <= bus_wdata;
        R_STRIDE: if (bus_wstrb[0]) r_stride <= bus_wdata;
        R_BLEN:   if (bus_wstrb[0]) r_blen   <= bus_wdata;
        R_NBLK:   if (bus_wstrb[0]) r_nblk   <= bus_wdata;
        default: ;
      endcase
    end
  end

  //STATUS: [0] busy, [1] done (W1C), [2] err (W1C), [15:8] block idx, [23:16] err code
  reg [31:0] blk_idx;
  reg [7:0]  err_code;

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      done_r <= 1'b0; err_r <= 1'b0;
    end else if (bus_wr && in_win && reg_idx == R_STATUS) begin
      if (bus_wstrb[0] && bus_wdata[1]) done_r <= 1'b0;
      if (bus_wstrb[0] && bus_wdata[2]) begin err_r <= 1'b0; err_code <= 8'd0; end
    end
  end

  //---- register read mux (one register per 32-bit slot) ----
  always @(*) begin
    case (reg_idx)
      R_CTRL:   bus_rdata = {22'b0, r_ien, 6'b0, r_cont, 2'b0, ctrl_start_r};
      R_STATUS: bus_rdata = {err_code, blk_idx[7:0], 6'b0, err_r, done_r, busy_w};
      R_SRC:    bus_rdata = r_src;
      R_DST:    bus_rdata = r_dst;
      R_STRIDE: bus_rdata = r_stride;
      R_BLEN:   bus_rdata = r_blen;
      R_NBLK:   bus_rdata = r_nblk;
      R_DONE:   bus_rdata = done_blks;
      default:  bus_rdata = 32'h0;
    endcase
  end

  //---- scheduler FSM ----
  localparam [2:0] S_IDLE=3'd0, S_LD_REQ=3'd1, S_LD_WAIT=3'd2,
                   S_FIR_REQ=3'd3, S_FIR_WAIT=3'd4,
                   S_ST_REQ=3'd5, S_ST_WAIT=3'd6;

  reg [2:0]  st;


  wire [31:0] blk_bytes   = r_blen << 1;                 //16-bit samples
  wire [31:0] ld_src_addr = r_src + blk_idx * r_stride;
  wire [31:0] st_dst_addr = r_dst + blk_idx * r_stride;
  wire [31:0] in_win_addr  = fir_in_page  ? 32'h4000_2400 : 32'h4000_0400;
  wire [31:0] out_win_addr = fir_out_page ? 32'h4000_2800 : 32'h4000_0800;
  wire        last_blk     = (blk_idx >= r_nblk - 32'd1);

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      st <= S_IDLE;
      blk_idx <= 32'd0;
      done_blks <= 32'd0;
      busy_w <= 1'b0;
      ctrl_start_r <= 1'b0;
      err_code <= 8'd0;
      fir_start <= 1'b0; fir_blen <= 9'd0; fir_blen_wr <= 1'b0;
      fir_cont <= 1'b0; fir_in_page <= 1'b0; fir_out_page <= 1'b0;
      dma_req <= 1'b0; dma_src <= 32'h0; dma_dst <= 32'h0;
      dma_len <= 32'h0; dma_ctrl <= 32'h0;
    end else begin
      fir_start   <= 1'b0;
      fir_blen_wr <= 1'b0;

      //start pulse (bit0, self-clearing when accepted)
      if (bus_wr && in_win && reg_idx == R_CTRL && bus_wstrb[0] && bus_wdata[0])
        ctrl_start_r <= 1'b1;

      case (st)
        S_IDLE: begin
          busy_w <= 1'b0;
          if (ctrl_start_r && !busy_w) begin
            ctrl_start_r <= 1'b0;
            if ((r_blen == 0) || (r_blen > 508) || (r_nblk == 0) ||
                ((blk_bytes & 32'hF) != 0)) begin
              err_code <= 8'h01;                  //bad configuration
              err_r <= 1'b1;
            end else begin
              st <= S_LD_REQ;
              blk_idx <= 32'd0;
              done_blks <= 32'd0;
              done_r <= 1'b0;
              err_code <= 8'd0;
              busy_w <= 1'b1;
            end
          end
        end

        S_LD_REQ: begin
          fir_blen    <= r_blen[8:0];
          fir_blen_wr <= 1'b1;
          fir_in_page  <= ~blk_idx[0];
          fir_out_page <= ~blk_idx[0];
          dma_src  <= ld_src_addr;
          dma_dst  <= in_win_addr;
          dma_len  <= blk_bytes;
          //start|inten|burst16|long|inc|inc ; channel 6 virtual
          dma_ctrl <= 32'h0000_007B;
          dma_req  <= 1'b1;
          st <= S_LD_WAIT;
        end

        S_LD_WAIT: begin
          if (dma_ready) dma_req <= 1'b0;
          if (dma_err) begin
            err_code <= 8'h10;                    //input copy failed
            dma_req  <= 1'b0;
            st <= S_IDLE;
          end else if (dma_done) begin
            dma_req <= 1'b0;
            st <= S_FIR_REQ;
          end
        end

        S_FIR_REQ: begin
          //one cycle between BLEN write and start so the wrapper sees them apart
          if (!fir_busy) begin
            fir_cont <= (r_cont && (blk_idx != 32'd0));
            fir_start <= 1'b1;
            st <= S_FIR_WAIT;
          end
        end

        S_FIR_WAIT: begin
          if (fir_done) st <= S_ST_REQ;
        end

        S_ST_REQ: begin
          dma_src  <= out_win_addr;
          dma_dst  <= st_dst_addr;
          dma_len  <= blk_bytes;
          dma_ctrl <= 32'h0000_007B;
          dma_req  <= 1'b1;
          st <= S_ST_WAIT;
        end

        S_ST_WAIT: begin
          if (dma_ready) dma_req <= 1'b0;
          if (dma_err) begin
            err_code <= 8'h20;                    //output copy failed
            err_r <= 1'b1;
            dma_req  <= 1'b0;
            st <= S_IDLE;
          end else if (dma_done) begin
            dma_req <= 1'b0;
            done_blks <= done_blks + 32'd1;
            if (last_blk) begin
              done_r <= 1'b1;
              st <= S_IDLE;
            end else begin
              blk_idx <= blk_idx + 32'd1;
              st <= S_LD_REQ;
            end
          end
        end

        default: st <= S_IDLE;
      endcase

      //clear the one-shot start if it was never consumed (defensive)
      if (ctrl_start_r && (st != S_IDLE)) ctrl_start_r <= 1'b0;
    end
  end

endmodule
