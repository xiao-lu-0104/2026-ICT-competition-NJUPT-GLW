`timescale 1ns/1ps

module fixed_round_shift_saturate #(
    parameter integer IN_WIDTH  = 48,
    parameter integer OUT_WIDTH = 16,
    parameter integer SHIFT     = 0
)(
    input  wire signed [IN_WIDTH-1:0]  iw_din,
    output wire signed [OUT_WIDTH-1:0] ow_dout
);

    generate
        if (SHIFT == 0) begin : g_no_shift
            signed_saturate_resize #(
                .IN_WIDTH(IN_WIDTH),
                .OUT_WIDTH(OUT_WIDTH)
            ) u_resize (
                .iw_din(iw_din),
                .ow_dout(ow_dout)
            );
        end else if (SHIFT < IN_WIDTH) begin : g_shift
            localparam [IN_WIDTH-1:0] LP_POS_LIMIT = (64'd1 << (OUT_WIDTH-1)) - 1;
            localparam [IN_WIDTH-1:0] LP_NEG_LIMIT = (64'd1 << (OUT_WIDTH-1));
            localparam [SHIFT-1:0] LP_HALF = (64'd1 << (SHIFT-1));

            reg [IN_WIDTH-1:0] r_magnitude;
            reg [IN_WIDTH-1:0] r_rounded;
            reg signed [OUT_WIDTH-1:0] r_output;

            always @* begin
                // Rounding the magnitude makes the operation symmetric for
                // positive and negative values, avoiding a negative DC bias.
                r_magnitude = iw_din[IN_WIDTH-1] ? (~iw_din + 1'b1) : iw_din;
                r_rounded = r_magnitude >> SHIFT;

                if ((r_magnitude[SHIFT-1:0] > LP_HALF) ||
                    ((r_magnitude[SHIFT-1:0] == LP_HALF) && r_rounded[0])) begin
                    r_rounded = r_rounded + 1'b1;
                end

                if (r_rounded > (iw_din[IN_WIDTH-1] ? LP_NEG_LIMIT : LP_POS_LIMIT)) begin
                    r_output = iw_din[IN_WIDTH-1] ?
                               {1'b1, {(OUT_WIDTH-1){1'b0}}} :
                               {1'b0, {(OUT_WIDTH-1){1'b1}}};
                end else if (iw_din[IN_WIDTH-1]) begin
                    r_output = (~r_rounded[OUT_WIDTH-1:0]) + 1'b1;
                end else begin
                    r_output = r_rounded[OUT_WIDTH-1:0];
                end
            end

            assign ow_dout = r_output;
        end else begin : g_shift_all_bits
            // This branch is not used by the supplied FIR configurations.
            // Any nonzero IN_WIDTH value shifted by at least IN_WIDTH rounds
            // to zero, except that a value with magnitude >= 2^(SHIFT-1)
            // cannot be represented by the input width.
            assign ow_dout = {OUT_WIDTH{iw_din[IN_WIDTH-1]}};
        end
    endgenerate
endmodule