`timescale 1ns/1ps

module filt_fir_fixed_core #(
    parameter   integer                         P_TAPS                  = 82            ,
    parameter   integer                         P_DATA_WIDTH            = 16            ,
    parameter   integer                         P_COEFF_WIDTH           = 16            ,
    parameter   integer                         P_OUTPUT_WIDTH          = 16            ,
    parameter   integer                         P_DATA_FRAC_BITS        = 0             ,
    parameter   integer                         P_COEFF_FRAC_BITS       = 0             ,
    parameter   integer                         P_OUTPUT_FRAC_BITS      = 0             ,
    parameter   integer                         P_CLOCK_FREQUENCY_HZ    = 200_000_000   ,
    parameter   integer                         P_INPUT_SAMPLE_RATE_HZ  = 50_000_000    
) (
    input   wire                                        iw_clk                          ,
    input   wire                                        iw_rst                          ,

    input   wire                                        s_axis_data_tvalid              ,
    output  wire                                        s_axis_data_tready              ,
    input   wire    signed [  P_DATA_WIDTH-1:0]         s_axis_data_tdata               ,

    output  wire                                        m_axis_data_tvalid              ,
    input   wire                                        m_axis_data_tready              ,
    output  wire    signed [P_OUTPUT_WIDTH-1:0]         m_axis_data_tdata               ,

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

    localparam  integer     P_CLOCKS_PER_SAMPLE     =   (P_INPUT_SAMPLE_RATE_HZ > 0) ?P_CLOCK_FREQUENCY_HZ / P_INPUT_SAMPLE_RATE_HZ : 0 ;
    localparam  integer     P_LANES                 =   (P_CLOCKS_PER_SAMPLE > 0) ?((P_TAPS + 1) / 2 + P_CLOCKS_PER_SAMPLE - 1) /P_CLOCKS_PER_SAMPLE : 1 ;
    localparam  integer     P_ACC_WIDTH             =   P_DATA_WIDTH + P_COEFF_WIDTH + $clog2(P_TAPS) ;

    localparam  integer     LP_UNIQUE_TAPS      =   (P_TAPS + 1) / 2;
    localparam  integer     LP_PHASE_WIDTH      =   (P_CLOCKS_PER_SAMPLE > 1) ? $clog2(P_CLOCKS_PER_SAMPLE) : 1;
    localparam  integer     LP_COEFF_ADDR_WIDTH =   (LP_UNIQUE_TAPS > 1) ? $clog2(LP_UNIQUE_TAPS) : 1;
    localparam  integer     LP_MIN_ACC_WIDTH    =   P_DATA_WIDTH + P_COEFF_WIDTH + $clog2(P_TAPS);

    localparam  integer     LP_CASCADE_GROUP     =   4;                      //4/seg: shorter PCOUT->PCIN chain for high-freq data path
    localparam  integer     LP_CASCADE_SEGMENTS  =   (P_LANES + LP_CASCADE_GROUP - 1) / LP_CASCADE_GROUP;
    localparam  integer     LP_TAG_LAST          =   5;
    localparam  integer     LP_CASCADE_WIDTH    =   (P_ACC_WIDTH < 48) ? 48 : P_ACC_WIDTH;
    localparam  integer     LP_OUTPUT_SHIFT     =   P_DATA_FRAC_BITS + P_COEFF_FRAC_BITS - P_OUTPUT_FRAC_BITS;

    reg                                 r_busy;
    reg         [LP_PHASE_WIDTH-1:0]    r_phase;
    reg         [LP_PHASE_WIDTH-1:0]    r_read_phase;
    reg                                 r_output_valid;
    reg signed  [P_OUTPUT_WIDTH-1:0]    r_output_data;
    reg                                 r_hold_valid;
    reg signed  [P_OUTPUT_WIDTH-1:0]    r_hold_data;
    reg         [LP_TAG_LAST:0]         r_valid;
    reg         [LP_TAG_LAST:0]         r_first;
    reg         [LP_TAG_LAST:0]         r_last;
    wire signed  [P_OUTPUT_WIDTH-1:0]   w_saturated_data;

    wire                                w_step;
    wire                                w_data_fire;
    wire                                w_issue;
    wire                                w_reload_fire;
    wire                                w_config_fire;
    wire                                w_commit;


    assign      w_step               =  !r_hold_valid || m_axis_data_tready;
    assign      s_axis_data_tready   =  !iw_rst && w_step && !r_busy && !s_axis_config_tvalid;
    assign      w_data_fire          =  s_axis_data_tvalid && s_axis_data_tready;
    assign      w_issue              =  !iw_rst && w_step && (r_busy || w_data_fire);
    assign      m_axis_data_tvalid   =  !iw_rst && (r_hold_valid || r_output_valid);
    assign      m_axis_data_tdata    =  r_hold_valid ? r_hold_data : r_output_data;

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_busy <= 1'b0;
            r_phase <= 0;
            r_read_phase <= 0;
            r_hold_valid <= 1'b0;
            r_hold_data <= 0;
        end else if (w_issue) begin
            if (r_phase == P_CLOCKS_PER_SAMPLE - 1) begin
                r_busy <= 1'b0;
                r_phase <= 0;
            end else begin
                r_busy <= 1'b1;
                r_phase <= r_phase + 1'b1;
            end
        end

        if (!iw_rst && w_step)
            r_read_phase <= r_phase;

        if (!iw_rst && w_step) begin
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
        end
    end

    wire signed  [  P_DATA_WIDTH-1:0] w_history_link [0:P_TAPS];
    assign w_history_link[0] = s_axis_data_tdata;

    reg          [             0:0] r_active_bank;
    reg                             r_active_valid;
    reg                             r_shadow_valid;
    reg   [LP_COEFF_ADDR_WIDTH-1:0] r_reload_index;
    reg                             r_reload_tlast_missing;
    reg                             r_reload_tlast_unexpected;
    reg                             r_config_tlast_missing;
    reg                             r_config_invalid;

    assign      s_axis_reload_tready             =  !iw_rst && !r_shadow_valid;
    assign      s_axis_config_tready             =  !iw_rst && !r_busy;
    assign      w_reload_fire                    =  s_axis_reload_tvalid && s_axis_reload_tready;
    assign      w_config_fire                    =  s_axis_config_tvalid && s_axis_config_tready;
    assign      w_commit                         =  w_config_fire && r_shadow_valid && s_axis_config_tlast && (s_axis_config_tdata == 32'd0);
    assign      event_s_reload_tlast_missing     =  r_reload_tlast_missing;
    assign      event_s_reload_tlast_unexpected  =  r_reload_tlast_unexpected;
    assign      event_s_config_tlast_missing     =  r_config_tlast_missing;
    assign      event_config_invalid             =  r_config_invalid;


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


    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_valid <= 0;
            r_first <= 0;
            r_last  <= 0;
        end else if (w_step) begin
            r_valid <= {r_valid[LP_TAG_LAST-1:0], w_issue};
            r_first <= {r_first[LP_TAG_LAST-1:0], r_phase == 0};
            r_last  <= {r_last[LP_TAG_LAST-1:0], r_phase == P_CLOCKS_PER_SAMPLE - 1};
        end
    end

    wire signed [LP_CASCADE_WIDTH-1:0] w_cascade [0:P_LANES];
    wire        [LP_CASCADE_SEGMENTS*P_ACC_WIDTH-1:0] w_segment_sums;
    assign w_cascade[0] = 0;

    genvar lane_index;

    generate
        for (lane_index = 0; lane_index < P_LANES; lane_index = lane_index + 1) begin : g_lane

            localparam integer LP_BASE = lane_index * P_CLOCKS_PER_SAMPLE;
            localparam integer LP_COUNT = (LP_BASE >= LP_UNIQUE_TAPS) ? 0 :((LP_UNIQUE_TAPS - LP_BASE < P_CLOCKS_PER_SAMPLE) ?
                 LP_UNIQUE_TAPS - LP_BASE : P_CLOCKS_PER_SAMPLE);
            localparam integer LP_RIGHT_COUNT = LP_COUNT -
                ((P_TAPS % 2 != 0 && LP_BASE + LP_COUNT == LP_UNIQUE_TAPS && LP_COUNT > 0) ? 1 : 0);
            localparam integer LP_SEGMENT_INDEX = lane_index / LP_CASCADE_GROUP;
            localparam integer LP_SEGMENT_FIRST =
                (lane_index % LP_CASCADE_GROUP) == 0;
            localparam integer LP_CASCADE_REG =
                ((lane_index % LP_CASCADE_GROUP) == LP_CASCADE_GROUP - 1) ||
                (lane_index == P_LANES - 1);
            wire signed [P_DATA_WIDTH-1:0] w_left;
            wire signed [P_DATA_WIDTH-1:0] w_right;
            reg  signed [P_COEFF_WIDTH-1:0] r_read_coeff;
            wire signed [P_COEFF_WIDTH-1:0] w_coeff;

            wire w_lane_step = w_step;

            // The coefficient memory output has one cycle of read latency
            // relative to the history selection.  Keep this small register
            // so coefficient, left and right operands retain their original
            // issue-slot alignment at the DSP input registers.
            always @(posedge iw_clk) begin
                if (w_lane_step)
                    r_read_coeff <= w_coeff;
            end

            if (LP_COUNT > 0) begin : g_used
                (* shreg_extract = "yes" *) 
                reg signed [P_DATA_WIDTH-1:0] r_left [0:LP_COUNT-1];
                integer left_index;

                always @(posedge iw_clk) begin
                    if (iw_rst) begin
                        for (left_index = 0; left_index < LP_COUNT; left_index = left_index + 1)
                            r_left[left_index] <= 0;
                    end else if (w_data_fire) begin
                        r_left[0] <= w_history_link[LP_BASE];
                        for (left_index = 1; left_index < LP_COUNT; left_index = left_index + 1)
                            r_left[left_index] <= r_left[left_index-1];
                    end
                end

                assign w_history_link[LP_BASE+LP_COUNT] = r_left[LP_COUNT-1];
                assign w_left = (r_read_phase < LP_COUNT) ?
                                r_left[r_read_phase] : 0;

                (* ram_style = "distributed" *) 
                reg signed [P_COEFF_WIDTH-1:0] r_coeff_mem [0:2*(2**LP_PHASE_WIDTH)-1];
                wire [LP_PHASE_WIDTH-1:0] w_write_phase = r_reload_index - LP_BASE;

                always @(posedge iw_clk) begin
                    if (w_reload_fire && r_reload_index >= LP_BASE && r_reload_index < LP_BASE + LP_COUNT)
                        r_coeff_mem[{!r_active_bank, w_write_phase}] <= s_axis_reload_tdata;
                end

                assign w_coeff = (r_active_valid && r_phase < LP_COUNT) ?
                                 r_coeff_mem[{r_active_bank, r_phase}] : 0;

            end else begin : g_unused
                assign w_left = 0;
                assign w_coeff = 0;
            end

            if (LP_RIGHT_COUNT > 0) begin : g_right
                localparam integer LP_START = P_TAPS - LP_BASE - LP_RIGHT_COUNT;

                (* shreg_extract = "yes" *) 
                reg signed [P_DATA_WIDTH-1:0] r_right [0:LP_RIGHT_COUNT-1];
                integer right_index;

                always @(posedge iw_clk) begin
                    if (iw_rst) begin
                        for (right_index = 0; right_index < LP_RIGHT_COUNT; right_index = right_index + 1)
                            r_right[right_index] <= 0;
                    end else if (w_data_fire) begin
                        r_right[0] <= w_history_link[LP_START];
                        for (right_index = 1; right_index < LP_RIGHT_COUNT; right_index = right_index + 1)
                            r_right[right_index] <= r_right[right_index-1];
                    end
                end

                assign w_history_link[P_TAPS-LP_BASE] = r_right[LP_RIGHT_COUNT-1];

                assign w_right = (r_read_phase < LP_RIGHT_COUNT) ?
                                 r_right[LP_RIGHT_COUNT-1-r_read_phase] : 0;

            end else begin : g_no_right
                assign w_right = 0;
            end

            wire signed [P_COEFF_WIDTH-1:0] w_madd_coeff =
                (P_CLOCKS_PER_SAMPLE == 1) ? w_coeff : r_read_coeff;
            wire signed [LP_CASCADE_WIDTH-1:0] w_madd_cascade =
                LP_SEGMENT_FIRST ? {LP_CASCADE_WIDTH{1'b0}} : w_cascade[lane_index];

            fir_madd #(
                .P_DATA_WIDTH(P_DATA_WIDTH), 
                .P_COEFF_WIDTH(P_COEFF_WIDTH),
                .P_ACC_WIDTH(LP_CASCADE_WIDTH), 
                .P_FIRST(LP_SEGMENT_FIRST),
                .P_CASCADE_REG(LP_CASCADE_REG)
            ) u_madd (
                .iw_clk(iw_clk), 
                .iw_rst(iw_rst), 
                .iw_ce(w_lane_step),
                .iw_left(w_left),
                .iw_right(w_right),
                .iw_coeff(w_madd_coeff),
                .iw_cascade(w_madd_cascade),
                .ow_cascade(w_cascade[lane_index+1])
            );

            if (LP_CASCADE_REG) begin : g_segment_output
                assign w_segment_sums[LP_SEGMENT_INDEX*P_ACC_WIDTH +: P_ACC_WIDTH] =
                    w_cascade[lane_index+1][P_ACC_WIDTH-1:0];
            end
        end
    endgenerate

    wire signed [P_ACC_WIDTH-1:0] w_phase_sum;
    wire signed [LP_CASCADE_WIDTH-1:0] w_phase_sum_extended =
        {{(LP_CASCADE_WIDTH-P_ACC_WIDTH){w_phase_sum[P_ACC_WIDTH-1]}}, w_phase_sum};
    fir_sum_tree #(
        .P_WIDTH(P_ACC_WIDTH),
        .P_INPUTS(LP_CASCADE_SEGMENTS)
    ) u_segment_sum (
        .iw_data(w_segment_sums),
        .ow_sum(w_phase_sum)
    );

    wire signed [LP_CASCADE_WIDTH-1:0] w_accum;

    fir_phase_accum #(
        .P_ACC_WIDTH(LP_CASCADE_WIDTH)
    ) u_accum (
        .iw_clk(iw_clk), 
        .iw_rst(iw_rst), 
        .iw_ce(w_step),
        .iw_valid(r_valid[LP_TAG_LAST-1]), 
        .iw_first(r_first[LP_TAG_LAST-1]),
        .iw_data(w_phase_sum_extended),
        .ow_data(w_accum)
    );

    always @(posedge iw_clk) begin
        if (iw_rst) begin
            r_output_valid <= 1'b0;
            r_output_data <= 0;
        end else if (w_step) begin
            r_output_valid <= r_valid[LP_TAG_LAST] && r_last[LP_TAG_LAST];
            r_output_data <= w_saturated_data;
        end
    end

    fixed_round_shift_saturate #(
        .P_IN_WIDTH(LP_CASCADE_WIDTH),
        .P_OUT_WIDTH(P_OUTPUT_WIDTH),
        .P_SHIFT(LP_OUTPUT_SHIFT)
    ) u_saturate (
        .iw_din(w_accum),
        .ow_dout(w_saturated_data)
    );

endmodule
