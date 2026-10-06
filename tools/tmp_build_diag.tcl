#tmp: diag_board64 bench diagnostic bit build.
#usage: vivado -mode batch -source tools/tmp_build_diag.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/soc/diag_board64.v \
  $root/src/soc/clk_gen_dual64.v \
]

read_xdc $root/constraints/diag_board64.xdc

synth_design -top diag_board64 -part xc7a100tfgg676-2
opt_design
place_design
route_design

report_utilization -file $root/doc/wukong/diag_util.rpt
report_timing_summary -file $root/doc/wukong/diag_timing.rpt
write_bitstream -force $root/doc/wukong/diag_board64.bit

puts "==== DIAG BUILD DONE ===="
