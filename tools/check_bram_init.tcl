#check firmware preload landed in BRAM INIT (run after a board build with -generic P_INIT_FILE)
#usage: vivado -mode batch -source tools/check_bram_init.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

open_checkpoint $root/doc/wukong/synth_wukong.dcp

set rams [get_cells -hier -filter {PRIMITIVE_TYPE =~ BMEM.*}]
puts "==== BRAM cells: [llength $rams] ===="
set n 0
foreach r [lsort $rams] {
  set init [get_property -quiet INIT_00 $r]
  if {$init ne ""} {
    puts "  $r"
    puts "    INIT_00 = $init"
  }
  incr n
  if {$n >= 3} break
}
puts "==== INIT CHECK DONE ===="
