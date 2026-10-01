#soc_top implementation run: open the synth checkpoint, optimise/place/route, write timing+util reports.
#usage: vivado -mode batch -source tools/impl_soc_top.tcl
#optional: -tclargs <clock_period_ns> to override the clock (default 70MHz closure target)
set root [file normalize [file join [file dirname [info script]] ..]]

set period 14.286
if {$argc > 0} { set period [lindex $argv 0] }

open_checkpoint $root/doc/synth_soc_top.dcp

#re-assert the board clock with the requested period (overrides the checkpoint's clock)
create_clock -period $period -name clk [get_ports clk]

opt_design
place_design
phys_opt_design
route_design
phys_opt_design

report_timing_summary -file $root/doc/impl_timing.rpt
report_utilization -file $root/doc/impl_util.rpt

puts "==== IMPL DONE period=$period ===="
