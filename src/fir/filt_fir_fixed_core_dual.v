`timescale 1ns/1ps

//dual-lane fixed FIR core: 2 samples per clock in, 2 results per clock out
//stream word = {x[2t+1], x[2t]}, result word = {y[2t-1], y[2t-2]}
//two symmetric-folded 41-lane engines share a pair of even/odd history
//shift chains; engine A (coeff slot i, taps i / 81-i) produces the even
//phase output, engine B the odd phase, one sample apart
module filt_fir_fixed_core_dual #(
    parameter   integer     P_TAPS                  =   82            ,
    parameter   integer     P_DATA_WIDTH            =   16            ,
    parameter   integer     P_COEFF_WIDTH           =   16            ,
    parameter   integer     P_OUTPUT_WIDTH          =   16            ,
    parameter   integer     P_DATA_FRAC_BITS        =   0             ,
    parameter   integer     P_COEFF_FRAC_BITS       =   0             ,
    parameter   integer     P_OUTPUT_FRAC_BITS      =   0
) (
    input   wire                                        iw_clk                          ,
    input   wire                                        iw_rst                          ,

    input   wire                                        s_axis_data_tvalid              ,
    output  wire                                        s_axis_data_tready              ,
    input   wire    [2*P_DATA_WIDTH-1:0]                s_axis_data_tdata               ,

    output  wire                                        m_axis_data_tvalid              ,
    input   wire                                        m_axis_data_tready              ,
    output  wire    [2*P_OUTPUT_WIDTH-1:0]              m_axis_data_tdata               ,

    input   wire                                        s_axis_reload_tvalid            ,
    output  wire                                        s_axis_reload_tready            ,
    input   wire    signed [ P_COEFF_WIDTH-1:0]         s_axis_reload_tdata             ,
    input   wire                                        s_axis_reload_tlast             ,

    input   wire                                        s_axis_config_tvalid            ,
    output  wire                                        s_axis_config_tready            ,
    input   wire           [31:0]                       s_axis_config_tdata             ,
    input   wire                                        s_axis_config_tlast             ,

    output  wire                                        event_s_reload_tlast_missing    ,
    output  wire                                        event_s_reload_tlast_unexpected ,
    output  wire                                        event_s_config_tlast_missing    ,
    output  wire                                        event_config_invalid
);

    localparam  integer     LP_UNIQUE_TAPS      =   (P_TAPS + 1) / 2;
    localparam  integer     LP_HIST_DEPTH       =   LP_UNIQUE_TAPS + 1;      //42 entries, index 0..41
    localparam  integer     LP_CASCADE_GROUP    =   4;                       //4/seg: shorter PCOUT->PCIN chain for high-freq data path
    localparam  integer     LP_CASCADE_SEGMENTS =   (LP_UNIQUE_TAPS + LP_CASCADE_GROUP - 1) / LP_CASCADE_GROUP;
    localparam  integer     LP_ACC_WIDTH        =   P_DATA_WIDTH + P_COEFF_WIDTH + $clog2(P_TAPS);
    localparam  integer     LP_CASCADE_WIDTH    =   (LP_ACC_WIDTH < 48) ? 48 : LP_ACC_WIDTH;
    localparam  integer     LP_OUTPUT_SHIFT     =   P_DATA_FRAC_BITS + P_COEFF_FRAC_BITS - P_OUTPUT_FRAC_BITS;
    localparam  integer     LP_RELOAD_IDX_WIDTH =   (LP_UNIQUE_TAPS > 1) ? $clog2(LP_UNIQUE_TAPS) : 1;

    //stream control: one word in (2 samples), one word out (2 results)
    reg                                 r_hold_valid;
    reg  [2*P_OUTPUT_WIDTH-1:0]         r_hold_data;
    reg                                 r_output_valid;
    reg  [2*P_OUTPUT_WIDTH-1:0]         r_output_data;

    wire signed [P_OUTPUT_WIDTH-1:0]    w_saturated_even;
    wire signed [P_OUTPUT_WIDTH-1:0]    w_saturated_odd;

    wire                                w_step;
    wire                                w_data_fire;
    wire                                w_issue;
    wire                                w_reload_fire;
    wire                                w_config_fire;
    wire                                w_commit;

    assign      w_step               =   !r_hold_valid || m_axis_data_tready;
    assign      s_axis_data_tready   =   !iw_rst && w_step && !s_axis_config_tvalid;
    assign      w_data_fire          =   s_axis_data_tvalid && s_axis_data_tready;
    assign      w_issue              =   !iw_rst && w_step && w_data_fire;
    assign      m_axis_data_tvalid   =   !iw_rst && (r_hold_valid || r_output_valid);
    assign      m_axis_data_tdata    =   r_hold_valid ? r_hold_data : r_output_data;

    //issue tag delay: data issued at "step" k appears at the round/saturate
    //input LP_OUT_DLY steps later and is captured on that same edge
    localparam  integer     LP_OUT_DLY = 6;
    reg  [LP_OUT_DLY-1:0]               r_issue_dly;

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_hold_valid <= 1'b0;
            r_hold_data <= 0;
            r_output_valid <= 1'b0;
            r_output_data <= 0;
            r_issue_dly <= 0;
        end else if (w_step) begin
            r_issue_dly <= {r_issue_dly[LP_OUT_DLY-2:0], w_issue};

            if (r_hold_valid) begin
                r_hold_valid <= r_output_valid;
                if (r_output_valid)
                    r_hold_data <= r_output_data;
            end else if (!m_axis_data_tready && r_output_valid) begin
                r_hold_valid <= 1'b1;
                r_hold_data <= r_output_data;
            end else begin
                r_hold_valid <= 1'b0;
            end

            r_output_valid <= r_issue_dly[LP_OUT_DLY-1];
            r_output_data <= {w_saturated_odd, w_saturated_even};
        end
    end

    //history: even chain holds x[2t-2j], odd chain x[2t+1-2j]
    reg signed [P_DATA_WIDTH-1:0] r_hist_e [0:LP_HIST_DEPTH-1];
    reg signed [P_DATA_WIDTH-1:0] r_hist_o [0:LP_HIST_DEPTH-1];

    integer hist_index;
    always @(posedge iw_clk) begin
        if (iw_rst) begin
            for (hist_index = 0; hist_index < LP_HIST_DEPTH; hist_index = hist_index + 1) begin
                r_hist_e[hist_index] <= 0;
                r_hist_o[hist_index] <= 0;
            end
        end else if (w_data_fire) begin
            r_hist_e[0] <= s_axis_data_tdata[P_DATA_WIDTH-1:0];
            r_hist_o[0] <= s_axis_data_tdata[2*P_DATA_WIDTH-1:P_DATA_WIDTH];
            for (hist_index = 1; hist_index < LP_HIST_DEPTH; hist_index = hist_index + 1) begin
                r_hist_e[hist_index] <= r_hist_e[hist_index-1];
                r_hist_o[hist_index] <= r_hist_o[hist_index-1];
            end
        end
    end

    //coefficient banks: reload writes the shadow bank, config commits it
    reg          [             0:0]     r_active_bank                   ;
    reg                                 r_active_valid                  ;
    reg                                 r_shadow_valid                  ;
    reg   [LP_RELOAD_IDX_WIDTH-1:0]     r_reload_index                  ;
    reg                                 r_reload_tlast_missing          ;
    reg                                 r_reload_tlast_unexpected       ;
    reg                                 r_config_tlast_missing          ;
    reg                                 r_config_invalid                ;

    reg signed [P_COEFF_WIDTH-1:0] r_coeff_0 [0:LP_UNIQUE_TAPS-1];
    reg signed [P_COEFF_WIDTH-1:0] r_coeff_1 [0:LP_UNIQUE_TAPS-1];

    integer coeff_index;

    assign      s_axis_reload_tready             =   !iw_rst && !r_shadow_valid;
    assign      s_axis_config_tready             =   !iw_rst && w_step;
    assign      w_reload_fire                    =   s_axis_reload_tvalid && s_axis_reload_tready;
    assign      w_config_fire                    =   s_axis_config_tvalid && s_axis_config_tready;
    assign      w_commit                         =   w_config_fire && r_shadow_valid && s_axis_config_tlast && (s_axis_config_tdata == 32'd0);
    assign      event_s_reload_tlast_missing     =   r_reload_tlast_missing;
    assign      event_s_reload_tlast_unexpected  =   r_reload_tlast_unexpected;
    assign      event_s_config_tlast_missing     =   r_config_tlast_missing;
    assign      event_config_invalid             =   r_config_invalid;

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_active_bank               <= 1'b0;
            r_active_valid              <= 1'b0;
            r_shadow_valid              <= 1'b0;
            r_reload_index              <= 0;
            r_reload_tlast_missing      <= 1'b0;
            r_reload_tlast_unexpected   <= 1'b0;
            r_config_tlast_missing      <= 1'b0;
            r_config_invalid            <= 1'b0;
        end else begin
            r_reload_tlast_missing      <= w_reload_fire && (r_reload_index == LP_UNIQUE_TAPS - 1) && !s_axis_reload_tlast;
            r_reload_tlast_unexpected   <= w_reload_fire && (r_reload_index != LP_UNIQUE_TAPS - 1) && s_axis_reload_tlast;
            r_config_tlast_missing      <= w_config_fire && !s_axis_config_tlast;
            r_config_invalid            <= w_config_fire && (!r_shadow_valid || !s_axis_config_tlast || s_axis_config_tdata != 32'd0);

            if (w_reload_fire) begin
                if (!r_active_bank)
                    r_coeff_1[r_reload_index] <= s_axis_reload_tdata;
                else
                    r_coeff_0[r_reload_index] <= s_axis_reload_tdata;

                if (s_axis_reload_tlast || r_reload_index == LP_UNIQUE_TAPS - 1) begin
                    r_reload_index <= 0;
                    r_shadow_valid <= s_axis_reload_tlast && (r_reload_index == LP_UNIQUE_TAPS - 1);
                end else begin
                    r_reload_index <= r_reload_index + 1'b1;
                end
            end

            if (w_commit) begin
                r_active_bank      <= !r_active_bank;
                r_active_valid     <= 1'b1;
                r_shadow_valid     <= 1'b0;
            end
        end
    end

    //engines: one madd chain per phase, both fed from the same history and
    //the same coefficient slot (the chip-level symmetry fold is preserved)
    wire signed [LP_CASCADE_WIDTH-1:0] w_cascade_a [0:LP_UNIQUE_TAPS];
    wire signed [LP_CASCADE_WIDTH-1:0] w_cascade_b [0:LP_UNIQUE_TAPS];
    wire        [LP_CASCADE_SEGMENTS*LP_ACC_WIDTH-1:0] w_segment_sums_a;
    wire        [LP_CASCADE_SEGMENTS*LP_ACC_WIDTH-1:0] w_segment_sums_b;
    assign w_cascade_a[0] = 0;
    assign w_cascade_b[0] = 0;

    genvar lane_index;

    generate
        for (lane_index = 0; lane_index < LP_UNIQUE_TAPS; lane_index = lane_index + 1) begin : g_lane

            localparam integer LP_SEGMENT_INDEX = lane_index / LP_CASCADE_GROUP;
            localparam integer LP_SEGMENT_FIRST = (lane_index % LP_CASCADE_GROUP) == 0;
            localparam integer LP_CASCADE_REG =
                ((lane_index % LP_CASCADE_GROUP) == LP_CASCADE_GROUP - 1) ||
                (lane_index == LP_UNIQUE_TAPS - 1);

            //tap distances from the phase origin: d = i and d = 81 - i
            //engine A produces y[2t-2] and reads  x[2t-2-d]:
            //   d even -> e[d/2], d odd -> o[(d+1)/2]
            //engine B produces y[2t-1] and reads  x[2t-1-d]:
            //   d even -> o[d/2], d odd -> e[(d-1)/2]
            localparam integer LP_A_L = lane_index;
            localparam integer LP_A_R = P_TAPS - 1 - lane_index;
            localparam integer LP_B_L = lane_index;
            localparam integer LP_B_R = P_TAPS - 1 - lane_index;

            wire signed [P_DATA_WIDTH-1:0] w_a_left  =
                (LP_A_L % 2 == 0) ? r_hist_e[LP_A_L/2] : r_hist_o[(LP_A_L+1)/2];
            wire signed [P_DATA_WIDTH-1:0] w_a_right =
                (LP_A_R % 2 == 0) ? r_hist_e[LP_A_R/2] : r_hist_o[(LP_A_R+1)/2];
            wire signed [P_DATA_WIDTH-1:0] w_b_left  =
                (LP_B_L % 2 == 0) ? r_hist_o[LP_B_L/2] : r_hist_e[(LP_B_L-1)/2];
            wire signed [P_DATA_WIDTH-1:0] w_b_right =
                (LP_B_R % 2 == 0) ? r_hist_o[LP_B_R/2] : r_hist_e[(LP_B_R-1)/2];

            wire signed [P_COEFF_WIDTH-1:0] w_coeff =
                (r_active_valid) ? (r_active_bank ? r_coeff_1[lane_index] : r_coeff_0[lane_index]) : 0;

            wire signed [LP_CASCADE_WIDTH-1:0] w_madd_cascade_a =
                LP_SEGMENT_FIRST ? {LP_CASCADE_WIDTH{1'b0}} : w_cascade_a[lane_index];
            wire signed [LP_CASCADE_WIDTH-1:0] w_madd_cascade_b =
                LP_SEGMENT_FIRST ? {LP_CASCADE_WIDTH{1'b0}} : w_cascade_b[lane_index];

            fir_madd #(
                .P_DATA_WIDTH(P_DATA_WIDTH),
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_ACC_WIDTH(LP_CASCADE_WIDTH),
                .P_FIRST(LP_SEGMENT_FIRST),
                .P_CASCADE_REG(LP_CASCADE_REG)
            ) u_madd_a (
                .iw_clk(iw_clk),
                .iw_rst(iw_rst),
                .iw_ce(w_step),
                .iw_left(w_a_left),
                .iw_right(w_a_right),
                .iw_coeff(w_coeff),
                .iw_cascade(w_madd_cascade_a),
                .ow_cascade(w_cascade_a[lane_index+1])
            );

            fir_madd #(
                .P_DATA_WIDTH(P_DATA_WIDTH),
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_ACC_WIDTH(LP_CASCADE_WIDTH),
                .P_FIRST(LP_SEGMENT_FIRST),
                .P_CASCADE_REG(LP_CASCADE_REG)
            ) u_madd_b (
                .iw_clk(iw_clk),
                .iw_rst(iw_rst),
                .iw_ce(w_step),
                .iw_left(w_b_left),
                .iw_right(w_b_right),
                .iw_coeff(w_coeff),
                .iw_cascade(w_madd_cascade_b),
                .ow_cascade(w_cascade_b[lane_index+1])
            );

            if (LP_CASCADE_REG) begin : g_segment_output
                assign w_segment_sums_a[LP_SEGMENT_INDEX*LP_ACC_WIDTH +: LP_ACC_WIDTH] =
                    w_cascade_a[lane_index+1][LP_ACC_WIDTH-1:0];
                assign w_segment_sums_b[LP_SEGMENT_INDEX*LP_ACC_WIDTH +: LP_ACC_WIDTH] =
                    w_cascade_b[lane_index+1][LP_ACC_WIDTH-1:0];
            end
        end
    endgenerate

    wire signed [LP_ACC_WIDTH-1:0] w_phase_sum_a;
    wire signed [LP_ACC_WIDTH-1:0] w_phase_sum_b;

    fir_sum_tree #(
        .P_WIDTH(LP_ACC_WIDTH),
        .P_INPUTS(LP_CASCADE_SEGMENTS)
    ) u_segment_sum_a (
        .iw_data(w_segment_sums_a),
        .ow_sum(w_phase_sum_a)
    );

    fir_sum_tree #(
        .P_WIDTH(LP_ACC_WIDTH),
        .P_INPUTS(LP_CASCADE_SEGMENTS)
    ) u_segment_sum_b (
        .iw_data(w_segment_sums_b),
        .ow_sum(w_phase_sum_b)
    );

    wire signed [LP_CASCADE_WIDTH-1:0] w_phase_sum_ext_a =
        {{(LP_CASCADE_WIDTH-LP_ACC_WIDTH){w_phase_sum_a[LP_ACC_WIDTH-1]}}, w_phase_sum_a};
    wire signed [LP_CASCADE_WIDTH-1:0] w_phase_sum_ext_b =
        {{(LP_CASCADE_WIDTH-LP_ACC_WIDTH){w_phase_sum_b[LP_ACC_WIDTH-1]}}, w_phase_sum_b};

    //single register stage replacing the multi-phase accumulator
    reg signed [LP_CASCADE_WIDTH-1:0] r_accum_a;
    reg signed [LP_CASCADE_WIDTH-1:0] r_accum_b;

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_accum_a <= 0;
            r_accum_b <= 0;
        end else if (w_step) begin
            r_accum_a <= w_phase_sum_ext_a;
            r_accum_b <= w_phase_sum_ext_b;
        end
    end

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_even (
        .iw_din(r_accum_a),
        .ow_dout(w_saturated_even)
    );

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_odd (
        .iw_din(r_accum_b),
        .ow_dout(w_saturated_odd)
    );

endmodule
