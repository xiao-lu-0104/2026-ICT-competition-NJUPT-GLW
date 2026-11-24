# Read-only sensitivity estimate; no SAIF, no workload or board-power claim.
# Usage: vivado ... -source tools/report_power_vectorless.tcl -tclargs <routed.dcp> <outdir>
if {[llength $argv] != 2} {error "Expected checkpoint and output directory"}
set input [file normalize [lindex $argv 0]]
set out [file normalize [lindex $argv 1]]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint $input
set_operating_conditions -process typical -junction_temp 25 -voltage {Vccint 1.0 Vccbram 1.0 Vccaux 1.8 Vcco33 3.3}
set fd [open $out/clocks.tsv w]
puts $fd "clock\tperiod_ns"
foreach clk [get_clocks] {puts $fd "[get_property NAME $clk]\t[get_property PERIOD $clk]"}
close $fd
# Explicitly synthetic activity, identical percentages for all compared DCPs.
# Preserve propagated clock activity. UART is idle, board reset deasserted.
foreach rate {6.25 12.5 25.0} {
 set_switching_activity -default_toggle_rate $rate
 set_switching_activity -default_static_probability 0.5
 set_switching_activity -all -type {register lut_ram dsp bram_enable bram_wr_enable} -toggle_rate $rate -static_probability 0.5
 set_switching_activity -deassert_resets
 set_switching_activity -toggle_rate 0 -static_probability 1 [get_ports {reset_n uart_rxd}]
 report_power -file $out/power_$rate.rpt
 # With a fixed junction temperature, ambient is derived by the thermal model.
 report_operating_conditions -file $out/conditions_$rate.rpt
}
puts "VECTORLESS SENSITIVITY COMPLETE; not measured power, no energy/sample claim; no DCP/bit modified"
close_design
exit
