#diag_board64 : bench diagnostic bit for the Wukong board serial bring-up
#  led_lock (G21) = MMCM locked; led_alive (G20) = 50 MHz heartbeat;
#  uart (F3/E3) = 'U' pattern + echo probe.
create_clock -period 20.000 -name clk50 [get_ports clk50]

set_property PACKAGE_PIN M21 [get_ports clk50]      ;#50 MHz oscillator
set_property IOSTANDARD LVCMOS33 [get_ports clk50]

set_property PACKAGE_PIN H7 [get_ports reset_n]     ;#SW2/KEY0, active low
set_property IOSTANDARD LVCMOS33 [get_ports reset_n]

set_property PACKAGE_PIN F3 [get_ports uart_rxd]    ;#USB bridge TXD -> FPGA
set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]
set_property PACKAGE_PIN E3 [get_ports uart_txd]    ;#FPGA -> USB bridge RXD
set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]

set_property PACKAGE_PIN G21 [get_ports led_lock]   ;#user LED
set_property IOSTANDARD LVCMOS33 [get_ports led_lock]
set_property PACKAGE_PIN G20 [get_ports led_alive]  ;#user LED
set_property IOSTANDARD LVCMOS33 [get_ports led_alive]
