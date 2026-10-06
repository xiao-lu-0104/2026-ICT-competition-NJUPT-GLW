#tmp: inspect the rescue1 implemented netlist (ring oscillator survival check)
set dcp [file join $::env(TEMP) rescue1proj rescue1proj.runs impl_1 rescue1_board64_routed.dcp]
open_checkpoint $dcp

puts "==== CELLS ===="
foreach c {ri0 ri1 ri2 u_ro_bg} {
  if {[llength [get_cells -quiet $c]]} {
    puts "$c : present, INIT=[get_property INIT [get_cells $c]] , DONT_TOUCH=[get_property DONT_TOUCH [get_cells $c]] , LOC=[get_property LOC [get_cells $c]]"
  } else {
    puts "$c : !! ABSENT !!"
  }
}

puts "==== RING NETS ===="
foreach n {r0 r1 r2} {
  if {[llength [get_nets -quiet $n]]} {
    set pins [get_pins -quiet -of_objects [get_nets $n]]
    puts "$n : [llength $pins] pin(s): [lrange $pins 0 5]"
  } else {
    puts "$n : !! ABSENT !!"
  }
}

puts "==== BUFG INPUT ===="
if {[llength [get_cells -quiet u_ro_bg]]} {
  set inet [get_nets -quiet -of_objects [get_pins u_ro_bg/I]]
  puts "u_ro_bg/I driven by net: $inet"
  puts "place: [get_property LOC [get_cells u_ro_bg]]"
}

puts "==== CLOCKS ===="
foreach clk [get_clocks -quiet *] { puts "clock: $clk  period=[get_property PERIOD [get_clocks $clk]]" }

puts "==== TIMING (through ring?) ===="
set rpt [file join $::env(TEMP) rescue1_timing.txt]
report_timing -max_paths 5 -delay_type max -file $rpt
puts "timing report written"
