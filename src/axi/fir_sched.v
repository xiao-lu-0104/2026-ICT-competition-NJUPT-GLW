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
  input  wire [31:0] bus_addr,              //write address (sw_addr)
  input  wire [31:0] bus_raddr,             //read address (read_addr) -- L013: not sw_addr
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
  reg [31:0] blk_idx;
  reg [7:0]  err_code;

  wire [3:0] reg_idx = bus_addr[5:2];        //write decode
  wire [3:0] reg_ridx = bus_raddr[5:2];      //read decode
  wire       in_win  = (bus_addr[11:8] == 4'h3);
  wire [31:0] write_mask = {{8{bus_wstrb[3]}}, {8{bus_wstrb[2]}},
                            {8{bus_wstrb[1]}}, {8{bus_wstrb[0]}}};

  //CPU write (single cycle per beat; scheduler window is one 32-bit register).
  //Configuration registers are frozen while a run is in progress: a mid-run
  //change would desynchronise source/destination/stride between blocks.
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      r_src <= 32'h0; r_dst <= 32'h0; r_stride <= 32'h0;
      r_nblk <= 32'h0; r_blen <= 32'd504; r_cont <= 1'b0; r_ien <= 1'b0;
    end else if (bus_wr && in_win && !busy_w && !ctrl_start_r) begin
      case (reg_idx)
        R_CTRL: begin
          if (bus_wstrb[0]) r_cont <= bus_wdata[2];
          if (bus_wstrb[1]) r_ien  <= bus_wdata[9];
        end
        R_SRC:    r_src    <= (r_src & ~write_mask) | (bus_wdata & write_mask);
        R_DST:    r_dst    <= (r_dst & ~write_mask) | (bus_wdata & write_mask);
        R_STRIDE: r_stride <= (r_stride & ~write_mask) | (bus_wdata & write_mask);
        R_BLEN:   r_blen   <= (r_blen & ~write_mask) | (bus_wdata & write_mask);
        R_NBLK:   r_nblk   <= (r_nblk & ~write_mask) | (bus_wdata & write_mask);
        default: ;
      endcase
    end
  end

  //---- register read mux (bit positions documented; widths must total 32) ----
  //CTRL : [9] ien, [2] cont, [0] start (self-clearing)
  //STATUS: [23:16] err code, [15:8] block index, [2] err(W1C), [1] done(W1C), [0] busy
  always @(*) begin
    case (reg_ridx)
      R_CTRL:   bus_rdata = {22'b0, r_ien, 6'b0, r_cont, 1'b0, ctrl_start_r};
      R_STATUS: bus_rdata = {8'b0, err_code, blk_idx[7:0], 5'b0, err_r, done_r, busy_w};
      R_SRC:    bus_rdata = r_src;
      R_DST:    bus_rdata = r_dst;
      R_STRIDE: bus_rdata = r_stride;
      R_BLEN:   bus_rdata = r_blen;
      R_NBLK:   bus_rdata = r_nblk;
      R_DONE:   bus_rdata = done_blks;
      default:  bus_rdata = 32'h0;
    endcase
  end

  //One DMA task and one FIR block may be active independently. Pages are
  //reserved until their consumer completes, including a backpressured store.
  localparam [1:0] D_IDLE=0, D_ACCEPT=1, D_WAIT=2;
  reg [1:0] dma_state;
  reg dma_store, dma_page;
  reg core_active, core_page;
  reg [1:0] input_ready, output_ready, output_reserved;
  reg [31:0] load_idx, compute_idx;
  reg [32:0] load_src, load_dst, store_dst;
  reg range_pending;
  reg [7:0] abort_code;
  wire [31:0] blk_bytes = r_blen << 1;
  wire load_page = ~load_idx[0];
  wire compute_page = ~compute_idx[0];
  wire store_page = ~done_blks[0];
  //Earlier stores must become visible before a prefetch that aliases them.
  //Bounding the pending output interval also conservatively covers stride gaps.
  wire load_hazard = (load_idx != done_blks) && (load_src < load_dst) &&
                     (load_src + {1'b0, blk_bytes} > store_dst);
  wire load_bad = (load_src + {1'b0, blk_bytes} > 33'h10000) ||
                  (load_dst + {1'b0, blk_bytes} > 33'h10000);
  //configuration is valid only if it obeys the native-beat alignment and
  //block-size rules; the SRAM range is checked per block below.
  wire        cfg_bad =
      (r_blen == 32'd0) || (r_blen > 32'd508) || ((blk_bytes & 32'h0000_000F) != 0) ||
      (r_nblk == 32'd0) || (r_nblk > 32'd256) ||
      (r_src[3:0] != 4'd0) || (r_dst[3:0] != 4'd0) || (r_stride[3:0] != 4'd0) ||
      (r_stride < blk_bytes) || (r_src[31:16] != 0) || (r_dst[31:16] != 0);

  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      dma_state <= D_IDLE;
      dma_store <= 0; dma_page <= 0;
      core_active <= 0; core_page <= 0;
      input_ready <= 0; output_ready <= 0; output_reserved <= 0;
      load_idx <= 0; compute_idx <= 0;
      load_src <= 0; load_dst <= 0; store_dst <= 0;
      range_pending <= 0; abort_code <= 0;
      blk_idx <= 0; done_blks <= 0;
      busy_w <= 0; ctrl_start_r <= 0;
      done_r <= 0; err_r <= 0; err_code <= 0;
      fir_start <= 0; fir_blen <= 0; fir_blen_wr <= 0;
      fir_cont <= 0; fir_in_page <= 0; fir_out_page <= 0;
      dma_req <= 0; dma_src <= 0; dma_dst <= 0;
      dma_len <= 0; dma_ctrl <= 0;
    end else begin
      fir_start <= 0;
      fir_blen_wr <= 0;
      if (bus_wr && in_win && reg_idx == R_STATUS) begin
        if (bus_wstrb[0] && bus_wdata[1]) done_r <= 0;
        if (bus_wstrb[0] && bus_wdata[2]) begin err_r <= 0; err_code <= 0; end
      end
      if (bus_wr && in_win && reg_idx == R_CTRL && bus_wstrb[0] && bus_wdata[0] && !busy_w)
        ctrl_start_r <= 1;

      if (!busy_w && ctrl_start_r) begin
        ctrl_start_r <= 0;
        done_r <= 0; err_r <= 0; err_code <= 0;
        done_blks <= 0; blk_idx <= 0;
        input_ready <= 0; output_ready <= 0; output_reserved <= 0;
        load_idx <= 0; compute_idx <= 0;
        load_src <= {1'b0, r_src}; load_dst <= {1'b0, r_dst};
        store_dst <= {1'b0, r_dst};
        range_pending <= 0; abort_code <= 0;
        dma_state <= D_IDLE; dma_req <= 0; core_active <= 0;
        if (cfg_bad) begin err_r <= 1; err_code <= 8'h01; end
        else begin
          busy_w <= 1;
          fir_blen <= r_blen[8:0]; fir_blen_wr <= 1;
        end
      end else if (busy_w) begin
        //A started FIR block is allowed to drain even after a DMA error.
        if (core_active && fir_done) begin
          core_active <= 0;
          output_ready[core_page] <= 1;
        end

        case (dma_state)
          D_ACCEPT: if (dma_ready) begin dma_req <= 0; dma_state <= D_WAIT; end
          D_WAIT: begin
            if (dma_err) begin
              abort_code <= dma_store ? 8'h20 : 8'h10;
              dma_state <= D_IDLE;
            end else if (dma_done) begin
              dma_state <= D_IDLE;
              if (dma_store) begin
                output_ready[dma_page] <= 0;
                output_reserved[dma_page] <= 0;
                done_blks <= done_blks + 1;
                if (done_blks + 1 < r_nblk) blk_idx <= done_blks + 1;
                store_dst <= store_dst + {1'b0, r_stride};
              end else begin
                input_ready[dma_page] <= 1;
                load_idx <= load_idx + 1;
                load_src <= load_src + {1'b0, r_stride};
                load_dst <= load_dst + {1'b0, r_stride};
              end
            end
          end
          default: ;
        endcase

        if (abort_code != 0) begin
          if (!core_active && dma_state == D_IDLE) begin
            busy_w <= 0; err_r <= 1; err_code <= abort_code;
          end
        end else if (!(dma_state == D_WAIT && dma_err)) begin
          if (!core_active && !fir_busy && compute_idx < load_idx &&
              input_ready[compute_page] && !output_reserved[compute_page]) begin
            input_ready[compute_page] <= 0;
            output_reserved[compute_page] <= 1;
            core_active <= 1; core_page <= compute_page;
            compute_idx <= compute_idx + 1;
            fir_cont <= r_cont && compute_idx != 0;
            fir_in_page <= compute_page; fir_out_page <= compute_page;
            fir_start <= 1;
          end

          if (dma_state == D_IDLE) begin
            dma_len <= blk_bytes;
            dma_ctrl <= 32'h7B;
            //Retire outputs in order, then prefetch an available input page.
            if (output_ready[store_page]) begin
              dma_store <= 1; dma_page <= store_page;
              dma_src <= store_page ? 32'h40002800 : 32'h40000800;
              dma_dst <= store_dst[31:0];
              dma_req <= 1; dma_state <= D_ACCEPT;
            end else if (!range_pending && !load_hazard && load_idx < r_nblk &&
                         !input_ready[load_page] &&
                         !(core_active && core_page == load_page)) begin
              if (load_bad) range_pending <= 1;
              else begin
                dma_store <= 0; dma_page <= load_page;
                dma_src <= load_src[31:0];
                dma_dst <= load_page ? 32'h40002400 : 32'h40000400;
                dma_req <= 1; dma_state <= D_ACCEPT;
              end
            end
          end

          //A range failure drains all valid prefetched blocks first, retaining
          //the completed prefix reported by the serial implementation.
          if (!core_active && dma_state == D_IDLE) begin
            if (done_blks == r_nblk) begin busy_w <= 0; done_r <= 1; end
            else if (range_pending && done_blks == load_idx) begin
              busy_w <= 0; err_r <= 1; err_code <= 8'h02;
            end
          end
        end
      end
    end
  end
endmodule
