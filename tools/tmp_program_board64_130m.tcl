# Program doc/wukong/soc_top_board64_130m.bit onto the board via JTAG.
# usage:  D:\Xilinx\Vivado\2022.2\bin\vivado.bat -mode batch -source tools/tmp_program_board64_130m.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices] 0]
puts "device: $dev"
set_property PROGRAM.FILE $root/doc/wukong/soc_top_board64_130m.bit $dev
program_hw_devices $dev
refresh_hw_device $dev
close_hw_target
close_hw_manager
puts "programmed OK: $root/doc/wukong/soc_top_board64_130m.bit"
