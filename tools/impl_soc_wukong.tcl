#soc_top board implementation for QMTECH XC7A100T Wukong V3 (run after synth_soc_wukong.tcl)
#usage: vivado -mode batch -source tools/impl_soc_wukong.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

open_checkpoint $root/doc/wukong/synth_wukong.dcp

#clock comes from the board XDC (20 ns @50 MHz bring-up)

opt_design
place_design
phys_opt_design
route_design
phys_opt_design

report_timing_summary -file $root/doc/wukong/impl_wk_timing.rpt
report_utilization -file $root/doc/wukong/impl_wk_util.rpt

write_checkpoint -force $root/doc/wukong/impl_wukong.dcp
write_bitstream -force $root/doc/wukong/soc_top_wukong.bit

puts "==== IMPL WUKONG DONE ===="
