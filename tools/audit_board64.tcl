# Read-only diagnostics for a routed board checkpoint. Does not rebuild or program the FPGA.
# Usage: vivado -mode batch -source tools/audit_board64.tcl
# Optional: -tclargs <checkpoint.dcp> <output-directory>
set root [file normalize [file join [file dirname [info script]] ..]]
set checkpoint [file join $root doc wukong board64_130m_impl.dcp]
set outdir [file join $root logs board64_audit]
if {[llength $argv] > 0} { set checkpoint [file normalize [lindex $argv 0]] }
if {[llength $argv] > 1} { set outdir [file normalize [lindex $argv 1]] }
if {![file exists $checkpoint]} { error "Checkpoint not found: $checkpoint" }
file mkdir $outdir
open_checkpoint $checkpoint

report_timing_summary -file [file join $outdir timing_summary.rpt]
report_utilization -hierarchical -hierarchical_depth 4 -file [file join $outdir utilization.rpt]
report_timing -delay_type max -max_paths 30 -nworst 1 -file [file join $outdir worst_setup.rpt]
report_timing -delay_type min -max_paths 10 -nworst 1 -file [file join $outdir worst_hold.rpt]

set summary [open [file join $outdir paths.tsv] w]
puts $summary "clock\tslack_ns\tstartpoint\tendpoint"
set clock_idx 0
foreach clock [get_clocks] {
    set paths [get_timing_paths -quiet -delay_type max -group $clock -max_paths 20 -nworst 1]
    if {[llength $paths] == 0} { continue }
    incr clock_idx
    report_timing -delay_type max -group $clock -max_paths 20 -nworst 1 \
        -file [file join $outdir clock_${clock_idx}_setup.rpt]
    foreach path $paths {
        puts $summary "$clock\t[get_property SLACK $path]\t[get_property STARTPOINT_PIN $path]\t[get_property ENDPOINT_PIN $path]"
    }
}
close $summary

# Keep supplementary reports independent: a missing optional report must be visible,
# but must not hide the timing and resource results already generated above.
set status [open [file join $outdir supplementary_status.txt] w]
foreach {name command} {
    cdc {report_cdc -details}
    clock_interaction {report_clock_interaction}
    exceptions {report_exceptions -summary}
    bus_skew {report_bus_skew}
    high_fanout {report_high_fanout_nets -max_nets 30}
} {
    if {[catch {eval $command -file [list [file join $outdir ${name}.rpt]]} message]} {
        puts $status "$name: FAILED: $message"
        puts "AUDIT supplementary report $name failed: $message"
    } else {
        puts $status "$name: OK"
    }
}
close $status
puts "AUDIT DONE: $outdir"
