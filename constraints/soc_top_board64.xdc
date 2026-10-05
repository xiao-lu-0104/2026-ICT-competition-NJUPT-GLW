#soc_top_board64 (64-bit data plane) on QMTECH XC7A100T Wukong board V3
#clocks are generated inside clk_gen_dual64 from the 50 MHz oscillator:
#  M21 50 MHz -> MMCM -> clk 70 MHz (period 14.286) + clk_fast 126 MHz (period 7.937)
#  both generated clocks are derived automatically; only the source clock is constrained here.
create_clock -period 20.000 -name clk50 [get_ports clk50]

set_property PACKAGE_PIN M21 [get_ports clk50]      ;#50 MHz oscillator, IO_L12P_T1_MRCC_14
set_property IOSTANDARD LVCMOS33 [get_ports clk50]

set_property PACKAGE_PIN H7 [get_ports reset_n]     ;#push button, active low
set_property IOSTANDARD LVCMOS33 [get_ports reset_n]

set_property PACKAGE_PIN F3 [get_ports uart_rxd]    ;#CH340 TXD -> FPGA
set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]
set_property PACKAGE_PIN E3 [get_ports uart_txd]    ;#FPGA -> CH340 RXD
set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]

set_property PACKAGE_PIN G21 [get_ports lockup]     ;#LED1: steady low = CPU healthy
set_property IOSTANDARD LVCMOS33 [get_ports lockup]
