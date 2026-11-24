# Post-synthesis constraints for the FPGA-master SoC audio candidate.
# Audio logic uses MCLK+enables. BCLK is a forwarded output clock only.
create_generated_clock -name audio_bclk_logic -source [get_pins audio_clock/mclk_buf/O] \
  -divide_by 4 [get_pins audio_clock/bclk_buf/O]
create_generated_clock -name audio_bclk_out -source [get_pins audio_clock/bclk_buf/O] \
  -divide_by 1 [get_ports audio_bclk]
create_generated_clock -name audio_mclk_out -source [get_pins audio_clock/mclk_forward/C] \
  -divide_by 1 [get_ports audio_mclk]
set cpu [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT0]]
set fast [get_clocks -of_objects [get_pins clkgen_inst0/mmcm_inst0/CLKOUT1]]
set audio [get_clocks -of_objects [get_pins audio_clock/mmcm/CLKOUT0]]
set_clock_groups -asynchronous -group $cpu -group $fast \
  -group [concat $audio [get_clocks {audio_bclk_logic audio_bclk_out audio_mclk_out}]]
# PCM1808 slave: falling BCLK -> DOUT -10..40ns, plus +/-5ns wiring budget.
set_input_delay -clock audio_bclk_out -clock_fall -max 45.000 [get_ports adc_din]
set_input_delay -clock audio_bclk_out -clock_fall -min -15.000 [get_ports adc_din]
# DATA is oversampled by two ASYNC_REG MCLK flops before the sample enable.
# Only the FIRST synchronizer input has an asynchronous setup/hold exception.
# Its physical port-to-D route is separately bounded in the private audit.
set_false_path -from [get_ports adc_din] -to [get_pins core_inst0/audio_io/adc_s1_reg/D]
# Engineering IO budgets: LRCK setup50/hold10ns for the ADC, with margin.
# The same conservative setup50/hold20ns budget is used for DAC DIN.
# These are design budgets, not an additional vendor timing specification.
set_output_delay -clock audio_bclk_out -max 55.000 [get_ports {audio_lrck dac_dout}]
set_output_delay -clock audio_bclk_out -min -25.000 [get_ports {audio_lrck dac_dout}]
# Conservative short-wire demonstration envelope; not a measured load.
set_load 20.000 [get_ports {audio_mclk audio_bclk audio_lrck dac_dout}]
# Human reset and idle UART are asynchronous external interfaces, as in L054.
set_false_path -from [get_ports {reset_n uart_rxd}]
set_false_path -to [get_ports {uart_txd lockup}]
# The audio-only UART uses a two-register input synchronizer and a separate
# second-stage history register for edge detection; stage one has no FSM fanout.
set uart_sync [get_cells -hier -filter {NAME =~ core_inst0/uart_inst0/rxd_sync_reg* && IS_PRIMITIVE == 1}]
if {[llength $uart_sync]!=2} {error "UART synchronizer width changed"}
set_property ASYNC_REG TRUE $uart_sync
source [file join $root constraints axi_fifo_gray.tcl]
set audio_gray_groups 0
foreach fifo {capture_fifo playback_fifo} {
  set base core_inst0/audio_io/$fifo
  foreach sync {wgray_rq1 rgray_wq1} {
    set cells [get_cells -hier -filter "NAME =~ ${base}/${sync}_reg*"]
    if {[llength $cells]!=5} {error "Audio Gray group width changed: $base/$sync"}
    set dst [get_pins -of_objects $cells -filter {REF_PIN_NAME == D}]
    set src [get_pins -leaf -of_objects [get_nets -of_objects $dst] -filter {DIRECTION == OUT}]
    if {[llength $src]!=5} {error "Audio Gray sources missing"}
    set src_cells [get_cells -of_objects $src]
    foreach pin $src {if {[get_property REF_PIN_NAME $pin] ne "Q"} {error "Non-registered Gray source"}}
    set sc [get_clocks -of_objects [get_pins -of_objects $src_cells -filter {REF_PIN_NAME == C}]]
    set dc [get_clocks -of_objects [get_pins -of_objects $cells -filter {REF_PIN_NAME == C}]]
    if {[llength $sc]!=1 || [llength $dc]!=1} {error "Audio Gray clocks ambiguous"}
    set bound [expr {floor(800.0*min([get_property PERIOD $sc],[get_property PERIOD $dc]))/1000.0}]
    set_bus_skew $bound -from [get_pins -of_objects $src_cells -filter {REF_PIN_NAME == C}] -to $dst
    incr audio_gray_groups
  }
}
if {$audio_gray_groups!=4} {error "Incomplete audio Gray coverage"}
