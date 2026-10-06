#tmp: inspect rescue3 synth netlist - why multiple drivers on s[3]?
set dcp [file join $::env(TEMP) rescue3proj rescue3proj.runs synth_1 rescue3_board64.dcp]
open_checkpoint $dcp
puts "==== s_inst* cells ===="
foreach c [get_cells -hier -quiet -filter {NAME =~ *s_inst*}] {
  puts "$c  [get_property REF_NAME $c]"
}
puts "==== net s_IBUF__0 3 ===="
set n [get_nets -quiet "s_IBUF__0\[3\]"]
puts "net found: [llength $n]"
if {[llength $n]} {
  foreach p [get_pins -quiet -of_objects $n] {
    puts "  pin $p  dir=[get_property DIRECTION $p]  ref=[get_property REF_NAME [get_property PARENT_CELL $p]]"
  }
}
puts "==== net s 3 ===="
set n2 [get_nets -quiet {s[3]}]
puts "net found: [llength $n2]"
if {[llength $n2]} {
  foreach p [get_pins -quiet -of_objects $n2] {
    puts "  pin $p  dir=[get_property DIRECTION $p]  ref=[get_property REF_NAME [get_property PARENT_CELL $p]]"
  }
}
puts "==== all IOBUF/OBUFT/IBUF near s ===="
set iobs [get_cells -hier -quiet -filter {REF_NAME =~ IOBUF* || REF_NAME =~ OBUFT* || REF_NAME =~ OBUF*}]
puts "count = [llength $iobs]"
foreach c $iobs {
  puts "  $c [get_property REF_NAME $c]"
}
