`timescale 1ns/1ps

module fixed_round_shift_saturate_p10_candidate #(
    parameter integer P_IN_WIDTH  = 48,
    parameter integer P_OUT_WIDTH = 16,
    parameter integer P_SHIFT     = 0
)(
    input  wire signed [P_IN_WIDTH-1:0]  iw_din,
    output wire signed [P_OUT_WIDTH-1:0] ow_dout
);

    generate
        if (P_SHIFT == 0) begin : g_no_shift
            signed_saturate_resize #(
                .P_IN_WIDTH(P_IN_WIDTH),
                .P_OUT_WIDTH(P_OUT_WIDTH)
            ) u_resize (
                .iw_din(iw_din),
                .ow_dout(ow_dout)
            );
        end else if (P_SHIFT < P_IN_WIDTH) begin : g_shift
            if (P_OUT_WIDTH <= P_IN_WIDTH) begin : g_floor_round
                // Signed floor division plus a ties-to-even increment is
                // symmetric for negative values too. Keep one extra quotient
                // bit: rounding the largest positive input can carry out.
                localparam integer LP_ROUND_WIDTH = P_IN_WIDTH - P_SHIFT + 1;
                wire signed [LP_ROUND_WIDTH-1:0] floor_q;
                wire round_up;
                wire signed [LP_ROUND_WIDTH-1:0] increment;
                wire signed [LP_ROUND_WIDTH-1:0] rounded_q;
                assign floor_q = {iw_din[P_IN_WIDTH-1], iw_din[P_IN_WIDTH-1:P_SHIFT]};
                if (P_SHIFT == 1) begin : g_one_fraction_bit
                    assign round_up = iw_din[0] && iw_din[1];
                end else begin : g_fraction_bits
                    assign round_up = iw_din[P_SHIFT-1] &&
                        ((|iw_din[P_SHIFT-2:0]) || iw_din[P_SHIFT]);
                end
                assign increment = {{(LP_ROUND_WIDTH-1){1'b0}}, round_up};
                assign rounded_q = floor_q + increment;
                signed_saturate_resize #(
                    .P_IN_WIDTH(LP_ROUND_WIDTH), .P_OUT_WIDTH(P_OUT_WIDTH)
                ) u_resize (.iw_din(rounded_q), .ow_dout(ow_dout));
            end else begin : g_legacy_widen
                // Retain the old out-of-range slice behavior for this legacy
                // parameter combination; P10 changes only the supported
                // narrowing/equal-width shift configurations.
                localparam [P_IN_WIDTH-1:0] LP_POS_LIMIT = (64'd1 << (P_OUT_WIDTH-1)) - 1;
                localparam [P_IN_WIDTH-1:0] LP_NEG_LIMIT = (64'd1 << (P_OUT_WIDTH-1));
                localparam [P_SHIFT-1:0] LP_HALF = (64'd1 << (P_SHIFT-1));

                reg [P_IN_WIDTH-1:0] r_magnitude;
                reg [P_IN_WIDTH-1:0] r_rounded;
                reg signed [P_OUT_WIDTH-1:0] r_output;

                always @* begin
                    // Rounding the magnitude makes the operation symmetric for
                    // positive and negative values, avoiding a negative DC bias.
                    r_magnitude = iw_din[P_IN_WIDTH-1] ? (~iw_din + 1'b1) : iw_din;
                    r_rounded = r_magnitude >> P_SHIFT;

                    if ((r_magnitude[P_SHIFT-1:0] > LP_HALF) ||
                        ((r_magnitude[P_SHIFT-1:0] == LP_HALF) && r_rounded[0])) begin
                        r_rounded = r_rounded + 1'b1;
                    end

                    if (r_rounded > (iw_din[P_IN_WIDTH-1] ? LP_NEG_LIMIT : LP_POS_LIMIT)) begin
                        r_output = iw_din[P_IN_WIDTH-1] ?
                                   {1'b1, {(P_OUT_WIDTH-1){1'b0}}} :
                                   {1'b0, {(P_OUT_WIDTH-1){1'b1}}};
                    end else if (iw_din[P_IN_WIDTH-1]) begin
                        r_output = (~r_rounded[P_OUT_WIDTH-1:0]) + 1'b1;
                    end else begin
                        r_output = r_rounded[P_OUT_WIDTH-1:0];
                    end
                end

                assign ow_dout = r_output;
            end
        end else begin : g_shift_all_bits
            // This branch is not used by the supplied FIR configurations.
            // Any nonzero P_IN_WIDTH value shifted by at least P_IN_WIDTH rounds
            // to zero, except that a value with magnitude >= 2^(P_SHIFT-1)
            // cannot be represented by the input width.
            assign ow_dout = {P_OUT_WIDTH{iw_din[P_IN_WIDTH-1]}};
        end
    endgenerate
endmodule
