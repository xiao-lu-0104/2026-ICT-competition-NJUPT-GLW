# Optional PCM1808 MASTER-mode pin binding ONLY. Not included by default.
# Source: doc/wukong/V1原理图.pdf, pages 1/2 (U1L/U1D and JP2).
# External oscillator supplies ADC SCKI; ADC drives BCLK/LRCK.
# Do NOT use this clock direction when the FPGA is the I2S master.
# Complete clocks, input/output delays, CDC/Gray/payload constraints separately.
set_property PACKAGE_PIN H21 [get_ports audio_bclk]
set_property PACKAGE_PIN H22 [get_ports audio_lrck]
set_property PACKAGE_PIN K21 [get_ports adc_din]
set_property PACKAGE_PIN J21 [get_ports dac_dout]
set_property IOSTANDARD LVCMOS33 [get_ports {audio_bclk audio_lrck adc_din dac_dout}]
set_property DRIVE 4 [get_ports dac_dout]
set_property SLEW SLOW [get_ports dac_dout]
