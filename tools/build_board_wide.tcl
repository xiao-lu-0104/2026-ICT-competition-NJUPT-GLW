# Isolated V1 board build; never overwrites existing board64 bit/checkpoint reports.
# Usage: vivado -mode batch -source tools/build_board_wide.tcl -tclargs 128 impl
# First generate fw128.mem with tools/bin2mem_wide.py. Modes: synth / impl / bit.
set root [file normalize [file join [file dirname [info script]] ..]]
set dw 128
set mode impl
if {[llength $argv] > 0} { set dw [lindex $argv 0] }
if {[llength $argv] > 1} { set mode [lindex $argv 1] }
if {$dw ni {64 128}} { error "Width must be 64 or 128" }
if {$mode ni {synth impl bit}} { error "Mode must be synth, impl or bit" }
set tag ""
if {[llength $argv] > 2} {
  set tag [lindex $argv 2]
  if {![regexp {^[A-Za-z0-9_]+$} $tag]} { error "Invalid output tag" }
  set tag _$tag
}
set out [file join $root logs board${dw}_build${tag}]
set init_file [file join $root src firmware fw${dw}.mem]
if {[llength $argv] > 3} {
  set init_file [file normalize [file join $root [lindex $argv 3]]]
}
if {![file exists $init_file]} { error "Missing firmware image: $init_file" }
file mkdir $out
set build_threads 4
if {[llength $argv] > 4} { set build_threads [lindex $argv 4] }
if {$build_threads ni {1 2 3 4}} { error "Thread count must be 1..4" }
set_param general.maxThreads $build_threads
set sources [list \
  src/m0-Kernel/CORTEXM0INTEGRATION.v src/m0-Kernel/cortexm0ds_logic.v \
  src/soc/m0_wrap.v src/soc/clk_gen_dual64_130.v src/soc/soc_top_board64.v \
  src/soc/soc_top_dual64.v src/axi/ahb2axi.v src/axi/axi_async_bridge.v \
  src/axi/async_fifo.v src/axi/axi_crossbar.v src/axi/axi_sram_ctrl.v \
  src/axi/axi_merge64.v src/axi/axi2apb.v src/uart/uart.v src/axi/fir_wrap.v src/axi/dma6.v src/axi/fir_sched.v]
foreach source $sources { read_verilog [file join $root $source] }
read_verilog [glob [file join $root src fir *.v]]
read_xdc [file join $root constraints soc_top_board64.xdc]
synth_design -top soc_top_board64 -part xc7a100tfgg676-2 \
  -generic [list P_INIT_FILE=$init_file P_CLK_FAST_HZ=130000000 P_DATA_DW=$dw]
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets -of_objects [get_pins clk50_IBUF_inst/O]]
set_clock_groups -asynchronous \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]] \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
write_checkpoint -force [file join $out synth.dcp]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out synth_util.rpt]
report_timing_summary -file [file join $out synth_timing.rpt]
report_timing -max_paths 20 -file [file join $out synth_paths.rpt]
if {$mode eq "synth"} { puts "WIDE SYNTH DONE: $out"; exit }
opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
write_checkpoint -force [file join $out placed.dcp]
route_design -directive Explore
write_checkpoint -force [file join $out routed.dcp]
phys_opt_design -directive AggressiveExplore
write_checkpoint -force [file join $out impl.dcp]
report_timing_summary -file [file join $out impl_timing.rpt]
report_timing -max_paths 20 -file [file join $out worst_setup.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
report_cdc -file [file join $out cdc.rpt]
if {$mode eq "bit"} {
  set setup_paths [get_timing_paths -delay_type max -max_paths 1]
  set hold_paths [get_timing_paths -delay_type min -max_paths 1]
  if {[get_property SLACK $setup_paths] < 0 || [get_property SLACK $hold_paths] < 0} {
    error "Timing failed; reports saved, bitstream generation refused"
  }
  write_bitstream -force [file join $out soc_board${dw}.bit]
}
puts "WIDE BUILD DONE: $out"
