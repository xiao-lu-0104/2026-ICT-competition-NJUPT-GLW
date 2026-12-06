# Program the volatile FPGA configuration over JTAG. No SPI flash is written.
# Usage in Vivado Tcl: set argv [list E:/path/to/design.bit]; source tools/program_fpga.tcl
if {[llength $argv] < 1 || [llength $argv] > 2} {
  error "Usage: program_fpga.tcl <bitstream> ?target-pattern?"
}
set bitfile [file normalize [lindex $argv 0]]
if {![file isfile $bitfile] || [file extension $bitfile] ne ".bit"} {error "Missing .bit file: $bitfile"}
open_hw_manager
connect_hw_server
set pattern "*"
if {[llength $argv] == 2} {set pattern [lindex $argv 1]}
set targets [get_hw_targets $pattern]
if {[llength $targets] != 1} {error "Expected one matching JTAG target; pass an explicit target pattern"}
current_hw_target [lindex $targets 0]
set_property PARAM.FREQUENCY 3000000 [current_hw_target]
open_hw_target
set devices [get_hw_devices -filter {PART =~ xc7a100t*}]
if {[llength $devices] != 1} {error "Expected one XC7A100T FPGA"}
set dev [lindex $devices 0]
current_hw_device $dev
set_property PROGRAM.FILE $bitfile $dev
program_hw_devices $dev
refresh_hw_device $dev
puts "PROGRAMMED: $bitfile (volatile JTAG configuration)"
