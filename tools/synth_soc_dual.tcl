#soc_top_dual synthesis pre-run on xc7a100tfgg676-2: cpu domain 70MHz + data domain 130MHz
#usage: vivado -mode batch -source tools/synth_soc_dual.tcl
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/m0-Kernel/CORTEXM0INTEGRATION.v \
  $root/src/m0-Kernel/cortexm0ds_logic.v \
  $root/src/soc/m0_wrap.v \
  $root/src/soc/soc_top_dual.v \
  $root/src/axi/ahb2axi.v \
  $root/src/axi/axi_async_bridge.v \
  $root/src/axi/async_fifo.v \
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

synth_design -top soc_top_dual -part xc7a100tfgg676-2 -generic P_INIT_FILE=$root/src/firmware/fw.mem

#cpu domain 70MHz / data domain 130MHz (top speed of the fabric split), async clock groups
create_clock -period 14.286 -name clk [get_ports clk]
create_clock -period 7.692 -name clk_fast [get_ports clk_fast]
set_clock_groups -asynchronous -group [get_clocks clk] -group [get_clocks clk_fast]

write_checkpoint -force $root/doc/synth_soc_dual.dcp
report_utilization -file $root/doc/synth_dual_util.rpt
report_timing_summary -file $root/doc/synth_dual_timing.rpt

puts "==== SYNTH DUAL DONE ===="
