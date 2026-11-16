`timescale 1ns/1ps
//P05 parameter-plumbing probe: answers "is P_SCHED_EN actually 1 in elaboration?"
//without waiting for the 13-90 minute firmware boot. Prints five hierarchical
//parameter values at time 0 and exits immediately.
module tb_sched_probe;
  tb_soc_top_dual128_sched u_probe ();

  initial begin
    $display("PROBE wrapper.tb.P_SCHED_EN              = %0d", u_probe.test.P_SCHED_EN);
    $display("PROBE soc_top_dual64.P_SCHED_EN          = %0d", u_probe.test.soc_top_inst0.P_SCHED_EN);
    $display("PROBE soc_top_dual64.P_DATA_DW           = %0d", u_probe.test.soc_top_inst0.P_DATA_DW);
    $display("PROBE fir_wrap.P_SCHED_EN                = %0d", u_probe.test.soc_top_inst0.fir_wrap_inst0.P_SCHED_EN);
    #0.1;
    $finish;
  end
endmodule
