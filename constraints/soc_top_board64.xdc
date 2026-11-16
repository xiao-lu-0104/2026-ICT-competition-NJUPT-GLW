#soc_top_board64 (64-bit data plane) on QMTECH XC7A100T Wukong board V1
#clocks are generated inside clk_gen_dual64 from the 50 MHz oscillator:
#  M22 50 MHz -> MMCM -> clk 70 MHz (period 14.286) + clk_fast 126 MHz (period 7.937)
#  both generated clocks are derived automatically; only the source clock is constrained here.
#V1 note (2026-10-07): this user's board is V1 generation -- sys_clk = M22 (M21 is
#dead on V1).  M22 is the N side of a differential clock pair, so the non-dedicated
#route must be allowed explicitly (same as the official V1 example does).
create_clock -period 20.000 -name clk50 [get_ports clk50]

set_property PACKAGE_PIN M22 [get_ports clk50]      ;#50 MHz oscillator (V1), IO_L12N_T1_MRCC_14
set_property IOSTANDARD LVCMOS33 [get_ports clk50]
#IBUF insertion occurs during synthesis; avoid an empty-object warning while
#Vivado applies the early RTL constraints. The build also sets the actual net after synthesis.
if {[llength [get_nets -quiet {clk50_IBUF}]]} {
  set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets {clk50_IBUF}]
}

set_property PACKAGE_PIN H7 [get_ports reset_n]     ;#push button, active low
set_property IOSTANDARD LVCMOS33 [get_ports reset_n]

set_property PACKAGE_PIN F3 [get_ports uart_rxd]    ;#USB-UART bridge TXD -> FPGA (same on V1/V3)
set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]
set_property PACKAGE_PIN E3 [get_ports uart_txd]    ;#FPGA -> bridge RXD (same on V1/V3)
set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]

set_property PACKAGE_PIN H6 [get_ports lockup]      ;#LED (V1 led_1[0]): steady low = CPU healthy
set_property IOSTANDARD LVCMOS33 [get_ports lockup]
