`timescale 1ns/1ps

module signed_saturate_resize #(
    parameter integer P_IN_WIDTH  = 24,
    parameter integer P_OUT_WIDTH = 12
)(
    input  wire signed [P_IN_WIDTH-1:0]  iw_din,
    output wire signed [P_OUT_WIDTH-1:0] ow_dout
);

    generate
        if (P_IN_WIDTH > P_OUT_WIDTH) begin : gen_sat_trunc

            localparam integer CHECK_WIDTH = P_IN_WIDTH - P_OUT_WIDTH + 1;

            wire [CHECK_WIDTH-1:0] high_bits;
            wire no_overflow;

            assign high_bits = iw_din[P_IN_WIDTH-1 : P_OUT_WIDTH-1];

            assign no_overflow = (high_bits == {CHECK_WIDTH{1'b0}}) || (high_bits == {CHECK_WIDTH{1'b1}});

            assign ow_dout = no_overflow ?
                         iw_din[P_OUT_WIDTH-1:0] :
                      (
                          iw_din[P_IN_WIDTH-1] ?
                          {1'b1, {(P_OUT_WIDTH-1){1'b0}}} :
                          {1'b0, {(P_OUT_WIDTH-1){1'b1}}}
                      );

        end else if (P_IN_WIDTH == P_OUT_WIDTH) begin : gen_same_width

          assign ow_dout = iw_din;

        end else begin : gen_sign_extend

            assign ow_dout = {{(P_OUT_WIDTH-P_IN_WIDTH){iw_din[P_IN_WIDTH-1]}}, iw_din};

        end

    endgenerate

endmodule
