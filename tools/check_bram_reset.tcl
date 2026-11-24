# Structural signoff: asynchronous state must not drive BRAM address pins.
# No asynchronous reset source is allowed on address or enable/write-enable.
# No DRC waiver or reset-enable exception is installed.
proc check_bram_reset {out} {
  set fd [open [file join $out bram_reset_sources.tsv] w]
  puts $fd "ram\tgroup\tasynchronous_source\tclassification"
  set bad 0
  set rams [get_cells -hier -filter {REF_NAME == RAMB36E1}]
  if {![llength $rams]} {error "BRAM reset audit: no RAMB36 found"}
  foreach ram $rams {
    foreach group {address enable} {
      if {$group eq "address"} {set pat {REF_PIN_NAME =~ ADDR*}} else {set pat {REF_PIN_NAME =~ EN* || REF_PIN_NAME =~ WE*}}
      set pins [filter [get_pins -of_objects $ram -filter {DIRECTION == IN}] $pat]
      set sources [get_cells -quiet -of_objects [all_fanin -flat -startpoints_only -to $pins]]
      set async [filter $sources {REF_NAME == FDCE || REF_NAME == FDPE || REF_NAME == FDCPE}]
      foreach source $async {
        set classification unexpected
        incr bad
        puts $fd "$ram\t$group\t$source\t$classification"
      }
    }
  }
  close $fd
  puts "BRAM RESET AUDIT: [llength $rams] banks; unexpected=$bad"
  if {$bad} {error "BRAM address/control still has unreviewed asynchronous state"}
}
