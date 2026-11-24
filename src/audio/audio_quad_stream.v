`timescale 1ns/1ps
// Data-clock-domain bridge to an EXCLUSIVELY owned four-lane FIR.
// Both bridge and FIR must receive the same synchronous reset. Configure the
// FIR before starting capture. This module is not a CPU/DMA ownership mux.
// Every group visits the FIR, including bypass groups, to keep history warm.
// Mode is sampled with the FIRST sample of each group of four. No tail flush:
// use for continuous mono audio, not finite buffers with arbitrary lengths.
module audio_quad_stream (
  input wire clk,
  input wire rst,
  input wire bypass,
  input wire [15:0] s_data,
  input wire s_valid,
  output wire s_ready,
  output wire [15:0] m_data,
  output wire m_valid,
  input wire m_ready,
  output wire [63:0] fir_s_data,
  output wire fir_s_valid,
  input wire fir_s_ready,
  input wire [63:0] fir_m_data,
  input wire fir_m_valid,
  output wire fir_m_ready
);
  localparam COLLECT = 2'd0, ISSUE = 2'd1, WAIT_RESULT = 2'd2, DRAIN = 2'd3;
  reg [1:0] state, sample_index;
  reg [63:0] input_group, output_group;
  reg group_bypass;
  assign s_ready = !rst && state == COLLECT;
  assign m_valid = !rst && state == DRAIN;
  assign m_data = output_group[15:0];
  assign fir_s_valid = !rst && state == ISSUE;
  assign fir_s_data = input_group;
  assign fir_m_ready = !rst && state == WAIT_RESULT;

  always @(posedge clk) begin
    if (rst) begin
      state <= COLLECT;
      sample_index <= 0;
      input_group <= 0;
      output_group <= 0;
      group_bypass <= 1;
    end else begin
      case (state)
        COLLECT: if (s_valid && s_ready) begin
          input_group[sample_index*16 +: 16] <= s_data;
          if (sample_index == 0) group_bypass <= bypass;
          if (sample_index == 3) begin
            sample_index <= 0;
            state <= ISSUE;
          end else sample_index <= sample_index + 1'b1;
        end
        ISSUE: if (fir_s_valid && fir_s_ready) state <= WAIT_RESULT;
        WAIT_RESULT: if (fir_m_valid && fir_m_ready) begin
          output_group <= group_bypass ? input_group : fir_m_data;
          sample_index <= 0;
          state <= DRAIN;
        end
        DRAIN: if (m_valid && m_ready) begin
          output_group <= {16'd0, output_group[63:16]};
          if (sample_index == 3) begin
            sample_index <= 0;
            state <= COLLECT;
          end else sample_index <= sample_index + 1'b1;
        end
      endcase
    end
  end
endmodule
