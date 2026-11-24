# Post-route clock-skew optimization; RTL/firmware and operating clocks unchanged.
# Source must come from build_board_wide (no user setup uncertainty).
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength $argv]!=2} {error "Usage: improve_board_margin.tcl <impl.dcp> <outdir>"}
set out [file normalize [lindex $argv 1]]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint [file normalize [lindex $argv 0]]
set old [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set fast [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
set_clock_uncertainty -setup 0.100 $fast
phys_opt_design -clock_opt
phys_opt_design -hold_fix
# Restore original uncertainty; intrinsic jitter/phase uncertainty is retained.
set_clock_uncertainty -setup 0.000 $fast
report_timing_summary -file [file join $out impl_timing.rpt]
report_timing -max_paths 20 -file [file join $out worst_setup.rpt]
report_route_status -file [file join $out route_status.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
set setup [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set hold [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
puts "MARGIN RESULT original=$old optimized=$setup hold=$hold"
if {$setup<0 || $hold<0} {error "Optimized timing failed"}
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out
report_bus_skew -file [file join $out gray_bus_skew.rpt]
source [file join $root tools check_gray_report.tcl]
check_gray_report [file join $out gray_bus_skew.rpt]
write_checkpoint -force [file join $out impl.dcp]
write_bitstream -force [file join $out soc_board128.bit]
puts "MARGIN CANDIDATE COMPLETE"
exit
