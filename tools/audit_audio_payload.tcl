# Private read-only post-route audit. reset_timing avoids clock-group precedence
# masking datapath budgets. No checkpoint or bit is written.
if {[llength $argv]!=2} {error "Usage: audit_audio_payload.tcl <impl.dcp> <new-outdir>"}
set out [file normalize [lindex $argv 1]]
if {[file exists $out]} {error "Refusing to overwrite prior audio audit"}
file mkdir $out
set_param general.maxThreads 4
set dcp [file normalize [lindex $argv 0]]
set script_path [file normalize [info script]]
set fd [open $out/provenance.tsv w]
puts $fd "input\tpath\tsha256"
foreach {label path} [list checkpoint $dcp audit_script $script_path] {
  set digest [exec python -c {import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())} $path]
  puts $fd "$label\t$path\t$digest"
}
close $fd
open_checkpoint $dcp
# Engineering envelope for short demo wires, not a measured board load.
set_load 20.000 [get_ports {audio_mclk audio_bclk audio_lrck dac_dout}]
reset_timing
create_clock -name clk50 -period 20.000 [get_ports clk50]
set cpu [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]]
set fast [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
set audio [get_clocks -of_objects [get_pins audio_clock/mmcm/CLKOUT0]]
foreach c [list $cpu $fast $audio] {if {[llength $c]!=1} {error "Ambiguous audit clock"}}

# Measure forwarded BCLK as a datapath in this private session. Effective
# BCLK is not defined as a clock here until this measurement is complete.
set dr [get_cells -of_objects [all_fanin -flat -startpoints_only -to [get_ports audio_bclk]]]
set dr [filter $dr {REF_NAME =~ FD*}]
if {[llength $dr]!=1} {error "Expected one registered BCLK divider source: $dr"}
set bclk_cp [get_pins -of_objects $dr -filter {REF_PIN_NAME == C}]
set_output_delay -clock $audio -max 0 [get_ports audio_bclk]
set_output_delay -clock $audio -min 0 [get_ports audio_bclk]
set_max_delay 15 -datapath_only -from $bclk_cp -to [get_ports audio_bclk]
set bp [get_timing_paths -from $bclk_cp -to [get_ports audio_bclk] -delay_type max -max_paths 1]
if {[llength $bp]!=1} {error "Missing BCLK clock-to-pin audit path"}
report_timing -from $bclk_cp -to [get_ports audio_bclk] -max_paths 1 -file $out/bclk_output.rpt
if {[get_property SLACK $bp]<0} {error "BCLK output route exceeds 15ns budget"}

set adc1 [get_cells core_inst0/audio_io/adc_s1_reg]
set adc2 [get_cells core_inst0/audio_io/adc_s2_reg]
foreach c [list $adc1 $adc2] {
  if {[llength $c]!=1 || ![get_property ASYNC_REG $c]} {error "ADC synchronizer not preserved"}
}
set adc_d [get_pins core_inst0/audio_io/adc_s1_reg/D]
set_input_delay -clock $audio -max 0 [get_ports adc_din]
set_input_delay -clock $audio -min 0 [get_ports adc_din]
set_max_delay 10 -datapath_only -from [get_ports adc_din] -to $adc_d
set ap [get_timing_paths -from [get_ports adc_din] -to $adc_d -delay_type max -max_paths 1]
if {[llength $ap]!=1} {error "Missing ADC port-to-synchronizer audit path"}
report_timing -from [get_ports adc_din] -to $adc_d -max_paths 1 -file $out/adc_input.rpt
if {[get_property SLACK $ap]<0} {error "ADC input route exceeds 10ns budget"}
set fd [open $out/serial_routes.tsv w]
puts $fd "path\tbudget_ns\tslack_ns\tdatapath_ns"
puts $fd "bclk_clock_to_pin\t15\t[get_property SLACK $bp]\t[get_property DATAPATH_DELAY $bp]"
puts $fd "adc_port_to_sync1\t10\t[get_property SLACK $ap]\t[get_property DATAPATH_DELAY $ap]"
close $fd

set fd [open $out/payload.tsv w]
puts $fd "channel\tleaf_clock_pins\tbudget_ns\tslack_ns\tdatapath_ns\tstart\tend"
set checked 0
foreach channel {u_aw u_w u_b u_ar u_r capture_fifo playback_fifo} {
  if {$channel in {capture_fifo playback_fifo}} {
    set base core_inst0/audio_io/$channel
  } else {set base core_inst0/axi_async_bridge_inst0/$channel}
  set mem [get_cells -hier -filter "NAME =~ ${base}/mem_r_reg* && IS_PRIMITIVE == 1 && REF_NAME =~ RAM*"]
  # Primitive leaf CLK pins only: avoid macro RAM32M/RAM64M WCLK aliases.
  set pins [get_pins -of_objects $mem -filter {REF_PIN_NAME == CLK}]
  if {![llength $pins]} {error "No physical LUTRAM clock pins: $channel"}
  set sc [get_clocks -of_objects $pins]
  if {[llength $sc]!=1} {error "Ambiguous payload clock $channel"}
  if {$channel eq "capture_fifo"} {
    if {$sc ne $audio} {error "Capture FIFO must be written on MCLK"}
    set dest $fast
  } elseif {$channel eq "playback_fifo"} {
    if {$sc ne $fast} {error "Playback FIFO must be written on data clock"}
    set dest $audio
  } elseif {$sc eq $cpu} {set dest $fast
  } elseif {$sc eq $fast} {set dest $cpu
  } else {error "Unexpected AXI FIFO source clock"}
  set budget [expr {floor(1600.0*[get_property PERIOD $dest])/1000.0}]
  set_max_delay $budget -datapath_only -from $pins -to $dest
  set paths [get_timing_paths -from $pins -to $dest -delay_type max -max_paths 1]
  if {[llength $paths]!=1} {error "No timed payload path: $channel"}
  set p [lindex $paths 0]
  puts $fd "$channel\t[llength $pins]\t$budget\t[get_property SLACK $p]\t[get_property DATAPATH_DELAY $p]\t[get_property STARTPOINT_PIN $p]\t[get_property ENDPOINT_PIN $p]"
  report_timing -from $pins -to $dest -max_paths 1 -file $out/$channel.rpt
  if {[get_property SLACK $p]<0} {error "FIFO payload budget failed: $channel"}
  incr checked
}
set src [get_cells -hier -filter {NAME =~ core_inst0/audio_snapshot/source_hold_reg* && IS_PRIMITIVE == 1}]
set dst [get_cells -hier -filter {(NAME =~ core_inst0/audio_snapshot/rx_overruns_reg* || NAME =~ core_inst0/audio_snapshot/tx_underruns_reg*) && IS_PRIMITIVE == 1}]
if {[llength $src]!=64 || [llength $dst]!=64} {error "Snapshot bus width changed"}
set cp [get_pins -of_objects $src -filter {REF_PIN_NAME == C}]
set dp [get_pins -of_objects $dst -filter {REF_PIN_NAME == D}]
set budget [expr {floor(1600.0*[get_property PERIOD $fast])/1000.0}]
set_max_delay $budget -datapath_only -from $cp -to $dp
set p [get_timing_paths -from $cp -to $dp -delay_type max -max_paths 1]
if {[llength $p]!=1 || [get_property SLACK $p]<0} {error "Snapshot bundled-data budget failed"}
puts $fd "snapshot64\t64\t$budget\t[get_property SLACK $p]\t[get_property DATAPATH_DELAY $p]\t[get_property STARTPOINT_PIN $p]\t[get_property ENDPOINT_PIN $p]"
report_timing -from $cp -to $dp -max_paths 1 -file $out/snapshot64.rpt
close $fd
if {$checked!=7} {error "Incomplete FIFO audit coverage"}
# Separate ordinary-clock reports expose clock latencies for the ADC
# oversampling settling calculation. Earlier budget reports remain intact.
reset_timing
create_clock -name clk50 -period 20.000 [get_ports clk50]
set audio [get_clocks -of_objects [get_pins audio_clock/mmcm/CLKOUT0]]
set_output_delay -clock $audio -max 0 [get_ports audio_bclk]
set_output_delay -clock $audio -min 0 [get_ports audio_bclk]
set_input_delay -clock $audio -max 0 [get_ports adc_din]
set_input_delay -clock $audio -min 0 [get_ports adc_din]
report_timing -from $bclk_cp -to [get_ports audio_bclk] -max_paths 1 -file $out/bclk_clock_latency.rpt
report_timing -from [get_ports adc_din] -to $adc_d -max_paths 1 -file $out/adc_clock_latency.rpt
set fd [open $out/audit_complete.txt w]
puts $fd "7 FIFOs, snapshot64, serial routes; output load assumption 20pF; run check_audio_payload.py for coupled ADC settling"
close $fd
puts "AUDIO PAYLOAD PRIVATE AUDIT PASS: seven FIFOs, 64-bit snapshot and serial routes; serial settling calculation still required"
exit
