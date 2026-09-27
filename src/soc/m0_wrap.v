module m0_wrap(
  input clk,
  input reset_n,

  input [31:0] hrdata,
  input hready,
  input hresp,
  output [31:0] haddr,
  output [1:0] htrans,
  output [2:0] hsize,
  output [2:0] hburst,
  output [3:0] hprot,
  output hwrite,
  output [31:0] hwdata,
  output hmastlock,

  input [31:0] irq,
  output lockup
);

CORTEXM0INTEGRATION CORTEXM0INTEGRATION_inst0(
    .FCLK(clk),
    .SCLK(clk),
    .HCLK(clk),
    .DCLK(clk),
    .PORESETn(reset_n),
    .DBGRESETn(reset_n),
    .HRESETn(reset_n),
    .SWCLKTCK(clk),
    .nTRST(1'b0),

    .HADDR(haddr),
    .HBURST(hburst),
    .HMASTLOCK(hmastlock),
    .HPROT(hprot),
    .HSIZE(hsize),
    .HTRANS(htrans),
    .HWDATA(hwdata),
    .HWRITE(hwrite),
    .HRDATA(hrdata),
    .HREADY(hready),
    .HRESP(hresp),
    .HMASTER(),

    .CODENSEQ(),
    .CODEHINTDE(),
    .SPECHTRANS(),

    
    .SWDITMS(1'b0),
    .TDI(1'b0),
    .SWDO(),
    .SWDOEN(),
    .TDO(),
    .nTDOEN(),
    .DBGRESTART(1'b0),
    .DBGRESTARTED(),
    .EDBGRQ(1'b0),
    .HALTED(),

    
    .NMI(1'b0),
    .IRQ(irq),
    .TXEV(),
    .RXEV(1'b0),
    .LOCKUP(lockup),
    .SYSRESETREQ(),
    .STCALIB(26'h0),
    .STCLKEN(1'b1),
    .IRQLATENCY(8'h0),
    .ECOREVNUM(28'h0),  

    
    .GATEHCLK(),
    .SLEEPING(),
    .SLEEPDEEP(),
    .WAKEUP(),
    .WICSENSE(),
    .SLEEPHOLDREQn(1'b1),
    .SLEEPHOLDACKn(),
    .WICENREQ(1'b0),
    .WICENACK(),
    .CDBGPWRUPREQ(),
    .CDBGPWRUPACK(1'b0),

    
    .SE(1'b0),
    .RSTBYPASS(1'b0)
);

endmodule