# Read-only audit of an isolated audio implementation. No bit/checkpoint output.
# The 20pF output load is an engineering assumption for short demonstration wires.
if {[llength $argv]!=2} {error "Usage: audit_audio_soc.tcl <impl.dcp> <new-outdir>"}
set root [file normalize [file join [file dirname [info script]] ..]]
set dcp [file normalize [lindex $argv 0]]
set out [file normalize [lindex $argv 1]]
if {[file exists $out]} {error "Refusing to overwrite prior audit"}
file mkdir $out
set_param general.maxThreads 4
open_checkpoint $dcp
set_load 20.000 [get_ports {audio_mclk audio_bclk audio_lrck dac_dout}]
report_timing_summary -file $out/timing.rpt
report_timing -max_paths 20 -file $out/worst_setup.rpt
report_route_status -file $out/route_status.rpt
report_clocks -file $out/clocks.rpt
report_drc -file $out/drc.rpt
report_cdc -details -file $out/cdc.rpt
report_bus_skew -file $out/gray.rpt
report_utilization -hierarchical -hierarchical_depth 4 -file $out/util.rpt
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out

# Check actual primitive connectivity, not only ASYNC_REG annotations.
set first [get_cells -hier -filter {NAME == core_inst0/uart_inst0/rxd_sync_reg[0]}]
set second [get_cells -hier -filter {NAME == core_inst0/uart_inst0/rxd_sync_reg[1]}]
if {[llength $first]!=1 || [llength $second]!=1} {error "UART stages missing"}
foreach c [list $first $second] {
  if {![get_property ASYNC_REG $c]} {error "UART stage lacks ASYNC_REG"}
}
set sinks [get_pins -leaf -of_objects [get_nets -of_objects [get_pins -of_objects $first -filter {REF_PIN_NAME == Q}]] -filter {DIRECTION == IN}]
set expected [get_pins -of_objects $second -filter {REF_PIN_NAME == D}]
if {[llength $sinks]!=1 || $sinks ne $expected} {error "UART first stage has functional fanout: $sinks"}

set fd [open $out/sram_init.tsv w]
set rams [lsort [get_cells -hier -filter {REF_NAME == RAMB36E1 && NAME =~ core_inst0/axi_sram_ctrl_inst0/*}]]
if {[llength $rams]!=16} {error "Expected 16 byte-lane SRAM banks"}
foreach cell $rams {
  foreach prop [lsort [list_property $cell]] {
    if {$prop in {READ_WIDTH_B WRITE_WIDTH_A} || [regexp {^INIT_[0-9A-F]{2}$} $prop]} {
      puts $fd "$cell\t$prop\t[get_property $prop $cell]"
    }
  }
}
close $fd
set fd [open $out/provenance.tsv w]
puts $fd "input\tpath\tsha256"
foreach {label path} [list checkpoint $dcp audit_script [file normalize [info script]]] {
  set digest [exec python -c {import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())} $path]
  puts $fd "$label\t$path\t$digest"
}
close $fd
set fd [open $out/raw_status.tsv w]
puts $fd "setup_wns_ns\t[get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]"
puts $fd "hold_wns_ns\t[get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]"
puts $fd "drc_errors\t[llength [get_drc_violations -filter {SEVERITY == Error}]]"
puts $fd "uart_first_stage_only_drives_second\t1"
puts $fd "output_load_assumption_pF\t20"
foreach {label pin} {
  cpu_period_ns clkgen_inst0/mmcm_inst0/CLKOUT0
  data_period_ns clkgen_inst0/mmcm_inst0/CLKOUT1
  audio_period_ns audio_clock/mmcm/CLKOUT0
} {
  set c [get_clocks -of_objects [get_pins $pin]]
  if {[llength $c]!=1} {error "Ambiguous audited clock $pin"}
  puts $fd "$label\t[get_property PERIOD $c]"
}
puts $fd "global_signoff\t0"
close $fd
puts "AUDIO SOC RAW AUDIT COMPLETE: review timing, Gray, CDC, INIT and payload before release; no bit emitted"
exit
