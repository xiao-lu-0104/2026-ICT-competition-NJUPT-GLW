#tmp: soc_top_board64 130 MHz experiment build (V1 board pins).
#      same as tmp_build_board64.tcl but: clk_gen_dual64_130.v (VCO 910, /7 = 130 MHz)
#      + -generic P_CLK_FAST_HZ=130000000 (uart DIV 1128).  Outputs *_130m.* names,
#      does NOT touch the 126 MHz production artifacts.
#usage: vivado -mode batch -source tools/tmp_build_board64_130m.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/m0-Kernel/CORTEXM0INTEGRATION.v \
  $root/src/m0-Kernel/cortexm0ds_logic.v \
  $root/src/soc/m0_wrap.v \
  $root/src/soc/clk_gen_dual64_130.v \
  $root/src/soc/soc_top_board64.v \
  $root/src/soc/soc_top_dual64.v \
  $root/src/axi/ahb2axi.v \
  $root/src/axi/axi_async_bridge.v \
  $root/src/axi/async_fifo.v \
  $root/src/axi/axi_crossbar.v \
  $root/src/axi/axi_sram_ctrl.v \
  $root/src/axi/axi_merge64.v \
  $root/src/axi/axi2apb.v \
  $root/src/uart/uart.v \
  $root/src/axi/fir_wrap.v \
  $root/src/axi/dma6.v \
  $root/src/fir/filt_fir.v \
  $root/src/fir/filt_fir_fixed_core.v \
  $root/src/fir/filt_fir_fixed_core_dual.v \
  $root/src/fir/filt_fir_fixed_core_quad.v \
  $root/src/fir/fir_dsp.v \
  $root/src/fir/fixed_round_shift_saturate.v \
  $root/src/fir/signed_saturate_resize.v \
  $root/src/fir/float_to_fixed_pipeline.v \
  $root/src/fir/fixed_to_float_pipeline.v \
]

read_xdc $root/constraints/soc_top_board64.xdc

synth_design -top soc_top_board64 -part xc7a100tfgg676-2 \
  -generic P_INIT_FILE=$root/src/firmware/fw64.mem \
  -generic P_CLK_FAST_HZ=130000000

#the two MMCM outputs are the asynchronous CPU (70 MHz) / data-plane (130 MHz) domains;
#every crossing is inside the self-designed async bridge / 2FF synchronizers
puts "ASYNC GROUPS: [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]] | [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]"
set_clock_groups -asynchronous \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]] \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]

report_utilization -file $root/doc/wukong/board64_130m_synth_util.rpt
report_timing_summary -file $root/doc/wukong/board64_130m_synth_timing.rpt

opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
route_design -directive Explore
phys_opt_design -directive AggressiveExplore

write_checkpoint -force $root/doc/wukong/board64_130m_impl.dcp
report_timing_summary -file $root/doc/wukong/board64_130m_impl_timing.rpt
report_utilization -file $root/doc/wukong/board64_130m_impl_util.rpt
write_bitstream -force $root/doc/wukong/soc_top_board64_130m.bit

puts "==== BOARD64 130M BUILD DONE ===="
