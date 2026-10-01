#tmp: reopen spike checkpoint (M0 paths already false-pathed inside) and list worst paths per unique endpoint
set root [file normalize [file join [file dirname [info script]] ..]]
open_checkpoint $root/doc/tmp_spike.dcp
report_timing -delay_type max -max_paths 150 -nworst 1 -unique_pins -file $root/doc/tmp_spike_nom0_paths2.rpt
puts "==== REP DONE ===="
