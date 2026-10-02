#soc_top on QMTECH XC7A100T Wukong board V3 (device xc7a100tfgg676-2)
#pin sources: official board package Test01_led_key / Test05_usb_uart_CH340N
#
#clock plan (report appendix G):
#  bring-up: the 50 MHz board oscillator is wired straight into the design
#            (uart.v P_CLK_FRE parameter selects the divisor, 50 MHz -> DIV 434)
#  optional: insert clk_gen_70m (MMCME2_BASE 50 -> 70) and use period 14.286 below
#  optional dual-clock stage: two MMCMs (50 -> 70 / 130), see soc_top_dual flow

create_clock -period 20.000 -name clk [get_ports clk]

set_property PACKAGE_PIN M21 [get_ports clk]        ;#50 MHz oscillator, IO_L12P_T1_MRCC_14
set_property IOSTANDARD LVCMOS33 [get_ports clk]

set_property PACKAGE_PIN H7 [get_ports reset_n]     ;#push button, active low
set_property IOSTANDARD LVCMOS33 [get_ports reset_n]

set_property PACKAGE_PIN F3 [get_ports uart_rxd]    ;#CH340 TXD -> FPGA
set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]
set_property PACKAGE_PIN E3 [get_ports uart_txd]    ;#FPGA -> CH340 RXD
set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]

set_property PACKAGE_PIN G21 [get_ports lockup]     ;#LED1: steady low = CPU healthy
set_property IOSTANDARD LVCMOS33 [get_ports lockup]
