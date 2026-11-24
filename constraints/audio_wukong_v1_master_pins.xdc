# Optional FPGA-MASTER audio pin binding; PCM1808 MD1=MD0=0, FMT=0.
# JP2: 3=BCLK, 4=LRCK, 5=ADC DOUT, 6=DAC DIN, 7=ADC SCKI.
# Not read by the default SoC build. Complete timing/CDC constraints separately.
# Never connect these clock outputs to a PCM1808 configured as master.
set_property PACKAGE_PIN H21 [get_ports audio_bclk]
set_property PACKAGE_PIN H22 [get_ports audio_lrck]
set_property PACKAGE_PIN K21 [get_ports adc_din]
set_property PACKAGE_PIN J21 [get_ports dac_dout]
set_property PACKAGE_PIN H26 [get_ports audio_mclk]
set_property IOSTANDARD LVCMOS33 [get_ports {audio_bclk audio_lrck adc_din dac_dout audio_mclk}]
set_property DRIVE 4 [get_ports {audio_bclk audio_lrck dac_dout audio_mclk}]
set_property SLEW SLOW [get_ports {audio_bclk audio_lrck dac_dout audio_mclk}]
