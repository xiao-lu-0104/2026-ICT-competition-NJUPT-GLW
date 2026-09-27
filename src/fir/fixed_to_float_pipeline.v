`timescale 1ns/1ps

module fixed_to_float_pipeline #(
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
    input  wire signed [P_FIXED_WIDTH-1:0] s_fixed,

    output wire m_valid,
    input  wire m_ready,
    output wire [(1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH)-1:0] m_float
);

    localparam integer LP_FLOAT_WIDTH = 1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH;
    localparam integer LP_EXP_MAX = (1 << P_FLOAT_EXP_WIDTH) - 1;
    localparam integer LP_WORK_WIDTH =
        ((P_FIXED_WIDTH + 1) > (P_FLOAT_FRAC_WIDTH + 2)) ?
        (P_FIXED_WIDTH + 1) : (P_FLOAT_FRAC_WIDTH + 2);
    localparam integer LP_SUBNORMAL_SHIFT =
        P_FLOAT_EXP_BIAS + P_FLOAT_FRAC_WIDTH - 1 - P_FIXED_FRAC_BITS;
    localparam [LP_WORK_WIDTH-1:0] LP_ONE =
        {{(LP_WORK_WIDTH-1){1'b0}}, 1'b1};

    reg r_stage1_valid;
    reg r_stage1_sign;
    reg [LP_WORK_WIDTH-1:0] r_stage1_magnitude;
    integer r_stage1_msb;

    reg r_stage2_valid;
    reg [LP_FLOAT_WIDTH-1:0] r_stage2_float;

    wire w_stage2_ready = !r_stage2_valid || m_ready;
    assign s_ready = !r_stage1_valid || w_stage2_ready;
    assign m_valid = r_stage2_valid;
    assign m_float = r_stage2_float;

    reg [P_FIXED_WIDTH-1:0] r_input_magnitude;
    integer r_input_msb;
    integer r_index;

    always @* begin
        r_input_magnitude = s_fixed[P_FIXED_WIDTH-1] ?
                            (~s_fixed + 1'b1) : s_fixed;
        r_input_msb = -1;
        for (r_index = 0; r_index < P_FIXED_WIDTH;
             r_index = r_index + 1) begin
            if (r_input_magnitude[r_index])
                r_input_msb = r_index;
        end
    end

    reg [LP_WORK_WIDTH-1:0] r_significand;
    reg [LP_WORK_WIDTH-1:0] r_remainder;
    reg [LP_WORK_WIDTH-1:0] r_half;
    reg [LP_WORK_WIDTH-1:0] r_fraction;
    reg [LP_FLOAT_WIDTH-1:0] r_next_float;
    integer r_shift;
    integer r_unbiased;
    integer r_exponent;

    always @* begin
        r_significand = {LP_WORK_WIDTH{1'b0}};
        r_remainder = {LP_WORK_WIDTH{1'b0}};
        r_half = {LP_WORK_WIDTH{1'b0}};
        r_fraction = {LP_WORK_WIDTH{1'b0}};
        r_shift = 0;
        r_unbiased = 0;
        r_exponent = 0;
        r_next_float = {LP_FLOAT_WIDTH{1'b0}};

        r_next_float[LP_FLOAT_WIDTH-1] =
            (r_stage1_msb >= 0) ? r_stage1_sign : 1'b0;

        if (r_stage1_msb >= 0) begin
            r_unbiased = r_stage1_msb - P_FIXED_FRAC_BITS;
            if (r_unbiased < (1 - P_FLOAT_EXP_BIAS)) begin
                if (LP_SUBNORMAL_SHIFT >= 0) begin
                    if ((LP_SUBNORMAL_SHIFT >= LP_WORK_WIDTH) ||
                        (r_stage1_magnitude >
                         ({LP_WORK_WIDTH{1'b1}} >> LP_SUBNORMAL_SHIFT)))
                        r_fraction = {LP_WORK_WIDTH{1'b1}};
                    else
                        r_fraction =
                            r_stage1_magnitude << LP_SUBNORMAL_SHIFT;
                end else begin
                    r_shift = -LP_SUBNORMAL_SHIFT;
                    if (r_shift >= LP_WORK_WIDTH) begin
                        r_fraction = {LP_WORK_WIDTH{1'b0}};
                    end else begin
                        r_fraction = r_stage1_magnitude >> r_shift;
                        r_remainder = r_stage1_magnitude &
                                      ((LP_ONE << r_shift) - 1'b1);
                        r_half = LP_ONE << (r_shift - 1);
                        if ((r_remainder > r_half) ||
                            ((r_remainder == r_half) && r_fraction[0]))
                            r_fraction = r_fraction + 1'b1;
                    end
                end

                if (r_fraction >= (LP_ONE << P_FLOAT_FRAC_WIDTH)) begin
                    r_next_float[P_FLOAT_FRAC_WIDTH +: P_FLOAT_EXP_WIDTH] =
                        {{(P_FLOAT_EXP_WIDTH-1){1'b0}}, 1'b1};
                end else begin
                    r_next_float[P_FLOAT_FRAC_WIDTH-1:0] =
                        r_fraction[P_FLOAT_FRAC_WIDTH-1:0];
                end
            end else begin
                if (r_stage1_msb > P_FLOAT_FRAC_WIDTH) begin
                    r_shift = r_stage1_msb - P_FLOAT_FRAC_WIDTH;
                    r_significand = r_stage1_magnitude >> r_shift;
                    r_remainder = r_stage1_magnitude &
                                  ((LP_ONE << r_shift) - 1'b1);
                    r_half = LP_ONE << (r_shift - 1);
                    if ((r_remainder > r_half) ||
                        ((r_remainder == r_half) && r_significand[0]))
                        r_significand = r_significand + 1'b1;
                end else begin
                    r_significand = r_stage1_magnitude <<
                                    (P_FLOAT_FRAC_WIDTH-r_stage1_msb);
                end

                if (r_significand >=
                    (LP_ONE << (P_FLOAT_FRAC_WIDTH + 1))) begin
                    r_significand = r_significand >> 1;
                    r_unbiased = r_unbiased + 1;
                end

                r_exponent = r_unbiased + P_FLOAT_EXP_BIAS;
                if (r_exponent >= LP_EXP_MAX) begin
                    r_next_float[P_FLOAT_FRAC_WIDTH +: P_FLOAT_EXP_WIDTH] =
                        {P_FLOAT_EXP_WIDTH{1'b1}};
                end else begin
                    r_next_float[P_FLOAT_FRAC_WIDTH +: P_FLOAT_EXP_WIDTH] =
                        r_exponent[P_FLOAT_EXP_WIDTH-1:0];
                    r_next_float[P_FLOAT_FRAC_WIDTH-1:0] =
                        r_significand[P_FLOAT_FRAC_WIDTH-1:0];
                end
            end
        end
    end

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_stage1_valid <= 1'b0;
            r_stage1_sign <= 1'b0;
            r_stage1_magnitude <= {LP_WORK_WIDTH{1'b0}};
            r_stage1_msb <= -1;
            r_stage2_valid <= 1'b0;
            r_stage2_float <= {LP_FLOAT_WIDTH{1'b0}};
        end else begin
            if (w_stage2_ready) begin
                r_stage2_valid <= r_stage1_valid;
                if (r_stage1_valid)
                    r_stage2_float <= r_next_float;
            end

            if (s_ready) begin
                r_stage1_valid <= s_valid;
                if (s_valid) begin
                    r_stage1_sign <= s_fixed[P_FIXED_WIDTH-1];
                    r_stage1_magnitude <=
                        {{(LP_WORK_WIDTH-P_FIXED_WIDTH){1'b0}},
                         r_input_magnitude};
                    r_stage1_msb <= r_input_msb;
                end
            end
        end
    end

endmodule
