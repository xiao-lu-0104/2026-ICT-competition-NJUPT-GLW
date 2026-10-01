#tmp spike: synthesize soc_top constrained at a target period and dump the worst paths,
#to estimate how fast the non-M0 (data path) logic can run. NOT part of the flow.
#usage: vivado -mode batch -source tools/tmp_spike.tcl [-tclargs <period_ns>]
set root [file normalize [file join [file dirname [info script]] ..]]

set period 7.692
if {$argc > 0} { set period [lindex $argv 0] }

read_verilog [glob $root/src/m0-Kernel/*.v]
read_verilog [glob $root/src/axi/*.v]
read_verilog $root/src/uart/uart.v
read_verilog [glob $root/src/soc/*.v]
read_verilog [glob $root/src/fir/*.v]

synth_design -top soc_top -part xc7a100tfgg676-2
create_clock -period $period -name clk [get_ports clk]
opt_design

report_timing_summary -file $root/doc/tmp_spike_timing.rpt
report_timing -delay_type max -max_paths 500 -nworst 500 -file $root/doc/tmp_spike_paths.rpt

#cut all M0-internal / M0-touching paths, then measure the rest alone
set_false_path -from [get_cells -hierarchical -filter {NAME =~ *m0_wrap_inst0*}]
set_false_path -to   [get_cells -hierarchical -filter {NAME =~ *m0_wrap_inst0*}]
report_timing_summary -file $root/doc/tmp_spike_nom0_timing.rpt
report_timing -delay_type max -max_paths 100 -nworst 100 -file $root/doc/tmp_spike_nom0_paths.rpt
write_checkpoint -force $root/doc/tmp_spike.dcp
puts "==== SPIKE DONE period=$period ===="
