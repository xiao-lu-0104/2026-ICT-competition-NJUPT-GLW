# Firmware-only update of the already timed/routed native 128-bit board design.
# All original checkpoints remain unchanged. Abort if hardware or RAM mapping differs.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root logs board128_build_native504_patch]
file mkdir $out
set_param general.maxThreads 2
proc memory_property {prop} { return [regexp {^INIT(P)?_[0-9A-F]{2}$} $prop] }
proc ram_cells {} {
  return [lsort [get_cells -hierarchical -filter {REF_NAME == RAMB36E1 && NAME =~ core_inst0/axi_sram_ctrl_inst0/*}]]
}
proc capture_ram {path} {
  set result [dict create]
  set fd [open $path w]
  foreach cell [ram_cells] {
    # Keep plain names, not Vivado cell handles that become invalid on close_design.
    set cell_name [get_property NAME $cell]
    foreach prop [lsort [list_property $cell]] {
      if {$prop eq "REF_NAME" || [regexp {^(INIT.*|SRVAL_.*|DO[AB]_REG|READ_WIDTH_.*|WRITE_WIDTH_.*|WRITE_MODE_.*|RAM_MODE|RAM_EXTENSION_.*|EN_ECC_.*|IS_.*INVERTED|RDADDR_COLLISION_HWCONFIG|SIM_COLLISION_CHECK|SIM_DEVICE)$} $prop]} {
        set value [get_property $prop $cell]
        dict set result $cell_name $prop $value
        puts $fd [join [list $cell_name $prop $value] "\t"]
      }
    }
  }
  close $fd
  if {[dict size $result] != 16} { error "Expected 16 SRAM RAMB36 cells" }
  return $result
}
proc load_ram {path} {
  set result [dict create]
  set fd [open $path r]
  while {[gets $fd line] >= 0} {
    set fields [split $line "\t"]
    if {[llength $fields] != 3} { error "Malformed RAM record" }
    lassign $fields cell prop value
    dict set result $cell $prop $value
  }
  close $fd
  return $result
}
proc zero_memory {} {
  foreach cell [ram_cells] {
    foreach prop [list_property $cell] {
      if {[memory_property $prop]} { set_property $prop 256'h0 $cell }
    }
  }
}
if {[llength $argv] == 1 && [lindex $argv 0] eq "resume"} {
  set old_ram [load_ram [file join $out old_ram.tsv]]
  set new_ram [load_ram [file join $out new_ram.tsv]]
} else {
  open_checkpoint [file join $root logs board128_build_v3 synth.dcp]
  capture_ram [file join $out old_ram.tsv]
  zero_memory
  write_verilog -force -mode funcsim [file join $out old_zero.v]
  close_design
  open_checkpoint [file join $root logs board128_build_native504_v2 synth.dcp]
  capture_ram [file join $out new_ram.tsv]
  zero_memory
  write_verilog -force -mode funcsim [file join $out new_zero.v]
  close_design
  # TSV parsing also makes every cached dictionary key a plain Tcl string.
  set old_ram [load_ram [file join $out old_ram.tsv]]
  set new_ram [load_ram [file join $out new_ram.tsv]]
}
set verify [list python [file join $root tools check_firmware_netlists.py] \
  [file join $out old_zero.v] [file join $out new_zero.v] \
  [file join $out old_ram.tsv] [file join $out new_ram.tsv] \
  [file join $root src firmware fw.bin] [file join $root logs firmware_native504 fw.bin] \
  [file join $out firmware_audit.json] \
  --hardware-manifest [file join $root logs board128_build_v3 source_manifest.json]]
puts [exec {*}$verify]
open_checkpoint [file join $root logs board128_build_v3 impl.dcp]
set routed_ram [capture_ram [file join $out routed_before.tsv]]
if {$routed_ram ne $old_ram} {
  # Compare property values individually; Tcl dictionary insertion order may differ.
  foreach cell [dict keys $old_ram] {
    foreach prop [dict keys [dict get $old_ram $cell]] {
      if {![dict exists $routed_ram $cell $prop] ||
          ![string equal -nocase [dict get $old_ram $cell $prop] [dict get $routed_ram $cell $prop]]} {
        error "Routed BRAM configuration differs from old synthesis: $cell $prop"
      }
    }
  }
}
set changed 0
foreach cell [dict keys $new_ram] {
  set target_cell [get_cells -quiet $cell]
  if {[llength $target_cell] != 1} { error "Missing routed SRAM bank: $cell" }
  foreach prop [dict keys [dict get $new_ram $cell]] {
    if {[memory_property $prop]} {
      set value [dict get $new_ram $cell $prop]
      if {![string equal -nocase $value [get_property $prop $target_cell]]} { incr changed }
      set_property $prop $value $target_cell
    }
  }
}
capture_ram [file join $out routed_after.tsv]
puts [exec {*}$verify --patched-ram [file join $out routed_after.tsv]]
puts "Updated $changed SRAM INIT properties; placement, routes and clocks retained"
write_checkpoint -force [file join $out impl.dcp]
report_timing_summary -file [file join $out impl_timing.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
report_drc -file [file join $out package_drc.rpt]
report_cdc -file [file join $out cdc.rpt]
set setup_paths [get_timing_paths -delay_type max -max_paths 1]
set hold_paths [get_timing_paths -delay_type min -max_paths 1]
if {![llength $setup_paths] || ![llength $hold_paths] ||
    [get_property SLACK $setup_paths] < 0 || [get_property SLACK $hold_paths] < 0} {
  error "Timing failed; bitstream generation refused"
}
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} { error "DRC errors" }
write_bitstream -force [file join $out soc_board128.bit]
puts "FIRMWARE PATCH BUILD PASS: $out"
