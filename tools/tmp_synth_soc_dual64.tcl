#tmp: soc_top_dual64 (64-bit data plane, quad FIR) - full synth+impl at cpu 70MHz / data 130MHz
#usage: vivado -mode batch -source tools/tmp_synth_soc_dual64.tcl
#note: firmware image must be the 64-bit row format (tools/bin2mem64.py fw.bin fw64.mem)
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/m0-Kernel/CORTEXM0INTEGRATION.v \
  $root/src/m0-Kernel/cortexm0ds_logic.v \
  $root/src/soc/m0_wrap.v \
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

synth_design -top soc_top_dual64 -part xc7a100tfgg676-2 \
  -generic P_INIT_FILE=$root/src/firmware/fw64.mem -generic P_FIR_SPC=4

create_clock -period 14.286 -name clk [get_ports clk]
create_clock -period 7.692 -name clk_fast [get_ports clk_fast]
set_clock_groups -asynchronous -group [get_clocks clk] -group [get_clocks clk_fast]

report_utilization -file $root/doc/wukong/dual64_synth_util.rpt
report_timing_summary -file $root/doc/wukong/dual64_synth_timing.rpt

opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
route_design -directive Explore
phys_opt_design -directive AggressiveExplore

write_checkpoint -force $root/doc/wukong/dual64_impl.dcp
report_timing_summary -file $root/doc/wukong/dual64_impl_timing.rpt
report_utilization -file $root/doc/wukong/dual64_impl_util.rpt

puts "==== DUAL64 SYNTH+IMPL DONE ===="
