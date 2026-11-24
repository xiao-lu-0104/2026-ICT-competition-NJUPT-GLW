# Read-only post-route FIFO payload latency audit. Never writes DCP/bitstream.
# reset_timing removes clock-group exceptions in this private analysis session;
# recreate the 50MHz source and derive the existing MMCM clocks from the netlist.
# Data is published through two pointer synchronizer stages, then consumed on
# the next destination edge. Limit write-clock -> payload capture to 80% of
# two destination periods, retaining margin for clock skew/setup/jitter.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[llength $argv] != 2} {error "Usage: audit_fifo_payload.tcl <routed.dcp> <output-directory>"}
set checkpoint [file normalize [lindex $argv 0]]
set out [file normalize [lindex $argv 1]]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint $checkpoint
reset_timing
create_clock -period 20.000 -name clk50 [get_ports clk50]
set cpu [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]]
set fast [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
if {[llength $cpu]!=1 || [llength $fast]!=1} {error "Payload audit clocks ambiguous"}
set fd [open [file join $out fifo_payload.tsv] w]
puts $fd "channel\tclock_pins\tbudget_ns\tslack_ns\tdata_delay_ns\tstart\tend"
set bad 0
foreach channel {u_aw u_w u_b u_ar u_r} {
  set base core_inst0/axi_async_bridge_inst0/$channel
  set mem [get_cells -hier -filter "NAME =~ ${base}/mem_r_reg* && IS_PRIMITIVE == 1 && REF_NAME =~ RAM*"]
  set pins [get_pins -of_objects $mem -filter {REF_PIN_NAME == CLK || REF_PIN_NAME == WCLK}]
  if {![llength $pins]} {error "Missing FIFO payload startpoints $channel"}
  set src [get_clocks -of_objects $pins]
  if {[llength $src]!=1} {error "Payload source clock ambiguous $channel"}
  if {$src eq $cpu} {set dest $fast} elseif {$src eq $fast} {set dest $cpu} else {error "Unexpected payload source clock"}
  set bound [expr {floor(1600.0*[get_property PERIOD $dest])/1000.0}]
  set_max_delay $bound -datapath_only -from $pins -to $dest
  set paths [get_timing_paths -from $pins -to $dest -delay_type max -max_paths 1]
  if {[llength $paths]!=1} {error "Missing FIFO payload timed path $channel"}
  set path [lindex $paths 0]
  set slack [get_property SLACK $path]
  puts $fd "$channel\t[llength $pins]\t$bound\t$slack\t[get_property DATAPATH_DELAY $path]\t[get_property STARTPOINT_PIN $path]\t[get_property ENDPOINT_PIN $path]"
  report_timing -from $pins -to $dest -delay_type max -max_paths 1 -file [file join $out ${channel}.rpt]
  if {$slack<0} {incr bad}
}
close $fd
if {$bad} {error "FIFO payload physical budget failed on $bad channels"}
puts "FIFO PAYLOAD PHYSICAL AUDIT ALL PASS: five channels"
exit
