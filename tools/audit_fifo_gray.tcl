# Audit frozen routed netlist; no placement, RTL changes or programming.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root logs cdc_p02]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint [file join $root logs board128_build_overlap impl.dcp]
source [file join $root constraints axi_fifo_gray.tcl]
report_bus_skew -file [file join $out gray_bus_skew.rpt]
source [file join $root tools check_gray_report.tcl]
check_gray_report [file join $out gray_bus_skew.rpt]
report_exceptions -file [file join $out exceptions.rpt]
report_timing_summary -file [file join $out timing.rpt]
write_checkpoint -force [file join $out constrained.dcp]
puts "GRAY AUDIT COMPLETE"
exit
