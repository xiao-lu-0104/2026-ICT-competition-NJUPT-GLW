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
set init_fd [open $init_file r]
set init_rows 0
while {[gets $init_fd init_line] >= 0} {
  set init_line [string trim $init_line]
  if {$init_line eq ""} { continue }
  if {![regexp {^[0-9A-Fa-f]+$} $init_line] ||
      [string length $init_line] != $dw / 4} {
    close $init_fd
    error "Board firmware requires $dw-bit rows; use fw${dw}.mem from the firmware build"
  }
  incr init_rows
}
close $init_fd
if {$init_rows == 0 || $init_rows > 65536 / ($dw / 8)} {
  error "Firmware image is empty or exceeds the SRAM"
}
file mkdir $out
set build_threads 4
if {[llength $argv] > 4} { set build_threads [lindex $argv 4] }
if {$build_threads ni {1 2 3 4}} { error "Thread count must be 1..4" }
# optional 6th argument: 1 = instantiate the P05 block scheduler (test builds only)
set sched_en 0
if {[llength $argv] > 5} { set sched_en [lindex $argv 5] }
if {$sched_en ni {0 1}} { error "sched flag must be 0 or 1" }
# optional 7th argument: "perf" = synth_design -directive PerformanceOptimized (P03 A/B)
set synth_dir Default
if {[llength $argv] > 6 && ([lindex $argv 6] eq "perf")} { set synth_dir PerformanceOptimized }
set opt_dir Explore
set extra_fanout 0
if {[llength $argv] > 7 && ([lindex $argv 7] eq "fan")} { set extra_fanout 1 }
# Optional 9th argument: CPU MMCM divider; 0 preserves 18.5 (70.270270MHz).
# Data clock stays 130MHz. Require matching build metadata for non-default clocks.
set cpu_div 0
if {[llength $argv] > 8} { set cpu_div [lindex $argv 8] }
if {![string is double -strict $cpu_div] || ($cpu_div != 0 && ($cpu_div < 16.25 || $cpu_div > 20 || abs($cpu_div*8-round($cpu_div*8)) > 0.00001))} {
  error "CPU divider must be 0 or 16.25..20 in steps of 0.125"
}
if {$cpu_div != 0} {
  set meta [file join [file dirname $init_file] build.json]
  if {![file exists $meta]} { error "Non-default CPU clock requires firmware build.json" }
  set mf [open $meta r]; set mt [read $mf]; close $mf
  if {![regexp {"cpu_hz"\s*:\s*([0-9]+)} $mt -> fw_hz]} {error "Missing firmware cpu_hz"}
  set target_hz [expr {round(1300000000.0/$cpu_div)}]
  if {$fw_hz != $target_hz} {error "Firmware cpu_hz=$fw_hz mismatches MMCM $target_hz"}
}
# Optional 10th argument selects a reproducible placement strategy.
set place_dir ExtraTimingOpt
if {[llength $argv] > 9} { set place_dir [lindex $argv 9] }
if {$place_dir ni {ExtraTimingOpt Explore}} {error "Placement strategy must be ExtraTimingOpt or Explore"}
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
  -directive $synth_dir \
  -generic [list P_INIT_FILE=$init_file P_CLK_FAST_HZ=130000000 P_DATA_DW=$dw P_SCHED_EN=$sched_en P_CPU_DIVIDE=$cpu_div]
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets -of_objects [get_pins clk50_IBUF_inst/O]]
set_clock_groups -asynchronous \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]] \
  -group [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
source [file join $root constraints axi_fifo_gray.tcl]
write_checkpoint -force [file join $out synth.dcp]
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out synth_util.rpt]
report_timing_summary -file [file join $out synth_timing.rpt]
report_timing -max_paths 20 -file [file join $out synth_paths.rpt]
if {$mode eq "synth"} { puts "WIDE SYNTH DONE: $out"; exit }
opt_design -directive $opt_dir
place_design -directive $place_dir
phys_opt_design -directive AggressiveExplore
if {$extra_fanout} { phys_opt_design -directive AggressiveFanoutOpt }
write_checkpoint -force [file join $out placed.dcp]
route_design -directive Explore
write_checkpoint -force [file join $out routed.dcp]
phys_opt_design -directive AggressiveExplore
write_checkpoint -force [file join $out impl.dcp]
report_timing_summary -file [file join $out impl_timing.rpt]
report_timing -max_paths 20 -file [file join $out worst_setup.rpt]
report_utilization -hierarchical -hierarchical_depth 3 -file [file join $out impl_util.rpt]
report_cdc -file [file join $out cdc.rpt]
report_bus_skew -file [file join $out gray_bus_skew.rpt]
source [file join $root tools check_gray_report.tcl]
check_gray_report [file join $out gray_bus_skew.rpt]
if {$mode eq "bit"} {
  set setup_paths [get_timing_paths -delay_type max -max_paths 1]
  set hold_paths [get_timing_paths -delay_type min -max_paths 1]
  if {[get_property SLACK $setup_paths] < 0 || [get_property SLACK $hold_paths] < 0} {
    error "Timing failed; reports saved, bitstream generation refused"
  }
  write_bitstream -force [file join $out soc_board${dw}.bit]
}
puts "WIDE BUILD DONE: $out"
