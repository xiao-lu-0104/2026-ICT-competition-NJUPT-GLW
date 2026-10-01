#tmp: on the cascade=4 checkpoint (M0 already false-pathed), inspect DMA worst path and FIR remaining margins
set root [file normalize [file join [file dirname [info script]] ..]]
open_checkpoint $root/doc/tmp_spike.dcp
report_timing -delay_type max -from [get_cells -hierarchical -filter {NAME =~ *dma6_inst0*}] -max_paths 3 -nworst 1 -unique_pins -file $root/doc/tmp_report_dma.rpt
report_timing -delay_type max -from [get_cells -hierarchical -filter {NAME =~ *fir_wrap_inst0*}] -max_paths 5 -nworst 1 -unique_pins -file $root/doc/tmp_report_fir.rpt
report_timing -delay_type max -to [get_cells -hierarchical -filter {NAME =~ *fir_wrap_inst0*}] -max_paths 5 -nworst 1 -unique_pins -file $root/doc/tmp_report_fir_in.rpt
puts "==== REP3 DONE ===="
