#tmp: inspect dbg_hub scan chain & clock in rescue1 checkpoint
set dcp [file join $::env(TEMP) rescue1proj rescue1proj.runs impl_1 rescue1_board64_routed.dcp]
open_checkpoint $dcp

puts "==== C_USER_SCAN_CHAIN ===="
set hubs [get_debug_cores -quiet dbg_hub]
if {[llength $hubs]} {
  puts "dbg_hub C_USER_SCAN_CHAIN = [get_property C_USER_SCAN_CHAIN $hubs]"
} else {
  puts "!! no dbg_hub debug core found !!"
}

puts "==== dbg_hub cell & clock pin ===="
set hc [get_cells -hier -quiet -filter {REF_NAME =~ dbg_hub*}]
foreach c $hc {
  puts "cell: $c  (REF_NAME=[get_property REF_NAME $c])"
}
set hp [get_pins -quiet -of_objects $hc]
foreach p $hp {
  set pn [get_property REF_PIN_NAME $p]
  if {[string match -nocase "*clk*" $pn]} {
    puts "hub pin $p <- net: [get_nets -quiet -of_objects $p]"
  }
}
