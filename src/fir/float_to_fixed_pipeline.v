`timescale 1ns/1ps

module float_to_fixed_pipeline #(
    parameter   integer P_FLOAT_EXP_WIDTH  = 8,
    parameter   integer P_FLOAT_FRAC_WIDTH = 23,
    parameter   integer P_FLOAT_EXP_BIAS   = (1 << (P_FLOAT_EXP_WIDTH - 1)) - 1,
    parameter   integer P_FIXED_WIDTH      = 18,
    parameter   integer P_FIXED_FRAC_BITS  = 17
)(
    input  wire iw_clk,
    input  wire iw_rst,

    input  wire s_valid,
    output wire s_ready,
    input  wire [(1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH)-1:0] s_float,
    input  wire s_last,

    output wire m_valid,
    input  wire m_ready,
    output wire signed [P_FIXED_WIDTH-1:0] m_fixed,
    output wire m_last,
    output wire m_overflow,
    output wire m_invalid
);
    localparam integer LP_FLOAT_WIDTH = 1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH;
    localparam integer LP_SIG_WIDTH   = P_FLOAT_FRAC_WIDTH + 1;
    localparam integer LP_WORK_WIDTH  =
        (P_FIXED_WIDTH > LP_SIG_WIDTH ? P_FIXED_WIDTH : LP_SIG_WIDTH) + 1;

    localparam [1:0] LP_FINITE  = 2'd0;
    localparam [1:0] LP_ZERO    = 2'd1;
    localparam [1:0] LP_INF     = 2'd2;
    localparam [1:0] LP_NAN     = 2'd3;
    localparam [LP_WORK_WIDTH-1:0] LP_ONE =
        {{(LP_WORK_WIDTH-1){1'b0}}, 1'b1};
    localparam [LP_WORK_WIDTH-1:0] LP_MAX_POS =
        (LP_ONE << (P_FIXED_WIDTH-1)) - 1'b1;
    localparam [LP_WORK_WIDTH-1:0] LP_MAX_NEG =
        LP_ONE << (P_FIXED_WIDTH-1);
    localparam [P_FLOAT_EXP_WIDTH-1:0] LP_EXP_ALL_ONES =
        {P_FLOAT_EXP_WIDTH{1'b1}};

    wire w_input_sign = s_float[LP_FLOAT_WIDTH-1];
    wire [P_FLOAT_EXP_WIDTH-1:0] w_input_exponent =
        s_float[P_FLOAT_FRAC_WIDTH +: P_FLOAT_EXP_WIDTH];
    wire [P_FLOAT_FRAC_WIDTH-1:0] w_input_fraction =
        s_float[P_FLOAT_FRAC_WIDTH-1:0];

    reg r_stage1_valid;
    reg r_stage1_sign;
    reg r_stage1_last;
    reg [1:0] r_stage1_kind;
    reg [LP_WORK_WIDTH-1:0] r_stage1_significand;
    integer r_stage1_shift;

    reg r_stage2_valid;
    reg signed [P_FIXED_WIDTH-1:0] r_stage2_fixed;
    reg r_stage2_last;
    reg r_stage2_overflow;
    reg r_stage2_invalid;

    wire w_stage2_ready = !r_stage2_valid || m_ready;
    assign s_ready = !r_stage1_valid || w_stage2_ready;
    assign m_valid = r_stage2_valid;
    assign m_fixed = r_stage2_fixed;
    assign m_last = r_stage2_last;
    assign m_overflow = r_stage2_overflow;
    assign m_invalid = r_stage2_invalid;

    reg [LP_WORK_WIDTH-1:0] r_quotient;
    reg [LP_WORK_WIDTH-1:0] r_remainder;
    reg [LP_WORK_WIDTH-1:0] r_half;
    reg [LP_WORK_WIDTH-1:0] r_rounded;
    reg signed [P_FIXED_WIDTH-1:0] r_next_fixed;
    reg r_next_overflow;
    reg r_next_invalid;
    integer r_right_shift;

    always @* begin
        r_quotient = {LP_WORK_WIDTH{1'b0}};
        r_remainder = {LP_WORK_WIDTH{1'b0}};
        r_half = {LP_WORK_WIDTH{1'b0}};
        r_rounded = {LP_WORK_WIDTH{1'b0}};
        r_next_fixed = {P_FIXED_WIDTH{1'b0}};
        r_next_overflow = 1'b0;
        r_next_invalid = 1'b0;
        r_right_shift = 0;

        case (r_stage1_kind)
            LP_NAN: begin
                r_next_invalid = 1'b1;
            end
            LP_INF: begin
                r_next_overflow = 1'b1;
                r_next_fixed = r_stage1_sign ?
                    {1'b1, {(P_FIXED_WIDTH-1){1'b0}}} :
                    {1'b0, {(P_FIXED_WIDTH-1){1'b1}}};
            end
            LP_ZERO: begin
                r_next_fixed = {P_FIXED_WIDTH{1'b0}};
            end
            default: begin
                if (r_stage1_shift >= 0) begin
                    if ((r_stage1_shift >= LP_WORK_WIDTH) ||
                        (r_stage1_significand >
                         ({LP_WORK_WIDTH{1'b1}} >> r_stage1_shift)))
                        r_rounded = {LP_WORK_WIDTH{1'b1}};
                    else
                        r_rounded = r_stage1_significand << r_stage1_shift;
                end else begin
                    r_right_shift = -r_stage1_shift;
                    if (r_right_shift >= LP_WORK_WIDTH) begin
                        r_rounded = {LP_WORK_WIDTH{1'b0}};
                    end else begin
                        r_quotient = r_stage1_significand >> r_right_shift;
                        r_remainder = r_stage1_significand &
                                      ((LP_ONE << r_right_shift) - 1'b1);
                        r_half = LP_ONE << (r_right_shift - 1);
                        r_rounded = r_quotient;
                        if ((r_remainder > r_half) ||
                            ((r_remainder == r_half) && r_quotient[0]))
                            r_rounded = r_rounded + 1'b1;
                    end
                end

                if (r_rounded >
                    (r_stage1_sign ? LP_MAX_NEG : LP_MAX_POS)) begin
                    r_next_overflow = 1'b1;
                    r_next_fixed = r_stage1_sign ?
                        {1'b1, {(P_FIXED_WIDTH-1){1'b0}}} :
                        {1'b0, {(P_FIXED_WIDTH-1){1'b1}}};
                end else if (r_stage1_sign) begin
                    r_next_fixed =
                        (~r_rounded[P_FIXED_WIDTH-1:0]) + 1'b1;
                end else begin
                    r_next_fixed = r_rounded[P_FIXED_WIDTH-1:0];
                end
            end
        endcase
    end

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_stage1_valid <= 1'b0;
            r_stage1_sign <= 1'b0;
            r_stage1_last <= 1'b0;
            r_stage1_kind <= LP_ZERO;
            r_stage1_significand <= {LP_WORK_WIDTH{1'b0}};
            r_stage1_shift <= 0;
            r_stage2_valid <= 1'b0;
            r_stage2_fixed <= {P_FIXED_WIDTH{1'b0}};
            r_stage2_last <= 1'b0;
            r_stage2_overflow <= 1'b0;
            r_stage2_invalid <= 1'b0;
        end else begin
            if (w_stage2_ready) begin
                r_stage2_valid <= r_stage1_valid;
                if (r_stage1_valid) begin
                    r_stage2_fixed <= r_next_fixed;
                    r_stage2_last <= r_stage1_last;
                    r_stage2_overflow <= r_next_overflow;
                    r_stage2_invalid <= r_next_invalid;
                end
            end

            if (s_ready) begin
                r_stage1_valid <= s_valid;
                if (s_valid) begin
                    r_stage1_sign <= w_input_sign;
                    r_stage1_last <= s_last;
                    r_stage1_significand <= {LP_WORK_WIDTH{1'b0}};
                    r_stage1_shift <= 0;

                    if (w_input_exponent == LP_EXP_ALL_ONES) begin
                        r_stage1_kind <=
                            (w_input_fraction == 0) ? LP_INF : LP_NAN;
                    end else if ((w_input_exponent == 0) &&
                                 (w_input_fraction == 0)) begin
                        r_stage1_kind <= LP_ZERO;
                    end else if (w_input_exponent == 0) begin
                        r_stage1_kind <= LP_FINITE;
                        r_stage1_significand[P_FLOAT_FRAC_WIDTH-1:0] <=
                            w_input_fraction;
                        r_stage1_shift <= P_FIXED_FRAC_BITS + 1 -
                            P_FLOAT_EXP_BIAS - P_FLOAT_FRAC_WIDTH;
                    end else begin
                        r_stage1_kind <= LP_FINITE;
                        r_stage1_significand[P_FLOAT_FRAC_WIDTH:0] <=
                            {1'b1, w_input_fraction};
                        r_stage1_shift <= w_input_exponent +
                            P_FIXED_FRAC_BITS - P_FLOAT_EXP_BIAS -
                            P_FLOAT_FRAC_WIDTH;
                    end
                end
            end
        end
    end

endmodule
