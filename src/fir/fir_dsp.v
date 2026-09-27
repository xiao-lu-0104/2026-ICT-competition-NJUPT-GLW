`timescale 1ns/1ps

module fir_madd #(
    parameter   integer                     P_DATA_WIDTH    = 16,
    parameter   integer                     P_COEFF_WIDTH   = 16,
    parameter   integer                     P_ACC_WIDTH     = 48,
    parameter   integer                     P_FIRST         = 0
) (
    input   wire                            iw_clk      ,
    input   wire                            iw_rst      ,

    input   wire                            iw_ce       ,
    input   wire signed [ P_DATA_WIDTH-1:0] iw_left     ,
    input   wire signed [ P_DATA_WIDTH-1:0] iw_right    ,
    input   wire signed [P_COEFF_WIDTH-1:0] iw_coeff    ,

    input   wire signed [  P_ACC_WIDTH-1:0] iw_cascade  ,
    output  wire signed [  P_ACC_WIDTH-1:0] ow_cascade
);
    generate
        if (P_DATA_WIDTH <= 24 && P_COEFF_WIDTH <= 18 && P_ACC_WIDTH <= 48) begin : g_dsp

            wire signed [29:0] w_a = iw_left;
            wire signed [24:0] w_d = iw_right;
            wire signed [17:0] w_b = iw_coeff;

            wire signed [47:0] w_pcin = iw_cascade;
            wire        [47:0] w_pcout;
            assign ow_cascade = w_pcout;


            DSP48E1 #(
                .AREG(1), 
                .ACASCREG(1), 
                .BREG(2), 
                .BCASCREG(2),
                .DREG(1), 
                .ADREG(1), 
                .MREG(1), 
                .PREG(1),
                .CREG(0), 
                .INMODEREG(0), 
                .OPMODEREG(0),
                .ALUMODEREG(0), 
                .CARRYINREG(0), 
                .CARRYINSELREG(0),
                .USE_DPORT("TRUE"), 
                .USE_MULT("MULTIPLY")
            ) u_dsp (
                .CLK(iw_clk), .A(w_a), .B(w_b), .D(w_d), .C(48'd0),
                .ACIN(30'd0), .BCIN(18'd0), .PCIN(w_pcin),
                .INMODE(5'b00100), .OPMODE(P_FIRST ? 7'b0000101 : 7'b0010101), .ALUMODE(4'd0),
                .CARRYIN(1'b0), .CARRYINSEL(3'd0), .CARRYCASCIN(1'b0), .MULTSIGNIN(1'b0),
                .CEA1(iw_ce), .CEA2(iw_ce), .CEB1(iw_ce), .CEB2(iw_ce),
                .CED(iw_ce), .CEAD(iw_ce), .CEM(iw_ce), .CEP(iw_ce),
                .CEC(1'b0), .CECTRL(1'b0), .CEINMODE(1'b0),
                .CEALUMODE(1'b0), .CECARRYIN(1'b0),
                .RSTA(iw_rst), .RSTB(iw_rst), .RSTD(iw_rst), .RSTM(iw_rst), .RSTP(iw_rst),
                .RSTC(iw_rst), .RSTCTRL(iw_rst), .RSTINMODE(iw_rst),
                .RSTALUMODE(iw_rst), .RSTALLCARRYIN(iw_rst),
                .PCOUT(w_pcout), .P(), .ACOUT(), .BCOUT(), .CARRYOUT(), .CARRYCASCOUT(),
                .MULTSIGNOUT(), .OVERFLOW(), .UNDERFLOW(), .PATTERNDETECT(), .PATTERNBDETECT()
            );

        end else begin : g_wide

            reg signed [P_DATA_WIDTH-1:0] r_left, r_right;
            reg signed [P_COEFF_WIDTH-1:0] r_coeff_1, r_coeff_2;
            reg signed [P_DATA_WIDTH:0] r_pair;
            reg signed [P_DATA_WIDTH+P_COEFF_WIDTH:0] r_product;
            reg signed [P_ACC_WIDTH-1:0] r_sum;

            assign ow_cascade = r_sum;

            always @(posedge iw_clk) begin
                if (iw_rst) begin
                    r_left      <= 0    ;
                    r_right     <= 0    ;
                    r_coeff_1   <= 0    ;
                    r_coeff_2   <= 0    ;
                    r_pair      <= 0    ;
                    r_product   <= 0    ;
                    r_sum       <= 0    ;
                end else if (iw_ce) begin
                    r_left      <=  iw_left      ;
                    r_right     <=  iw_right     ;
                    r_coeff_1   <=  iw_coeff     ;
                    r_coeff_2   <=  r_coeff_1    ;
                    r_pair      <=  {r_left[P_DATA_WIDTH-1], r_left} + {r_right[P_DATA_WIDTH-1], r_right};
                    r_product   <=  r_pair * r_coeff_2       ;
                    r_sum       <=  r_product + iw_cascade   ;
                end
            end
        end
    endgenerate

endmodule

module fir_phase_accum #(
    parameter   integer                         P_ACC_WIDTH     = 48
) (
    input   wire                                iw_clk      ,
    input   wire                                iw_rst      ,

    input   wire                                iw_ce       ,
    input   wire                                iw_valid    ,
    input   wire                                iw_first    ,
    input   wire    signed  [P_ACC_WIDTH-1:0]   iw_data     ,

    output  wire    signed  [P_ACC_WIDTH-1:0]   ow_data
);
    generate
        if (P_ACC_WIDTH <= 48) begin : g_dsp

            wire signed [47:0] w_pcin = iw_data;
            wire        [47:0] w_p;
            assign ow_data = w_p;

            DSP48E1 #(
                .AREG(0), 
                .ACASCREG(0), 
                .BREG(0), 
                .BCASCREG(0),
                .DREG(0), 
                .ADREG(0), 
                .MREG(0), 
                .PREG(1), 
                .CREG(0),
                .INMODEREG(0), 
                .OPMODEREG(0), 
                .ALUMODEREG(0),
                .CARRYINREG(0), 
                .CARRYINSELREG(0), 
                .USE_MULT("NONE")
            ) u_dsp (
                .CLK(iw_clk), .A(30'd0), .B(18'd0), .D(25'd0), .C(48'd0),
                .ACIN(30'd0), .BCIN(18'd0), .PCIN(w_pcin), .INMODE(5'd0),
                .OPMODE(iw_first ? 7'b0010000 : 7'b0010010), .ALUMODE(4'd0),
                .CARRYIN(1'b0), .CARRYINSEL(3'd0), .CARRYCASCIN(1'b0), .MULTSIGNIN(1'b0),
                .CEA1(1'b0), .CEA2(1'b0), .CEB1(1'b0), .CEB2(1'b0),
                .CED(1'b0), .CEAD(1'b0), .CEM(1'b0), .CEP(iw_ce && iw_valid),
                .CEC(1'b0), .CECTRL(1'b0), .CEINMODE(1'b0), .CEALUMODE(1'b0), .CECARRYIN(1'b0),
                .RSTA(iw_rst), .RSTB(iw_rst), .RSTD(iw_rst), .RSTM(iw_rst), .RSTP(iw_rst),
                .RSTC(iw_rst), .RSTCTRL(iw_rst), .RSTINMODE(iw_rst),
                .RSTALUMODE(iw_rst), .RSTALLCARRYIN(iw_rst),
                .P(w_p), .PCOUT(), .ACOUT(), .BCOUT(), .CARRYOUT(), .CARRYCASCOUT(),
                .MULTSIGNOUT(), .OVERFLOW(), .UNDERFLOW(), .PATTERNDETECT(), .PATTERNBDETECT()
            );

        end else begin : g_wide

            reg signed  [P_ACC_WIDTH-1:0]   r_sum;
            assign ow_data = r_sum;

            always @(posedge iw_clk) begin
                if (iw_rst)begin 
                    r_sum <= 0;
                end else if (iw_ce && iw_valid) begin
                    r_sum <= iw_first ? iw_data : r_sum + iw_data;
                end    
            end
        end
    endgenerate
endmodule
