#soc_top_dual implementation run: open the synth checkpoint, optimise/place/route, write timing+util reports.
#usage: vivado -mode batch -source tools/impl_soc_dual.tcl [-tclargs <cpu_period_ns> <fast_period_ns>]
set root [file normalize [file join [file dirname [info script]] ..]]

set pcpu 14.286
set pfast 7.692
if {$argc > 0} { set pcpu [lindex $argv 0] }
if {$argc > 1} { set pfast [lindex $argv 1] }

open_checkpoint $root/doc/synth_soc_dual.dcp

#re-assert both board clocks with the requested periods (overrides the checkpoint's clocks)
create_clock -period $pcpu -name clk [get_ports clk]
create_clock -period $pfast -name clk_fast [get_ports clk_fast]
set_clock_groups -asynchronous -group [get_clocks clk] -group [get_clocks clk_fast]

opt_design
place_design
phys_opt_design
route_design
phys_opt_design

report_timing_summary -file $root/doc/impl_dual_timing.rpt
report_utilization -file $root/doc/impl_dual_util.rpt

puts "==== IMPL DUAL DONE pcpu=$pcpu pfast=$pfast ===="
