#tmp: quad FIR core (plan b3: matched pre/post tree registers) resource/timing check at 130 MHz
set root [file normalize [file join [file dirname [info script]] ..]]

read_verilog [list \
  $root/src/fir/fir_dsp.v \
  $root/src/fir/fixed_round_shift_saturate.v \
  $root/src/fir/signed_saturate_resize.v \
  $root/src/fir/float_to_fixed_pipeline.v \
  $root/src/fir/fixed_to_float_pipeline.v \
  $root/src/fir/filt_fir_fixed_core_quad.v \
  $root/src/fir/filt_fir_fixed_core_dual.v \
  $root/src/fir/filt_fir_fixed_core.v \
  $root/src/fir/filt_fir.v \
]

synth_design -top filt_fir -part xc7a100tfgg676-2 \
  -generic P_SAMPLES_PER_CLK=4 -generic P_NUMERIC_MODE=0 \
  -generic P_DATA_FRAC_BITS=15 -generic P_COEFF_FRAC_BITS=15 -generic P_OUTPUT_FRAC_BITS=15

create_clock -period 7.692 -name clk [get_ports iw_clk]

report_utilization -file $root/doc/wukong/quad_b3_util.rpt
report_timing_summary -file $root/doc/wukong/quad_b3_timing.rpt

opt_design
place_design
route_design
phys_opt_design -directive AggressiveExplore

write_checkpoint -force $root/doc/wukong/quad_b3_impl.dcp
report_timing_summary -file $root/doc/wukong/quad_b3_timing_impl.rpt
report_utilization -file $root/doc/wukong/quad_b3_util_impl.rpt

puts "==== QUAD b3 SYNTH+IMPL DONE ===="
