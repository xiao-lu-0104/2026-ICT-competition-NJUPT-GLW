# Post-synthesis Gray-bus physical constraints for the five-channel AXI bridge.
# Bus skew is checked independently of asynchronous clock-group exceptions.
# Resolve actual fanin: synthesis may merge the Gray MSB with a binary pointer FF.
set gray_bus_count 0
set gray_bit_count 0
foreach channel {u_aw u_w u_b u_ar u_r} {
  set base core_inst0/axi_async_bridge_inst0/$channel
  foreach sync {wgray_rq1 rgray_wq1} {
    set dst_cells [get_cells -hier -filter "NAME =~ ${base}/${sync}_reg*"]
    set expected 4
    if {$channel in {u_w u_r}} {set expected 5}
    if {[llength $dst_cells] != $expected} {
      error "Gray constraint: $base/$sync expected $expected bits, got [llength $dst_cells]"
    }
    set dst [get_pins -of_objects $dst_cells -filter {REF_PIN_NAME == D}]
    set src [get_pins -leaf -of_objects [get_nets -of_objects $dst] -filter {DIRECTION == OUT}]
    if {[llength $src] != $expected} {error "Gray constraint: unexpected source count at $base/$sync"}
    foreach pin $src {
      if {[get_property REF_PIN_NAME $pin] ne "Q"} {error "Gray source is not registered: $pin"}
    }
    set src_cells [get_cells -of_objects $src]
    set src_clocks [get_clocks -of_objects [get_pins -of_objects $src_cells -filter {REF_PIN_NAME == C}]]
    set dst_clocks [get_clocks -of_objects [get_pins -of_objects $dst_cells -filter {REF_PIN_NAME == C}]]
    if {[llength $src_clocks] != 1 || [llength $dst_clocks] != 1} {error "Gray constraint: ambiguous clocks"}
    set period [expr {min([get_property PERIOD $src_clocks], [get_property PERIOD $dst_clocks])}]
    # 20% guard against transitions from successive source cycles overtaking.
    set bound [expr {floor(800.0 * $period) / 1000.0}]
    set_bus_skew $bound -from [get_pins -of_objects $src_cells -filter {REF_PIN_NAME == C}] -to $dst
    puts "GRAY_BUS $base/$sync bits=$expected bound_ns=$bound sources=$src"
    incr gray_bus_count
    incr gray_bit_count $expected
  }
}
if {$gray_bus_count != 10 || $gray_bit_count != 44} {error "Incomplete Gray bus coverage"}
puts "GRAY COVERAGE PASS: $gray_bus_count buses / $gray_bit_count bits"
