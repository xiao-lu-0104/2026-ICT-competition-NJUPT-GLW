#tmp: parse a spike timing paths report - print worst slacks (dual-clock feasibility)
param([string]$f = "$PSScriptRoot\..\doc\tmp_spike_paths.rpt")
$r = Get-Content -Encoding UTF8 $f
$idx = @()
for ($i = 0; $i -lt $r.Count; $i++) { if ($r[$i] -match '^Slack \(') { $idx += $i } }
"paths total: $($idx.Count)"
$rows = @()
foreach ($s in $idx) {
  $blk = $r[$s..([Math]::Min($s + 6, $r.Count - 1))]
  $sl = 999.0
  if ($blk[0] -match '(-?\d+\.\d+)') { $sl = [double]$Matches[1] }
  $src = ("" + (($blk | Where-Object { $_ -match 'Source:' }) | Select-Object -First 1)).Trim()
  $dst = ("" + (($blk | Where-Object { $_ -match 'Destination:' }) | Select-Object -First 1)).Trim()
  $m0 = ($src -match 'm0_wrap' -or $dst -match 'm0_wrap')
  $rows += [pscustomobject]@{ Slack = $sl; M0 = $m0; S = $src; D = $dst }
}
"m0 paths: " + (($rows | Where-Object { $_.M0 }).Count)
"non-m0 paths: " + (($rows | Where-Object { -not $_.M0 }).Count)
$nm = $rows | Sort-Object Slack
"worst slack: " + $nm[0].Slack
"500th/max shown slack: " + $nm[$nm.Count-1].Slack
$nm | Select-Object -First 15 | ForEach-Object { "{0:N3} | {1} -> {2}" -f $_.Slack, ($_.S -replace 'Source:\s*', ''), ($_.D -replace 'Destination:\s*', '') }
