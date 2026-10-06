#tmp: deep inspect rescue2 ring oscillator in routed checkpoint
set dcp [file join $::env(TEMP) rescue2proj rescue2proj.runs impl_1 rescue2_board64_routed.dcp]
open_checkpoint $dcp

puts "==== LUT1 cells (ring stages) ===="
set luts [get_cells -hier -quiet -filter {REF_NAME == LUT1}]
puts "LUT1 count = [llength $luts]"
foreach c $luts {
  puts "  $c  LOC=[get_property LOC $c]  INIT=[get_property INIT $c]  DONT_TOUCH=[get_property DONT_TOUCH $c]"
}

puts "==== ring nets rs[0..8] ===="
foreach n {rs[0] rs[1] rs[2] rs[3] rs[4] rs[5] rs[6] rs[7] rs[8]} {
  set nn [get_nets -quiet $n]
  if {[llength $nn]} {
    set p [get_pins -quiet -of_objects $nn]
    puts "  $n : [llength $p] pins"
    foreach pp $p { puts "      <- [get_property REF_NAME $pp]" }
  } else {
    puts "  $n : !!! NOT FOUND !!!"
  }
}

puts "==== BUFG u_ro_bg ===="
set bg [get_cells -quiet u_ro_bg]
if {[llength $bg]} {
  puts "  BUFG present: [get_property LOC $bg]"
  puts "  input net : [get_nets -quiet -of_objects [get_pins -quiet $bg/I]]"
  puts "  output net: [get_nets -quiet -of_objects [get_pins -quiet $bg/O]]"
} else {
  puts "  !!! BUFG u_ro_bg NOT FOUND !!!"
}

puts "==== blink registers ===="
foreach c {cd_d_reg cd_b_reg} {
  set cc [get_cells -hier -quiet -filter "NAME =~ *$c*"]
  puts "  $c -> [llength $cc] cell(s) found"
}
set ffs [get_cells -hier -quiet -filter {REF_NAME =~ FD* && NAME =~ *cd_d*}]
puts "  cd_d FF count=[llength $ffs]"

puts "==== clocks after routing ===="
foreach clk [get_clocks -quiet] {
  puts "  clock $clk"
}
puts "==== rs[8] clock / net props ===="
set n8 [get_nets -quiet rs[8]]
puts "  ALLOW_COMBINATORIAL_LOOPS = [get_property -quiet ALLOW_COMBINATORIAL_LOOPS $n8]"
