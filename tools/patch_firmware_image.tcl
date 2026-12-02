# Patch only SRAM initialization in an isolated routed candidate. All 64KB
# are decoded and checked before and after changing INIT/INITP properties.
# Args: routed.dcp old.bin old128.mem new.bin new128.mem output_directory
if {[llength $argv] != 6} {error "Expected six arguments"}
lassign $argv dcp oldbin oldmem newbin newmem out
set root [file normalize [file join [file dirname [info script]] ..]]
set dcp [file normalize $dcp]
set out [file normalize $out]
if {$out eq [file dirname $dcp]} {error "Output must be a separate directory"}
file mkdir $out
set_param general.maxThreads 2
proc dump_sram {path} {
  set cells [lsort [get_cells -hierarchical -filter {REF_NAME == RAMB36E1 && NAME =~ core_inst0/axi_sram_ctrl_inst0/*}]]
  if {[llength $cells] != 16} {error "Expected sixteen SRAM byte banks"}
  set fd [open $path w]
  foreach cell $cells {
    foreach prop [lsort [list_property $cell]] {
      if {$prop eq "REF_NAME" || [regexp {^(INIT.*|SRVAL_.*|DO[AB]_REG|READ_WIDTH_.*|WRITE_WIDTH_.*|WRITE_MODE_.*|RAM_MODE|RAM_EXTENSION_.*|EN_ECC_.*|IS_.*INVERTED|RDADDR_COLLISION_HWCONFIG|SIM_COLLISION_CHECK|SIM_DEVICE)$} $prop]} {
        puts $fd [join [list [get_property NAME $cell] $prop [get_property $prop $cell]] "\t"]
      }
    }
  }
  close $fd
}
open_checkpoint $dcp
dump_sram [file join $out ram_before.tsv]
puts [exec python [file join $root tools check_audio_init.py] \
  [file join $out ram_before.tsv] $oldbin $oldmem [file join $out old_init_audit.json]]
puts [exec python [file join $root tools make_firmware_init.py] \
  [file join $out old_init_audit.json] $newbin [file join $out apply_init.tcl]]
source [file join $out apply_init.tcl]
dump_sram [file join $out ram_after.tsv]
puts [exec python [file join $root tools check_audio_init.py] \
  [file join $out ram_after.tsv] $newbin $newmem [file join $out new_init_audit.json]]
report_timing_summary -file [file join $out impl_timing.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
report_drc -file [file join $out drc.rpt]
report_cdc -file [file join $out cdc.rpt]
set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {![llength $setup] || ![llength $hold] ||
    [get_property SLACK $setup] < 0 || [get_property SLACK $hold] < 0} {
  error "Timing failure: no releasable bitstream"
}
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} {error "DRC errors"}
write_checkpoint -force [file join $out impl.dcp]
write_bitstream -force [file join $out soc_board128.bit]
puts "FIRMWARE IMAGE PATCH ALL PASS: $out"
