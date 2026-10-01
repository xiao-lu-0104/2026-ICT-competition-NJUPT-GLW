#tmp: per-module worst slack from a spike timing paths report
param([string]$f = "$PSScriptRoot\..\doc\tmp_spike_nom0_paths.rpt")
$r = Get-Content -Encoding UTF8 $f
$idx = @()
for ($i = 0; $i -lt $r.Count; $i++) { if ($r[$i] -match '^Slack \(') { $idx += $i } }
$rows = @()
foreach ($s in $idx) {
  $blk = $r[$s..([Math]::Min($s + 6, $r.Count - 1))]
  $sl = 999.0
  if ($blk[0] -match '(-?\d+\.\d+)') { $sl = [double]$Matches[1] }
  $src = ("" + (($blk | Where-Object { $_ -match 'Source:' }) | Select-Object -First 1)).Trim()
  $src = $src -replace '^\s*Source:\s*', ''
  $rows += [pscustomobject]@{ Slack = $sl; S = $src }
}
"paths: $($rows.Count)"
$rows | Group-Object { ($_.S -split '/')[0] } | Sort-Object Name | ForEach-Object {
  $min = ($_.Group | Sort-Object Slack | Select-Object -First 1)
  "{0,-24} n={1,-4} worst={2:N3}" -f $_.Name, $_.Count, $min.Slack
}
"== distinct worst slacks =="
$rows | Sort-Object Slack | Select-Object -ExpandProperty Slack -Unique | Select-Object -First 8
