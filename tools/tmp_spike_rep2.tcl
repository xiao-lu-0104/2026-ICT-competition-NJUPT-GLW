#tmp: reopen spike checkpoint, additionally false-path FIR, report worst of the REST
set root [file normalize [file join [file dirname [info script]] ..]]
open_checkpoint $root/doc/tmp_spike.dcp
set_false_path -from [get_cells -hierarchical -filter {NAME =~ *fir_wrap_inst0*}]
set_false_path -to   [get_cells -hierarchical -filter {NAME =~ *fir_wrap_inst0*}]
report_timing -delay_type max -max_paths 120 -nworst 1 -unique_pins -file $root/doc/tmp_spike_nofir_paths.rpt
report_timing_summary -file $root/doc/tmp_spike_nofir_timing.rpt
puts "==== REP2 DONE ===="
