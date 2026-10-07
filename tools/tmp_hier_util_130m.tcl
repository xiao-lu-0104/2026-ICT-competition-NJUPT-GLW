#tmp: hierarchical utilization from the existing 130m post-route checkpoint.
#      purpose: exact per-module (dma6 / fir_wrap / m0_wrap ...) LUT/FF numbers
#      for the 64-bit dual-clock board design (no re-synthesis, opens the DCP).
#usage: vivado -mode batch -source tools/tmp_hier_util_130m.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

open_checkpoint $root/doc/wukong/board64_130m_impl.dcp
report_utilization -hierarchical -hierarchical_depth 3 \
  -file $root/doc/wukong/board64_130m_hier_util.rpt

puts "==== HIER UTIL DONE ===="
