# Implement a newly synthesized board netlist using a timed checkpoint as a
# physical reference. Logical design and firmware come from the NEW synthesis.
# Args: new_synth.dcp reference_impl.dcp new_fw.bin new_fw128.mem output_dir
if {[llength $argv]!=5} {error "Expected synth, reference, bin, mem128, output directory"}
lassign $argv synth reference binary mem128 out
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize $out]
if {$out eq [file dirname [file normalize $synth]] ||
    $out eq [file dirname [file normalize $reference]]} {
  error "Use a separate output directory"
}
file mkdir $out
set_param general.maxThreads 4
open_checkpoint [file normalize $synth]
opt_design -directive Explore
read_checkpoint -incremental -directive TimingClosure [file normalize $reference]
report_incremental_reuse -file [file join $out reuse_before.rpt]
place_design
write_checkpoint -force [file join $out placed.dcp]
route_design
write_checkpoint -force [file join $out routed.dcp]
phys_opt_design -directive AggressiveExplore
write_checkpoint -force [file join $out impl.dcp]
report_incremental_reuse -file [file join $out reuse_final.rpt]
report_timing_summary -file [file join $out impl_timing.rpt]
report_timing -max_paths 20 -file [file join $out worst_setup.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
report_drc -file [file join $out drc.rpt]
report_cdc -file [file join $out cdc.rpt]
report_bus_skew -file [file join $out gray_bus_skew.rpt]
source [file join $root tools check_gray_report.tcl]
check_gray_report [file join $out gray_bus_skew.rpt]
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out

# Decode the complete SRAM after applying incremental placement/routing.
# This prevents accidentally using the reference checkpoint's firmware.
set cells [get_cells -hierarchical -filter {REF_NAME == RAMB36E1 && NAME =~ core_inst0/axi_sram_ctrl_inst0/*}]
if {[llength $cells]!=16} {error "Expected sixteen SRAM byte banks"}
set fd [open [file join $out ram_init.tsv] w]
foreach cell [lsort $cells] {
  foreach prop [lsort [list_property $cell]] {
    if {$prop eq "REF_NAME" || [regexp {^(INIT.*|SRVAL_.*|DO[AB]_REG|READ_WIDTH_.*|WRITE_WIDTH_.*|WRITE_MODE_.*|RAM_MODE|RAM_EXTENSION_.*|EN_ECC_.*|IS_.*INVERTED|RDADDR_COLLISION_HWCONFIG|SIM_COLLISION_CHECK|SIM_DEVICE)$} $prop]} {
      puts $fd [join [list [get_property NAME $cell] $prop [get_property $prop $cell]] "\t"]
    }
  }
}
close $fd
puts [exec python [file join $root tools check_audio_init.py] [file join $out ram_init.tsv] \
  [file normalize $binary] [file normalize $mem128] [file join $out firmware_init_audit.json]]
set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {![llength $setup] || ![llength $hold] ||
    [get_property SLACK $setup]<0 || [get_property SLACK $hold]<0} {
  error "Incremental timing failed; no releasable bitstream"
}
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} {error "DRC errors"}
write_bitstream -force [file join $out soc_board128.bit]
puts "INCREMENTAL BOARD ALL PASS: $out"
exit
