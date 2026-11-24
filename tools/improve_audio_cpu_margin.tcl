# One bounded CPU-domain post-route clock optimization of the audio-only candidate.
# Never changes RTL, firmware or frequencies; never writes a bitstream.
if {[llength $argv]!=2} {error "Usage: improve_audio_cpu_margin.tcl <impl.dcp> <new-outdir>"}
set root [file normalize [file join [file dirname [info script]] ..]]
set dcp [file normalize [lindex $argv 0]]
set out [file normalize [lindex $argv 1]]
if {[file exists $out]} {error "Refusing to overwrite prior optimization"}
file mkdir $out
set_param general.maxThreads 4
open_checkpoint $dcp
set fast [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]]
if {[llength $fast]!=1 || abs([get_property PERIOD $fast]-1000.0/71.724137931)>0.001} {error "Not a 71.724MHz CPU candidate"}
set before [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set_load 20.000 [get_ports {audio_mclk audio_bclk audio_lrck dac_dout}]
set_clock_uncertainty -setup 0.100 $fast
phys_opt_design -clock_opt
phys_opt_design -hold_fix
# Restore zero extra USER uncertainty; native MMCM jitter/phase remains.
set_clock_uncertainty -setup 0.000 $fast
write_checkpoint $out/impl.dcp
report_timing_summary -file $out/impl_timing.rpt
report_timing -max_paths 20 -file $out/worst_setup.rpt
report_route_status -file $out/route_status.rpt
report_bus_skew -file $out/gray.rpt
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out
set after [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set hold [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
set fd [open $out/result.tsv w]
puts $fd "original_setup_ns\t$before"
puts $fd "optimized_setup_ns\t$after"
puts $fd "optimized_hold_ns\t$hold"
puts $fd "bit_generated\t0"
puts $fd "global_signoff\t0"
close $fd
set fd [open $out/provenance.tsv w]
puts $fd "input\tpath\tsha256"
foreach {label path} [list checkpoint $dcp optimization_script [file normalize [info script]]] {
  set digest [exec python -c {import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())} $path]
  puts $fd "$label\t$path\t$digest"
}
close $fd
puts "AUDIO BOUNDED MARGIN RESULT: setup before=$before after=$after hold=$hold; no bit emitted"
exit
