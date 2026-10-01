#tmp spike for the dual-clock top: cpu clock fixed at 70MHz, data clock swept by arg
#usage: vivado -mode batch -source tools/tmp_spike_dual.tcl [-tclargs <fast_period_ns>]
set root [file normalize [file join [file dirname [info script]] ..]]

set period_fast 7.692
if {$argc > 0} { set period_fast [lindex $argv 0] }

read_verilog [glob $root/src/m0-Kernel/*.v]
read_verilog [glob $root/src/axi/*.v]
read_verilog $root/src/uart/uart.v
read_verilog [glob $root/src/soc/*.v]
read_verilog [glob $root/src/fir/*.v]

synth_design -top soc_top_dual -part xc7a100tfgg676-2
create_clock -period 14.286 -name clk [get_ports clk]
create_clock -period $period_fast -name clk_fast [get_ports clk_fast]
opt_design

report_timing_summary -file $root/doc/tmp_spike_dual_timing.rpt
report_timing -delay_type max -max_paths 400 -nworst 400 -file $root/doc/tmp_spike_dual_paths.rpt

#cut M0-touching paths and dump the fast-domain-only view
set_false_path -from [get_cells -hierarchical -filter {NAME =~ *m0_wrap_inst0*}]
set_false_path -to   [get_cells -hierarchical -filter {NAME =~ *m0_wrap_inst0*}]
report_timing -delay_type max -max_paths 150 -nworst 1 -unique_pins -file $root/doc/tmp_spike_dual_nom0_paths.rpt
write_checkpoint -force $root/doc/tmp_spike_dual.dcp
puts "==== DUAL SPIKE DONE fast_period=$period_fast ===="
