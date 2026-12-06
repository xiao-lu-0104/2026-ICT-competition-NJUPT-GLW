# Rebuild the 2 kHz audio demonstration from source. No hardware is contacted.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength $argv]!=2} {error "Usage: build_audio_demo.tcl <run-tag> <fw128.mem>"}
set tag [lindex $argv 0]
if {![regexp {^[A-Za-z0-9_]+$} $tag]} {error "Invalid tag"}
set out [file join $root logs audio_soc_build_$tag]
if {[file exists $out]} {error "Refusing to overwrite audio candidate directory"}
file mkdir $out
set init [file normalize [lindex $argv 1]]
if {![file exists $init]} {error "Missing audio firmware"}
set fd [open $init r]
set rows 0
while {[gets $fd line] >= 0} {
  set line [string trim $line]
  if {$line eq ""} {continue}
  if {![regexp {^[0-9A-Fa-f]{32}$} $line]} {error "Expected 128-bit firmware rows"}
  incr rows
}
close $fd
if {$rows==0 || $rows>4096} {error "Firmware must fit in 64 KB"}
set_param general.maxThreads 4
set sources [list src/m0-Kernel/CORTEXM0INTEGRATION.v src/m0-Kernel/cortexm0ds_logic.v \
  src/soc/m0_wrap.v src/soc/clk_gen_dual64_130.v src/axi/ahb2axi.v src/axi/axi_async_bridge.v \
  src/axi/async_fifo.v src/axi/axi_crossbar.v src/axi/axi_sram_ctrl.v src/axi/axi_merge64.v \
  src/axi/axi2apb.v src/audio/dma6_audio.v src/axi/fir_sched.v src/audio/uart_audio.v \
  src/audio/fir_wrap_audio.v src/audio/soc_top_audio.v src/audio/soc_board_audio.v \
  src/audio/audio_clock_gen.v src/audio/audio_quad_stream.v src/audio/i2s_audio_master_io.v \
  src/audio/audio_status_snapshot.v]
foreach p $sources {read_verilog [file join $root $p]}
read_verilog [glob [file join $root src fir *.v]]
read_xdc [file join $root constraints audio_soc_base.xdc]
read_xdc [file join $root constraints audio_wukong_v1_master_pins.xdc]
synth_design -top soc_board_audio -part xc7a100tfgg676-2 -generic [list P_INIT_FILE=$init]
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets -of_objects [get_pins clk50_IBUF_inst/O]]
source [file join $root constraints audio_soc_timing.tcl]
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out
write_checkpoint -force $out/synth.dcp
report_utilization -hierarchical -hierarchical_depth 4 -file $out/synth_util.rpt
report_clocks -file $out/clocks.rpt
report_timing_summary -file $out/synth_timing.rpt
opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
write_checkpoint -force $out/placed.dcp
route_design -directive Explore
write_checkpoint -force $out/routed.dcp
phys_opt_design -directive AggressiveExplore
write_checkpoint -force $out/impl.dcp
report_timing_summary -file $out/impl_timing.rpt
report_timing -max_paths 20 -file $out/worst_setup.rpt
report_utilization -hierarchical -hierarchical_depth 4 -file $out/impl_util.rpt
report_drc -file $out/drc.rpt
report_cdc -details -file $out/cdc.rpt
report_bus_skew -file $out/gray.rpt
set fd [open $out/gray.rpt r];set report [read $fd];close $fd
if {[regexp -all -line {^Slack \(MET\)} $report]!=14 || [string first VIOLATED $report]>=0} {
  error "Audio SoC Gray coverage/timing failed; expected 14 groups"
}
check_bram_reset $out
set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup]!=1 || [llength $hold]!=1} {error "Missing timing paths"}
if {[get_property SLACK $setup]<0 || [get_property SLACK $hold]<0} {error "Timing failed; bitstream refused"}
if {[llength [get_drc_violations -filter {SEVERITY == Error}]]} {error "DRC errors; bitstream refused"}
write_bitstream -force $out/soc_board_audio.bit
puts "AUDIO BUILD COMPLETE: $out; revalidate the new implementation before use"
exit
