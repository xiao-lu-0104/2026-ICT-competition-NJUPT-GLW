`timescale 1ns/1ps

//quad-FIR variant of the dual-clock system TB: same firmware/checks, but the
//data-domain FIR runs 4 samples/cycle (P_FIR_SPC=4).  NOTE: the SRAM windows
//stay byte-identical for the PACK=1 flows (fir_stream), so the stream test is
//expected to pass as-is; fir_demo still drives one sample per bus word and
//needs its buffer packed before it can pass in quad mode.
module tb_soc_top_dual_quad;

  tb_soc_top_dual #(.P_FIR_SPC(4)) core ();

endmodule
