`timescale 1ns/1ps

module filt_fir #(
    parameter   integer     P_NUMERIC_MODE          =   0,
    parameter   integer     P_SAMPLES_PER_CLK       =   1,
    parameter   integer     P_TAPS                  =   82,
    parameter   integer     P_DATA_WIDTH            =   16,
    parameter   integer     P_COEFF_WIDTH           =   16,
    parameter   integer     P_OUTPUT_WIDTH          =   16,
    parameter   integer     P_DATA_FRAC_BITS        =   0,
    parameter   integer     P_COEFF_FRAC_BITS       =   0,
    parameter   integer     P_OUTPUT_FRAC_BITS      =   0,
    parameter   integer     P_FLOAT_EXP_WIDTH       =   8,
    parameter   integer     P_FLOAT_FRAC_WIDTH      =   23,
    parameter   integer     P_FLOAT_EXP_BIAS        =   (1 << (P_FLOAT_EXP_WIDTH - 1)) - 1,
    parameter   integer     P_CLOCK_FREQUENCY_HZ    =   200_000_000,
    parameter   integer     P_INPUT_SAMPLE_RATE_HZ  =   50_000_000
)(
    input  wire iw_clk,
    input  wire iw_rst,
    input  wire iw_hist_clr,

    input  wire s_axis_data_tvalid,
    output wire s_axis_data_tready,
    input  wire [(P_NUMERIC_MODE ?
                 (1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH) : P_DATA_WIDTH*P_SAMPLES_PER_CLK)-1:0]
                 s_axis_data_tdata,

    output wire m_axis_data_tvalid,
    input  wire m_axis_data_tready,
    output wire [(P_NUMERIC_MODE ?
                 (1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH) : P_OUTPUT_WIDTH*P_SAMPLES_PER_CLK)-1:0]
                 m_axis_data_tdata,

    input  wire s_axis_reload_tvalid,
    output wire s_axis_reload_tready,
    input  wire [(P_NUMERIC_MODE ?
                 (1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH) : P_COEFF_WIDTH)-1:0]
                 s_axis_reload_tdata,
    input  wire s_axis_reload_tlast,

    input  wire s_axis_config_tvalid,
    output wire s_axis_config_tready,
    input  wire [31:0] s_axis_config_tdata,
    input  wire s_axis_config_tlast,

    output wire event_s_reload_tlast_missing,
    output wire event_s_reload_tlast_unexpected,
    output wire event_s_config_tlast_missing,
    output wire event_config_invalid,
    output wire data_convert_overflow,
    output wire coeff_convert_overflow,
    output wire data_convert_invalid,
    output wire coeff_convert_invalid
);
    localparam integer LP_FLOAT_WIDTH =
        1 + P_FLOAT_EXP_WIDTH + P_FLOAT_FRAC_WIDTH;
    localparam integer LP_UNIQUE_TAPS = (P_TAPS + 1) / 2;
    localparam integer LP_DUAL = (P_SAMPLES_PER_CLK == 2) && (P_NUMERIC_MODE == 0);
    localparam integer LP_QUAD = (P_SAMPLES_PER_CLK == 4) && (P_NUMERIC_MODE == 0);

    wire signed [P_DATA_WIDTH*P_SAMPLES_PER_CLK-1:0] w_core_data;
    wire signed [P_COEFF_WIDTH-1:0] w_core_reload_data;
    wire signed [P_OUTPUT_WIDTH*P_SAMPLES_PER_CLK-1:0] w_core_output_data;
    wire w_core_data_valid;
    wire w_core_data_ready;
    wire w_core_output_valid;
    wire w_core_output_ready;
    wire w_core_reload_valid;
    wire w_core_reload_ready;
    wire w_core_reload_last;
    wire w_core_config_valid;
    wire w_core_config_ready;
    wire w_core_event_reload_missing;
    wire w_core_event_reload_unexpected;
    wire w_core_event_config_missing;
    wire w_core_event_config_invalid;

    generate
        if (!P_NUMERIC_MODE) begin : g_fixed_mode
            assign w_core_data = s_axis_data_tdata;
            assign w_core_data_valid = s_axis_data_tvalid;
            assign s_axis_data_tready = w_core_data_ready;
            assign w_core_reload_data = s_axis_reload_tdata;
            assign w_core_reload_valid = s_axis_reload_tvalid;
            assign w_core_reload_last = s_axis_reload_tlast;
            assign s_axis_reload_tready = w_core_reload_ready;
            assign w_core_config_valid = s_axis_config_tvalid;
            assign s_axis_config_tready = w_core_config_ready;
            assign w_core_output_ready = m_axis_data_tready;
            assign m_axis_data_tvalid = w_core_output_valid;
            assign m_axis_data_tdata = w_core_output_data;
            assign event_s_reload_tlast_missing = w_core_event_reload_missing;
            assign event_s_reload_tlast_unexpected = w_core_event_reload_unexpected;
            assign event_s_config_tlast_missing = w_core_event_config_missing;
            assign event_config_invalid = w_core_event_config_invalid;
            assign data_convert_overflow = 1'b0;
            assign coeff_convert_overflow = 1'b0;
            assign data_convert_invalid = 1'b0;
            assign coeff_convert_invalid = 1'b0;
        end else begin : g_float_mode
            wire w_data_source_ready;
            wire w_data_convert_valid;
            wire w_data_convert_ready;
            wire signed [P_DATA_WIDTH-1:0] w_data_fixed;
            wire w_data_overflow;
            wire w_data_invalid;

            wire w_coeff_source_ready;
            wire w_coeff_convert_valid;
            wire w_coeff_convert_ready;
            wire signed [P_COEFF_WIDTH-1:0] w_coeff_fixed;
            wire w_coeff_last;
            wire w_coeff_overflow;
            wire w_coeff_invalid;
            wire w_coeff_fire;
            reg r_coeff_bank_complete;
            reg r_coeff_error_pulse;
            integer r_coeff_count;

            float_to_fixed_pipeline #(
                .P_FLOAT_EXP_WIDTH(P_FLOAT_EXP_WIDTH),
                .P_FLOAT_FRAC_WIDTH(P_FLOAT_FRAC_WIDTH),
                .P_FLOAT_EXP_BIAS(P_FLOAT_EXP_BIAS),
                .P_FIXED_WIDTH(P_DATA_WIDTH),
                .P_FIXED_FRAC_BITS(P_DATA_FRAC_BITS)
            ) u_data_convert (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .s_valid(s_axis_data_tvalid), .s_ready(w_data_source_ready),
                .s_float(s_axis_data_tdata), .s_last(1'b0),
                .m_valid(w_data_convert_valid), .m_ready(w_data_convert_ready),
                .m_fixed(w_data_fixed), .m_last(),
                .m_overflow(w_data_overflow), .m_invalid(w_data_invalid)
            );

            assign s_axis_data_tready = w_data_source_ready;
            assign w_data_convert_ready = w_core_data_ready;
            assign w_core_data_valid = w_data_convert_valid;
            assign w_core_data = w_data_fixed;

            float_to_fixed_pipeline #(
                .P_FLOAT_EXP_WIDTH(P_FLOAT_EXP_WIDTH),
                .P_FLOAT_FRAC_WIDTH(P_FLOAT_FRAC_WIDTH),
                .P_FLOAT_EXP_BIAS(P_FLOAT_EXP_BIAS),
                .P_FIXED_WIDTH(P_COEFF_WIDTH),
                .P_FIXED_FRAC_BITS(P_COEFF_FRAC_BITS)
            ) u_coeff_convert (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .s_valid(s_axis_reload_tvalid), .s_ready(w_coeff_source_ready),
                .s_float(s_axis_reload_tdata), .s_last(s_axis_reload_tlast),
                .m_valid(w_coeff_convert_valid), .m_ready(w_coeff_convert_ready),
                .m_fixed(w_coeff_fixed), .m_last(w_coeff_last),
                .m_overflow(w_coeff_overflow), .m_invalid(w_coeff_invalid)
            );

            assign w_coeff_convert_ready = w_core_reload_ready;
            assign w_coeff_fire = w_coeff_convert_valid && w_coeff_convert_ready;
            assign s_axis_reload_tready = w_coeff_source_ready;
            assign w_core_reload_valid = w_coeff_convert_valid;
            assign w_core_reload_data = w_coeff_fixed;
            assign w_core_reload_last = w_coeff_last;

            always @(posedge iw_clk) begin
                if (iw_rst) begin
                    r_coeff_bank_complete <= 1'b0;
                    r_coeff_error_pulse <= 1'b0;
                    r_coeff_count <= 0;
                end else begin
                    r_coeff_error_pulse <= 1'b0;
                    if (w_coeff_fire) begin
                        if (w_coeff_last &&
                            (r_coeff_count == LP_UNIQUE_TAPS - 1)) begin
                            r_coeff_bank_complete <= 1'b1;
                            r_coeff_count <= 0;
                        end else if (w_coeff_last ||
                                     (r_coeff_count == LP_UNIQUE_TAPS - 1)) begin
                            r_coeff_bank_complete <= 1'b0;
                            r_coeff_error_pulse <= 1'b1;
                            r_coeff_count <= 0;
                        end else begin
                            r_coeff_bank_complete <= 1'b0;
                            r_coeff_count <= r_coeff_count + 1;
                        end
                    end
                    if (s_axis_config_tvalid && s_axis_config_tready)
                        r_coeff_bank_complete <= 1'b0;
                end
            end

            assign w_core_config_valid =
                s_axis_config_tvalid && r_coeff_bank_complete;
            assign s_axis_config_tready =
                r_coeff_bank_complete && w_core_config_ready;

            fixed_to_float_pipeline #(
                .P_FLOAT_EXP_WIDTH(P_FLOAT_EXP_WIDTH),
                .P_FLOAT_FRAC_WIDTH(P_FLOAT_FRAC_WIDTH),
                .P_FLOAT_EXP_BIAS(P_FLOAT_EXP_BIAS),
                .P_FIXED_WIDTH(P_OUTPUT_WIDTH),
                .P_FIXED_FRAC_BITS(P_OUTPUT_FRAC_BITS)
            ) u_output_convert (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .s_valid(w_core_output_valid), .s_ready(w_core_output_ready),
                .s_fixed(w_core_output_data),
                .m_valid(m_axis_data_tvalid), .m_ready(m_axis_data_tready),
                .m_float(m_axis_data_tdata)
            );

            assign event_s_reload_tlast_missing = w_core_event_reload_missing;
            assign event_s_reload_tlast_unexpected = w_core_event_reload_unexpected;
            assign event_s_config_tlast_missing = w_core_event_config_missing;
            assign event_config_invalid =
                w_core_event_config_invalid || r_coeff_error_pulse;
            assign data_convert_overflow = w_data_convert_valid && w_data_overflow;
            assign coeff_convert_overflow = w_coeff_convert_valid && w_coeff_overflow;
            assign data_convert_invalid = w_data_convert_valid && w_data_invalid;
            assign coeff_convert_invalid = w_coeff_convert_valid && w_coeff_invalid;
        end
    endgenerate

    generate
        if (LP_QUAD) begin : g_core_quad
            //note: quad core requires fixed-point mode (LP_QUAD already encodes P_NUMERIC_MODE == 0)
            filt_fir_fixed_core_quad #(
                .P_TAPS(P_TAPS),
                .P_DATA_WIDTH(P_DATA_WIDTH),
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_OUTPUT_WIDTH(P_OUTPUT_WIDTH),
                .P_DATA_FRAC_BITS(P_DATA_FRAC_BITS),
                .P_COEFF_FRAC_BITS(P_COEFF_FRAC_BITS),
                .P_OUTPUT_FRAC_BITS(P_OUTPUT_FRAC_BITS)
            ) u_fixed_core (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .iw_hist_clr(iw_hist_clr),
                .s_axis_data_tvalid(w_core_data_valid),
                .s_axis_data_tready(w_core_data_ready),
                .s_axis_data_tdata(w_core_data),
                .m_axis_data_tvalid(w_core_output_valid),
                .m_axis_data_tready(w_core_output_ready),
                .m_axis_data_tdata(w_core_output_data),
                .s_axis_reload_tvalid(w_core_reload_valid),
                .s_axis_reload_tready(w_core_reload_ready),
                .s_axis_reload_tdata(w_core_reload_data),
                .s_axis_reload_tlast(w_core_reload_last),
                .s_axis_config_tvalid(w_core_config_valid),
                .s_axis_config_tready(w_core_config_ready),
                .s_axis_config_tdata(s_axis_config_tdata),
                .s_axis_config_tlast(s_axis_config_tlast),
                .event_s_reload_tlast_missing(w_core_event_reload_missing),
                .event_s_reload_tlast_unexpected(w_core_event_reload_unexpected),
                .event_s_config_tlast_missing(w_core_event_config_missing),
                .event_config_invalid(w_core_event_config_invalid)
            );
        end else if (LP_DUAL) begin : g_core_dual
            filt_fir_fixed_core_dual #(
                .P_TAPS(P_TAPS),
                .P_DATA_WIDTH(P_DATA_WIDTH),
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_OUTPUT_WIDTH(P_OUTPUT_WIDTH),
                .P_DATA_FRAC_BITS(P_DATA_FRAC_BITS),
                .P_COEFF_FRAC_BITS(P_COEFF_FRAC_BITS),
                .P_OUTPUT_FRAC_BITS(P_OUTPUT_FRAC_BITS)
            ) u_fixed_core (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .s_axis_data_tvalid(w_core_data_valid),
                .s_axis_data_tready(w_core_data_ready),
                .s_axis_data_tdata(w_core_data),
                .m_axis_data_tvalid(w_core_output_valid),
                .m_axis_data_tready(w_core_output_ready),
                .m_axis_data_tdata(w_core_output_data),
                .s_axis_reload_tvalid(w_core_reload_valid),
                .s_axis_reload_tready(w_core_reload_ready),
                .s_axis_reload_tdata(w_core_reload_data),
                .s_axis_reload_tlast(w_core_reload_last),
                .s_axis_config_tvalid(w_core_config_valid),
                .s_axis_config_tready(w_core_config_ready),
                .s_axis_config_tdata(s_axis_config_tdata),
                .s_axis_config_tlast(s_axis_config_tlast),
                .event_s_reload_tlast_missing(w_core_event_reload_missing),
                .event_s_reload_tlast_unexpected(w_core_event_reload_unexpected),
                .event_s_config_tlast_missing(w_core_event_config_missing),
                .event_config_invalid(w_core_event_config_invalid)
            );
        end else begin : g_core_single
            filt_fir_fixed_core #(
                .P_TAPS(P_TAPS),
                .P_DATA_WIDTH(P_DATA_WIDTH),
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_OUTPUT_WIDTH(P_OUTPUT_WIDTH),
                .P_DATA_FRAC_BITS(P_DATA_FRAC_BITS),
                .P_COEFF_FRAC_BITS(P_COEFF_FRAC_BITS),
                .P_OUTPUT_FRAC_BITS(P_OUTPUT_FRAC_BITS),
                .P_CLOCK_FREQUENCY_HZ(P_CLOCK_FREQUENCY_HZ),
                .P_INPUT_SAMPLE_RATE_HZ(P_INPUT_SAMPLE_RATE_HZ)
            ) u_fixed_core (
                .iw_clk(iw_clk), .iw_rst(iw_rst),
                .s_axis_data_tvalid(w_core_data_valid),
                .s_axis_data_tready(w_core_data_ready),
                .s_axis_data_tdata(w_core_data[P_DATA_WIDTH-1:0]),
                .m_axis_data_tvalid(w_core_output_valid),
                .m_axis_data_tready(w_core_output_ready),
                .m_axis_data_tdata(w_core_output_data[P_OUTPUT_WIDTH-1:0]),
                .s_axis_reload_tvalid(w_core_reload_valid),
                .s_axis_reload_tready(w_core_reload_ready),
                .s_axis_reload_tdata(w_core_reload_data),
                .s_axis_reload_tlast(w_core_reload_last),
                .s_axis_config_tvalid(w_core_config_valid),
                .s_axis_config_tready(w_core_config_ready),
                .s_axis_config_tdata(s_axis_config_tdata),
                .s_axis_config_tlast(s_axis_config_tlast),
                .event_s_reload_tlast_missing(w_core_event_reload_missing),
                .event_s_reload_tlast_unexpected(w_core_event_reload_unexpected),
                .event_s_config_tlast_missing(w_core_event_config_missing),
                .event_config_invalid(w_core_event_config_invalid)
            );
        end
    endgenerate
endmodule
