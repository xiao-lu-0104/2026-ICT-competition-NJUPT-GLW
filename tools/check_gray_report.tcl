# Fail closed if report format/coverage changes or any skew constraint fails.
proc check_gray_report {path} {
  set fd [open $path r]
  set report [read $fd]
  close $fd
  set count [regexp -all -line {^Slack \(MET\)} $report]
  if {$count != 10 || [string first {VIOLATED} $report] >= 0} {
    error "Gray bus signoff failed: expected 10 passing constraints, got $count ($path)"
  }
  puts "GRAY SKEW SIGNOFF PASS: 10 constraints ($path)"
}
