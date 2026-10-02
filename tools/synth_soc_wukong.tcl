#soc_top board build for QMTECH XC7A100T Wukong V3 (50 MHz bring-up configuration)
#usage: vivado -mode batch -source tools/synth_soc_wukong.tcl
#note:  the board XDC carries the 20 ns create_clock; P_CLK_FRE=50M keeps the uart divisor correct.
#       for the optional 70 MHz stage see constraints/soc_top_wukong.xdc header and src/soc/clk_gen_70m.v
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/m0-Kernel/CORTEXM0INTEGRATION.v \
  $root/src/m0-Kernel/cortexm0ds_logic.v \
  $root/src/soc/m0_wrap.v \
  $root/src/soc/soc_top.v \
  $root/src/axi/ahb2axi.v \
  $root/src/axi/axi_crossbar.v \
  $root/src/axi/axi_sram_ctrl.v \
  $root/src/axi/axi2apb.v \
  $root/src/uart/uart.v \
  $root/src/axi/fir_wrap.v \
  $root/src/axi/dma6.v \
  $root/src/fir/filt_fir.v \
  $root/src/fir/filt_fir_fixed_core.v \
  $root/src/fir/filt_fir_fixed_core_dual.v \
  $root/src/fir/fir_dsp.v \
  $root/src/fir/fixed_round_shift_saturate.v \
  $root/src/fir/signed_saturate_resize.v \
  $root/src/fir/float_to_fixed_pipeline.v \
  $root/src/fir/fixed_to_float_pipeline.v \
]

read_xdc $root/constraints/soc_top_wukong.xdc

synth_design -top soc_top -part xc7a100tfgg676-2 -generic P_CLK_FRE=50000000 -generic P_INIT_FILE=$root/src/firmware/fw.mem

write_checkpoint -force $root/doc/wukong/synth_wukong.dcp
report_utilization -file $root/doc/wukong/synth_wk_util.rpt
report_timing_summary -file $root/doc/wukong/synth_wk_timing.rpt

puts "==== SYNTH WUKONG DONE (50 MHz configuration) ===="
