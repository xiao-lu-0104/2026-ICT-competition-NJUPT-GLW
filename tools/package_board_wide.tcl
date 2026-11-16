# Package an existing routed checkpoint without repeating synthesis/place/route.
# Usage: vivado -mode batch -source tools/package_board_wide.tcl \
#          -tclargs logs/board128_build_v3 128
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength $argv] != 2} { error "Expected checkpoint directory and width (64/128)" }
set out [file normalize [file join $root [lindex $argv 0]]]
set dw [lindex $argv 1]
if {$dw ni {64 128}} { error "Width must be 64 or 128" }
open_checkpoint [file join $out impl.dcp]
set setup_paths [get_timing_paths -delay_type max -max_paths 1]
set hold_paths [get_timing_paths -delay_type min -max_paths 1]
if {![llength $setup_paths] || ![llength $hold_paths]} { error "Missing timed paths" }
if {[get_property SLACK $setup_paths] < 0 || [get_property SLACK $hold_paths] < 0} {
  error "Setup/hold failed; bitstream generation refused"
}
report_drc -file [file join $out package_drc.rpt]
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} {
  error "DRC errors; inspect package_drc.rpt"
}
report_cdc -details -file [file join $out cdc_details.rpt]
# Existing asynchronous reset/IRQ/FIFO CDC findings still require review;
# static timing passing alone does not establish CDC safety or board operation.
write_bitstream -force [file join $out soc_board${dw}.bit]
puts "WIDE PACKAGE DONE: $out"
