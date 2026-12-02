`timescale 1ns/1ps

// Technology-independent, clock-enabled preadd/multiply/cascade pipeline.
// Synthesis infers physical DSP resources from arithmetic; no vendor
// arithmetic primitive is instantiated in the scored FIR datapath.
module fir_madd #(
    parameter integer P_DATA_WIDTH = 16,
    parameter integer P_COEFF_WIDTH = 16,
    parameter integer P_ACC_WIDTH = 48,
    parameter integer P_FIRST = 0,
    parameter integer P_CASCADE_REG = 1
) (
    input wire iw_clk, iw_rst, iw_ce,
    input wire signed [P_DATA_WIDTH-1:0] iw_left, iw_right,
    input wire signed [P_COEFF_WIDTH-1:0] iw_coeff,
    input wire signed [P_ACC_WIDTH-1:0] iw_cascade,
    output wire signed [P_ACC_WIDTH-1:0] ow_cascade
);
    reg signed [P_DATA_WIDTH-1:0] r_left, r_right;
    reg signed [P_COEFF_WIDTH-1:0] r_coeff_1, r_coeff_2;
    reg signed [P_DATA_WIDTH:0] r_pair;
    (* use_dsp = "yes" *) reg signed [P_DATA_WIDTH+P_COEFF_WIDTH:0] r_product;
    wire signed [P_ACC_WIDTH-1:0] w_product = r_product;
    wire signed [P_ACC_WIDTH-1:0] w_sum = P_FIRST ? w_product : w_product + iw_cascade;
    always @(posedge iw_clk) begin
        if(iw_rst) begin
            r_left<=0; r_right<=0; r_coeff_1<=0; r_coeff_2<=0;
            r_pair<=0; r_product<=0;
        end else if(iw_ce) begin
            r_left<=iw_left; r_right<=iw_right;
            r_coeff_1<=iw_coeff; r_coeff_2<=r_coeff_1;
            // Signed 16-bit operands and a 17-bit destination let synthesis
            // pack the pre-adder and its registers into the DSP itself.
            r_pair<=r_left+r_right;
            r_product<=r_pair*r_coeff_2;
        end
    end
    generate
        if(P_CASCADE_REG) begin : g_registered
            reg signed [P_ACC_WIDTH-1:0] r_sum;
            always @(posedge iw_clk) begin
                if(iw_rst) r_sum<=0;
                else if(iw_ce) r_sum<=w_sum;
            end
            assign ow_cascade=r_sum;
        end else begin : g_combinational
            assign ow_cascade=w_sum;
        end
    endgenerate
endmodule


module fir_sum_tree #(
    parameter integer P_WIDTH = 48,
    parameter integer P_INPUTS = 1
) (
    input  wire        [P_INPUTS*P_WIDTH-1:0] iw_data,
    output wire signed [P_WIDTH-1:0]          ow_sum
);
    generate
        if (P_INPUTS == 1) begin : g_leaf
            assign ow_sum = $signed(iw_data[P_WIDTH-1:0]);
        end else begin : g_branch
            localparam integer LP_LEFT_INPUTS = P_INPUTS / 2;
            localparam integer LP_RIGHT_INPUTS = P_INPUTS - LP_LEFT_INPUTS;
            wire signed [P_WIDTH-1:0] w_left_sum;
            wire signed [P_WIDTH-1:0] w_right_sum;

            fir_sum_tree #(
                .P_WIDTH(P_WIDTH),
                .P_INPUTS(LP_LEFT_INPUTS)
            ) u_left (
                .iw_data(iw_data[LP_LEFT_INPUTS*P_WIDTH-1:0]),
                .ow_sum(w_left_sum)
            );

            fir_sum_tree #(
                .P_WIDTH(P_WIDTH),
                .P_INPUTS(LP_RIGHT_INPUTS)
            ) u_right (
                .iw_data(iw_data[P_INPUTS*P_WIDTH-1:LP_LEFT_INPUTS*P_WIDTH]),
                .ow_sum(w_right_sum)
            );

            assign ow_sum = w_left_sum + w_right_sum;
        end
    endgenerate
endmodule

module fir_phase_accum #(
    parameter integer P_ACC_WIDTH = 48
) (
    input wire iw_clk, iw_rst, iw_ce, iw_valid, iw_first,
    input wire signed [P_ACC_WIDTH-1:0] iw_data,
    output wire signed [P_ACC_WIDTH-1:0] ow_data
);
    reg signed [P_ACC_WIDTH-1:0] r_sum;
    assign ow_data=r_sum;
    always @(posedge iw_clk) begin
        if(iw_rst) r_sum<=0;
        else if(iw_ce && iw_valid) r_sum<=iw_first ? iw_data : r_sum+iw_data;
    end
endmodule
