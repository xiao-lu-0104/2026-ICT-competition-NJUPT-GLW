`timescale 1ns/1ps

//quad-lane fixed FIR core: 4 samples per clock in, 4 results per clock out
//stream word = {x[4t+3], x[4t+2], x[4t+1], x[4t]}, result word = {y[4t+3], y[4t+2], y[4t+1], y[4t]}
//(zero tail: the four results computed at issue step t are y[4t..4t+3])
//four symmetric-folded 41-lane engines share four mod-4 history chains;
//engine r computes y[4p+r] at issue step p
//read mapping (constant-folded in the generate): for distance d from engine r,
//  chain c = (r - d) mod 4, slot j = (d - r + c) / 4   (history entry = x[4p + c - 4j])
module filt_fir_fixed_core_quad #(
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
    input   wire                                        iw_hist_clr                     ,

    input   wire                                        s_axis_data_tvalid              ,
    output  wire                                        s_axis_data_tready              ,
    input   wire    [4*P_DATA_WIDTH-1:0]                s_axis_data_tdata               ,

    output  wire                                        m_axis_data_tvalid              ,
    input   wire                                        m_axis_data_tready              ,
    output  wire    [4*P_OUTPUT_WIDTH-1:0]              m_axis_data_tdata               ,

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

    localparam  integer     LP_K               =   4;                       //lanes (output phases) per clock
    localparam  integer     LP_UNIQUE_TAPS     =   (P_TAPS + 1) / 2;
    localparam  integer     LP_HIST_DEPTH      =   (P_TAPS + LP_K - 2) / LP_K + 1;   //22 entries, index 0..21
    localparam  integer     LP_CASCADE_GROUP   =   4;                       //4/seg: shorter PCOUT->PCIN chain for high-freq data path
    localparam  integer     LP_CASCADE_SEGMENTS=   (LP_UNIQUE_TAPS + LP_CASCADE_GROUP - 1) / LP_CASCADE_GROUP;
    localparam  integer     LP_ACC_WIDTH       =   P_DATA_WIDTH + P_COEFF_WIDTH + $clog2(P_TAPS);
    localparam  integer     LP_CASCADE_WIDTH   =   (LP_ACC_WIDTH < 48) ? 48 : LP_ACC_WIDTH;
    localparam  integer     LP_OUTPUT_SHIFT    =   P_DATA_FRAC_BITS + P_COEFF_FRAC_BITS - P_OUTPUT_FRAC_BITS;
    localparam  integer     LP_RELOAD_IDX_WIDTH=   (P_TAPS > 1) ? $clog2(P_TAPS) : 1;
    // Config 0: 41 symmetric pairs, four samples each clock.
    // Config 1: 82 independent taps, two partial sums per four-sample group.
    // Both modes use the same 164 multiply lanes; quantize only the full sum.
    reg r_general;
    reg r_second_phase;
    reg r_issue_tail;
    reg r_issue_tail2;

    //stream control: one word in (4 samples), one word out (4 results)
    reg  [4*P_OUTPUT_WIDTH-1:0]         r_hold_data;
    reg                                 r_hold_valid;
    reg                                 r_output_valid;
    reg  [4*P_OUTPUT_WIDTH-1:0]         r_output_data;

    wire signed [P_OUTPUT_WIDTH-1:0]    w_sat0;
    wire signed [P_OUTPUT_WIDTH-1:0]    w_sat1;
    wire signed [P_OUTPUT_WIDTH-1:0]    w_sat2;
    wire signed [P_OUTPUT_WIDTH-1:0]    w_sat3;

    wire                                w_step;
    wire                                w_data_fire;
    wire                                w_issue;
    wire                                w_reload_fire;
    wire                                w_config_fire;
    wire                                w_commit;

    //P04: iw_hist_clr clears sample history and the output/pipeline registers
    //while KEEPING the committed coefficient bank (active bank/valid survive).
    //iw_rst remains the full reset and still clears the coefficient state.
    //(=== keeps direct core instantiations that leave the port unconnected sane)
    wire                                w_pipe_rst;
    assign      w_pipe_rst           =   iw_rst | (iw_hist_clr === 1'b1);

    assign      w_step               =   !r_hold_valid || m_axis_data_tready;
    assign      s_axis_data_tready   =   !w_pipe_rst && w_step && !s_axis_config_tvalid &&
                                        !(r_general && r_second_phase);
    assign      w_data_fire          =   s_axis_data_tvalid && s_axis_data_tready;
    assign      w_issue              =   !w_pipe_rst && w_step && w_data_fire;
    assign      m_axis_data_tvalid   =   !w_pipe_rst && (r_hold_valid || r_output_valid);
    assign      m_axis_data_tdata    =   r_hold_valid ? r_hold_data : r_output_data;

    //issue tag delay: data issued at "step" k appears at the round/saturate
    //input LP_OUT_DLY steps later and is captured on that same edge
    //(7 = 6 baseline + 1 for the matched pre/post register pair)
    localparam  integer     LP_OUT_DLY = 7;
    reg  [LP_OUT_DLY-1:0]               r_issue_dly;

    always @(posedge iw_clk) begin
        if (w_pipe_rst) begin
            r_hold_valid <= 1'b0;
            r_hold_data <= 0;
            r_output_valid <= 1'b0;
            r_output_data <= 0;
            r_issue_dly <= 0;
            r_second_phase <= 1'b0;
            r_issue_tail <= 1'b0;
            r_issue_tail2 <= 1'b0;
        end else if (w_step) begin
            r_issue_dly <= {r_issue_dly[LP_OUT_DLY-2:0], w_issue};
            r_issue_tail <= r_issue_dly[LP_OUT_DLY-1];
            r_issue_tail2 <= r_issue_tail;
            r_second_phase <= r_general && w_data_fire;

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

            r_output_valid <= r_general ? r_issue_tail2 : r_issue_dly[LP_OUT_DLY-1];
            r_output_data <= {w_sat3, w_sat2, w_sat1, w_sat0};
        end
    end

    //history: chain c holds x[4t + c - 4j] after the posedge of issue step t
    reg signed [P_DATA_WIDTH-1:0] r_hist_0 [0:LP_HIST_DEPTH-1];
    reg signed [P_DATA_WIDTH-1:0] r_hist_1 [0:LP_HIST_DEPTH-1];
    reg signed [P_DATA_WIDTH-1:0] r_hist_2 [0:LP_HIST_DEPTH-1];
    reg signed [P_DATA_WIDTH-1:0] r_hist_3 [0:LP_HIST_DEPTH-1];

    integer hist_index;
    always @(posedge iw_clk) begin
        if (w_pipe_rst) begin
            for (hist_index = 0; hist_index < LP_HIST_DEPTH; hist_index = hist_index + 1) begin
                r_hist_0[hist_index] <= 0;
                r_hist_1[hist_index] <= 0;
                r_hist_2[hist_index] <= 0;
                r_hist_3[hist_index] <= 0;
            end
        end else if (w_data_fire) begin
            r_hist_0[0] <= s_axis_data_tdata[1*P_DATA_WIDTH-1:0*P_DATA_WIDTH];
            r_hist_1[0] <= s_axis_data_tdata[2*P_DATA_WIDTH-1:1*P_DATA_WIDTH];
            r_hist_2[0] <= s_axis_data_tdata[3*P_DATA_WIDTH-1:2*P_DATA_WIDTH];
            r_hist_3[0] <= s_axis_data_tdata[4*P_DATA_WIDTH-1:3*P_DATA_WIDTH];
            for (hist_index = 1; hist_index < LP_HIST_DEPTH; hist_index = hist_index + 1) begin
                r_hist_0[hist_index] <= r_hist_0[hist_index-1];
                r_hist_1[hist_index] <= r_hist_1[hist_index-1];
                r_hist_2[hist_index] <= r_hist_2[hist_index-1];
                r_hist_3[hist_index] <= r_hist_3[hist_index-1];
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
    reg                                 r_shadow_general;

    reg signed [P_COEFF_WIDTH-1:0] r_coeff_0 [0:P_TAPS-1];
    reg signed [P_COEFF_WIDTH-1:0] r_coeff_1 [0:P_TAPS-1];

    integer coeff_index;

    assign      s_axis_reload_tready             =   !iw_rst && !r_shadow_valid;
    assign      s_axis_config_tready             =   !iw_rst && w_step;
    assign      w_reload_fire                    =   s_axis_reload_tvalid && s_axis_reload_tready;
    assign      w_config_fire                    =   s_axis_config_tvalid && s_axis_config_tready;
    wire w_config_mode_ok = (s_axis_config_tdata == {31'd0, r_shadow_general});
    assign      w_commit                         =   w_config_fire && r_shadow_valid && s_axis_config_tlast && w_config_mode_ok;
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
            r_shadow_general            <= 1'b0;
            r_general                   <= 1'b0;
        end else begin
            r_reload_tlast_missing      <= w_reload_fire && (r_reload_index == P_TAPS - 1) && !s_axis_reload_tlast;
            r_reload_tlast_unexpected   <= w_reload_fire &&
                (r_reload_index != LP_UNIQUE_TAPS - 1) &&
                (r_reload_index != P_TAPS - 1) && s_axis_reload_tlast;
            r_config_tlast_missing      <= w_config_fire && !s_axis_config_tlast;
            r_config_invalid            <= w_config_fire && (!r_shadow_valid || !s_axis_config_tlast || !w_config_mode_ok);

            if (w_reload_fire) begin
                if (!r_active_bank)
                    r_coeff_1[r_reload_index] <= s_axis_reload_tdata;
                else
                    r_coeff_0[r_reload_index] <= s_axis_reload_tdata;

                if (s_axis_reload_tlast || r_reload_index == P_TAPS - 1) begin
                    r_reload_index <= 0;
                    r_shadow_valid <= s_axis_reload_tlast &&
                        ((r_reload_index == LP_UNIQUE_TAPS - 1) || (r_reload_index == P_TAPS - 1));
                    r_shadow_general <= (r_reload_index == P_TAPS - 1);
                end else begin
                    r_reload_index <= r_reload_index + 1'b1;
                end
            end

            if (w_commit) begin
                r_active_bank      <= !r_active_bank;
                r_active_valid     <= 1'b1;
                r_shadow_valid     <= 1'b0;
                r_general          <= r_shadow_general;
            end
        end
    end

    //engines: one madd chain per output phase, all fed from the same history
    //and the same coefficient slot (the chip-level symmetry fold is preserved)
    localparam  integer LP_ENGINES     = LP_K;
    localparam  integer LP_CASC_STRIDE = LP_UNIQUE_TAPS + 1;     //42 entries per engine

    wire signed [LP_CASCADE_WIDTH-1:0] w_cascade [0:LP_ENGINES*LP_CASC_STRIDE-1];
    wire        [LP_CASCADE_SEGMENTS*LP_ACC_WIDTH-1:0] w_segsum [0:LP_ENGINES-1];

    genvar engine_index;
    genvar lane_index;

    generate
        for (engine_index = 0; engine_index < LP_ENGINES; engine_index = engine_index + 1) begin : g_engine

            assign w_cascade[engine_index*LP_CASC_STRIDE] = 0;

            for (lane_index = 0; lane_index < LP_UNIQUE_TAPS; lane_index = lane_index + 1) begin : g_lane

                localparam integer LP_SEGMENT_INDEX = lane_index / LP_CASCADE_GROUP;
                localparam integer LP_SEGMENT_FIRST = (lane_index % LP_CASCADE_GROUP) == 0;
                localparam integer LP_CASCADE_REG =
                    ((lane_index % LP_CASCADE_GROUP) == LP_CASCADE_GROUP - 1) ||
                    (lane_index == LP_UNIQUE_TAPS - 1);

                //distances from the engine phase: d = i and d = P_TAPS-1-i
                //read mapping: chain c = (r - d) mod 4, slot j = (d - r + c) / 4
                localparam integer LP_D_L = lane_index;
                localparam integer LP_D_R = P_TAPS - 1 - lane_index;

                localparam integer LP_CL = (engine_index - LP_D_L) % LP_K < 0 ?
                                           (engine_index - LP_D_L) % LP_K + LP_K :
                                           (engine_index - LP_D_L) % LP_K;
                localparam integer LP_JL = (LP_D_L - engine_index + LP_CL) / LP_K;

                localparam integer LP_CR = (engine_index - LP_D_R) % LP_K < 0 ?
                                           (engine_index - LP_D_R) % LP_K + LP_K :
                                           (engine_index - LP_D_R) % LP_K;
                localparam integer LP_JR = (LP_D_R - engine_index + LP_CR) / LP_K;

                wire signed [P_DATA_WIDTH-1:0] w_left =
                    (LP_CL == 0) ? r_hist_0[LP_JL] :
                    (LP_CL == 1) ? r_hist_1[LP_JL] :
                    (LP_CL == 2) ? r_hist_2[LP_JL] : r_hist_3[LP_JL];

                wire signed [P_DATA_WIDTH-1:0] w_right =
                    (LP_CR == 0) ? r_hist_0[LP_JR] :
                    (LP_CR == 1) ? r_hist_1[LP_JR] :
                    (LP_CR == 2) ? r_hist_2[LP_JR] : r_hist_3[LP_JR];

                wire signed [P_COEFF_WIDTH-1:0] w_coeff_left =
                    r_active_bank ? r_coeff_1[lane_index] : r_coeff_0[lane_index];
                wire signed [P_COEFF_WIDTH-1:0] w_coeff_right =
                    r_active_bank ? r_coeff_1[P_TAPS-1-lane_index] : r_coeff_0[P_TAPS-1-lane_index];
                // History shifts at input acceptance. The following edge
                // issues taps 0..40; the next edge issues taps 81..41.
                wire signed [P_DATA_WIDTH-1:0] w_mul_left =
                    (r_general && !r_second_phase) ? w_right : w_left;
                wire signed [P_DATA_WIDTH-1:0] w_mul_right = r_general ? 0 : w_right;
                wire signed [P_COEFF_WIDTH-1:0] w_coeff = !r_active_valid ? 0 :
                    ((r_general && !r_second_phase) ? w_coeff_right : w_coeff_left);

                wire signed [LP_CASCADE_WIDTH-1:0] w_madd_cascade =
                    LP_SEGMENT_FIRST ? {LP_CASCADE_WIDTH{1'b0}} : w_cascade[engine_index*LP_CASC_STRIDE + lane_index];

                fir_madd #(
                    .P_DATA_WIDTH(P_DATA_WIDTH),
                    .P_COEFF_WIDTH(P_COEFF_WIDTH),
                    .P_ACC_WIDTH(LP_CASCADE_WIDTH),
                    .P_FIRST(LP_SEGMENT_FIRST),
                    .P_CASCADE_REG(LP_CASCADE_REG)
                ) u_madd (
                    .iw_clk(iw_clk),
                    .iw_rst(w_pipe_rst),
                    .iw_ce(w_step),
                    .iw_left(w_mul_left),
                    .iw_right(w_mul_right),
                    .iw_coeff(w_coeff),
                    .iw_cascade(w_madd_cascade),
                    .ow_cascade(w_cascade[engine_index*LP_CASC_STRIDE + lane_index + 1])
                );

                if (LP_CASCADE_REG) begin : g_segment_output
                    assign w_segsum[engine_index][LP_SEGMENT_INDEX*LP_ACC_WIDTH +: LP_ACC_WIDTH] =
                        w_cascade[engine_index*LP_CASC_STRIDE + lane_index + 1][LP_ACC_WIDTH-1:0];
                end
            end
        end
    endgenerate

    //two-level segment summation: the two halves must be captured on the
    //SAME edge, otherwise the post tree adds "previous wave" pre-sum to
    //"current wave" direct segments.  That skew is invisible when the feed
    //stalls (the history chain repeats) but corrupts back-to-back streaming.
    localparam  integer LP_PRE_TREE_INPUTS  = 6;                            //first 6 segments -> pre tree
    localparam  integer LP_POST_TREE_RAW    = LP_CASCADE_SEGMENTS - LP_PRE_TREE_INPUTS;  //remaining segments

    wire signed [LP_ACC_WIDTH-1:0] w_pre_sum_raw  [0:LP_ENGINES-1];
    wire signed [LP_ACC_WIDTH-1:0] w_post_sum_raw [0:LP_ENGINES-1];
    reg  signed [LP_ACC_WIDTH-1:0] r_pre_sum      [0:LP_ENGINES-1];
    reg  signed [LP_ACC_WIDTH-1:0] r_post_sum     [0:LP_ENGINES-1];
    wire signed [LP_ACC_WIDTH-1:0] w_phase_sum    [0:LP_ENGINES-1];

    genvar sum_index;
    generate
        for (sum_index = 0; sum_index < LP_ENGINES; sum_index = sum_index + 1) begin : g_sum

            fir_sum_tree #(
                .P_WIDTH(LP_ACC_WIDTH),
                .P_INPUTS(LP_PRE_TREE_INPUTS)
            ) u_pre_sum (
                .iw_data(w_segsum[sum_index][LP_PRE_TREE_INPUTS*LP_ACC_WIDTH-1:0]),
                .ow_sum(w_pre_sum_raw[sum_index])
            );

            fir_sum_tree #(
                .P_WIDTH(LP_ACC_WIDTH),
                .P_INPUTS(LP_POST_TREE_RAW)
            ) u_post_sum (
                .iw_data(w_segsum[sum_index][LP_CASCADE_SEGMENTS*LP_ACC_WIDTH-1:LP_PRE_TREE_INPUTS*LP_ACC_WIDTH]),
                .ow_sum(w_post_sum_raw[sum_index])
            );

            always @(posedge iw_clk) begin
                if (w_pipe_rst) begin
                    r_pre_sum[sum_index]  <= 0;
                    r_post_sum[sum_index] <= 0;
                end else if (w_step) begin
                    r_pre_sum[sum_index]  <= w_pre_sum_raw[sum_index];
                    r_post_sum[sum_index] <= w_post_sum_raw[sum_index];
                end
            end

            assign w_phase_sum[sum_index] = r_pre_sum[sum_index] + r_post_sum[sum_index];
        end
    endgenerate

    //single register stage replacing the multi-phase accumulator
    reg signed [LP_CASCADE_WIDTH-1:0] r_accum [0:LP_ENGINES-1];
    reg signed [LP_CASCADE_WIDTH-1:0] r_first_sum [0:LP_ENGINES-1];
    reg signed [LP_CASCADE_WIDTH-1:0] r_full_sum [0:LP_ENGINES-1];
    wire signed [LP_CASCADE_WIDTH-1:0] w_full_sum [0:LP_ENGINES-1];

    genvar accum_index;
    generate
        for (accum_index = 0; accum_index < LP_ENGINES; accum_index = accum_index + 1) begin : g_accum
            wire signed [LP_CASCADE_WIDTH-1:0] w_phase_sum_ext = {
                {(LP_CASCADE_WIDTH-LP_ACC_WIDTH){w_phase_sum[accum_index][LP_ACC_WIDTH-1]}},
                w_phase_sum[accum_index]
            };
            always @(posedge iw_clk) begin
                if (w_pipe_rst) begin
                    r_accum[accum_index] <= 0;
                    r_first_sum[accum_index] <= 0;
                    r_full_sum[accum_index] <= 0;
                end else if (w_step) begin
                    r_accum[accum_index] <= w_phase_sum_ext;
                    if (r_issue_dly[LP_OUT_DLY-1])
                        r_first_sum[accum_index] <= r_accum[accum_index];
                    // Separate the full-precision partial-sum addition from
                    // RNE/saturation. The symmetric fast path keeps its
                    // original latency; general mode adds one pipeline step.
                    if (r_general)
                        r_full_sum[accum_index] <= r_first_sum[accum_index] + r_accum[accum_index];
                end
            end
            assign w_full_sum[accum_index] = r_general ?
                r_full_sum[accum_index] : r_accum[accum_index];
        end
    endgenerate

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_0 (
        .iw_din(w_full_sum[0]),
        .ow_dout(w_sat0)
    );

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_1 (
        .iw_din(w_full_sum[1]),
        .ow_dout(w_sat1)
    );

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_2 (
        .iw_din(w_full_sum[2]),
        .ow_dout(w_sat2)
    );

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate_3 (
        .iw_din(w_full_sum[3]),
        .ow_dout(w_sat3)
    );

endmodule
