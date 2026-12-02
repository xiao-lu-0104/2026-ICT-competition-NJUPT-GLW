# Read-only signoff for the general-coefficient serial candidate.
# Args: impl.dcp fw.bin fw128.mem output_dir
if {[llength $argv]!=4} {error "Expected checkpoint, binary, mem128, audit directory"}
lassign $argv checkpoint binary mem128 out
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize $out]
file mkdir $out
set_param general.maxThreads 4
open_checkpoint [file normalize $checkpoint]
report_timing_summary -file [file join $out timing.rpt]
foreach type {max min} {
    set p [get_timing_paths -delay_type $type -max_paths 1]
    if {![llength $p] || [get_property SLACK $p]<0} {error "Timing audit failed: $type"}
}
report_drc -file [file join $out drc.rpt]
if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error}]]} {error "DRC errors"}
report_cdc -details -file [file join $out cdc_details.rpt]
report_bus_skew -file [file join $out gray_bus_skew.rpt]
source [file join $root tools check_gray_report.tcl]
check_gray_report [file join $out gray_bus_skew.rpt]
source [file join $root tools check_bram_reset.tcl]
check_bram_reset $out
set cells [get_cells -hierarchical -filter {REF_NAME == RAMB36E1 && NAME =~ core_inst0/axi_sram_ctrl_inst0/*}]
if {[llength $cells]!=16} {error "Expected sixteen SRAM byte banks"}
set fd [open [file join $out ram_init.tsv] w]
foreach cell [lsort $cells] {
    foreach prop [lsort [list_property $cell]] {
        if {$prop eq "REF_NAME" || [regexp {^(INIT.*|SRVAL_.*|DO[AB]_REG|READ_WIDTH_.*|WRITE_WIDTH_.*|WRITE_MODE_.*|RAM_MODE|RAM_EXTENSION_.*|EN_ECC_.*|IS_.*INVERTED|RDADDR_COLLISION_HWCONFIG|SIM_COLLISION_CHECK|SIM_DEVICE)$} $prop]} {
            puts $fd [join [list [get_property NAME $cell] $prop [get_property $prop $cell]] "\t"]
        }
    }
}
close $fd
puts [exec python [file join $root tools check_audio_init.py] [file join $out ram_init.tsv] \
    [file normalize $binary] [file normalize $mem128] [file join $out firmware_init_audit.json]]
close_design
# The payload audit removes timing exceptions only in a separate analysis
# view, applies a publication budget, and never writes a checkpoint/bitstream.
set argv [list [file normalize $checkpoint] [file join $out payload]]
source [file join $root tools audit_fifo_payload.tcl]
