#tmp: rescue2_board64 (9-stage ring rescue scanner v2) build.
#usage: vivado -mode batch -source tools/tmp_build_rescue2.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
set pdir [file join $::env(TEMP) rescue2proj]

create_project -force rescue2proj $pdir -part xc7a100tfgg676-2
set_property target_language Verilog [current_project]

add_files -norecurse [list \
  $root/src/soc/rescue2_board64.v \
]
add_files -fileset constrs_1 -norecurse [list $root/constraints/rescue2_board64.xdc]
set_property top rescue2_board64 [get_filesets sources_1]

create_ip -name vio -vendor xilinx.com -library ip -module_name vio_resc2
set_property -dict [list \
  CONFIG.C_NUM_PROBE_IN {2} \
  CONFIG.C_PROBE_IN0_WIDTH {160} \
  CONFIG.C_PROBE_IN1_WIDTH {32} \
  CONFIG.C_NUM_PROBE_OUT {1} \
  CONFIG.C_PROBE_OUT0_WIDTH {1} \
] [get_ips vio_resc2]
generate_target all [get_ips vio_resc2]

launch_runs synth_1 -jobs 8
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
  puts "SYNTH FAILED : [get_property STATUS [get_runs synth_1]]"
  exit 1
}
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
  puts "IMPL FAILED : [get_property STATUS [get_runs impl_1]]"
  exit 1
}

file copy -force [file join $pdir rescue2proj.runs impl_1 rescue2_board64.bit] $root/doc/wukong/rescue2_board64.bit
file copy -force [file join $pdir rescue2proj.runs impl_1 rescue2_board64.ltx] $root/doc/wukong/rescue2_board64.ltx
puts "==== RESCUE2 BUILD DONE ===="
