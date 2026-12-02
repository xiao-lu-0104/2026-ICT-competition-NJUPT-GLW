param(
  [ValidateSet('memory','fir','system','perf','audio','all')][string]$Suite = 'all',
  [string]$CaseFilter = '.*',
  [string]$RunTag = '',
  [string]$FirmwareMem = '',
  [int]$StreamSamples = 0,
  [ValidateSet(8192,12288)][int]$PrintBase = 8192,
  [switch]$ReuseSnapshot,
  [switch]$SchedAbTest,
  [switch]$AudioCommandsOnly,
  [switch]$AudioDmaCandidate,
  [string]$VivadoBin = 'D:\Xilinx\Vivado\2022.2\bin'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($RunTag -notmatch '^[A-Za-z0-9_]*$') { throw 'Invalid run tag' }
$outName = if ($RunTag) { "${Suite}_$RunTag" } else { $Suite }
$out = Join-Path $root "logs/wide_regression/$outName"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$src = @(
  'src/axi/dma6.v','src/axi/axi_sram_ctrl.v','src/axi/axi_merge64.v',
  'src/axi/ahb2axi.v','src/axi/axi2apb.v','src/axi/axi_crossbar.v',
  'src/axi/async_fifo.v','src/axi/axi_async_bridge.v','src/axi/fir_wrap.v',
  'src/axi/fir_sched.v',
  'src/uart/uart.v','src/soc/m0_wrap.v','src/soc/soc_top_dual64.v',
  'src/m0-Kernel/CORTEXM0INTEGRATION.v','src/m0-Kernel/cortexm0ds_logic.v',
  'src/sim/model/axi_ram.v'
)
$src += Get-ChildItem (Join-Path $root 'src/fir') -Filter '*.v' | ForEach-Object { $_.FullName }
$tests = @(
  @('memory','tb_async_fifo','async_fifo',@()), @('memory','tb_sram','sram',@()), @('memory','tb_sram64','sram64',@()),
  @('memory','tb_crossbar','crossbar',@()), @('memory','tb_merge64','merge64',@()), @('memory','tb_dma','dma32',@()),
  @('memory','tb_dma64','dma64',@()), @('memory','tb_dma_bw','bandwidth64',@()),
  @('memory','tb_dma_wide64','wide64',@()),
  @('memory','tb_dma_wide','wide128',@()),
  @('memory','tb_dma_wide','wide128_stall',@()),
  @('fir','tb_round_equivalence','round_equivalence',@()),
  @('fir','tb_fir_general','fir_general',@()),
  @('fir','tb_fir_wrap','fir32_wrap',@()), @('fir','tb_fir_pack','fir32_pack',@()),
  @('fir','tb_fir64','fir64',@()), @('fir','tb_fir64_dma','fir64_dma',@()),
  @('fir','tb_fir128_dma','fir128_dma',@()), @('fir','tb_fir128_sched','fir128_sched',@()), @('fir','tb_sched_unit','sched_unit',@()),
  @('fir','tb_fir_sched_ctrl','sched_ctrl',@()),
  @('fir','tb_fir_wrap_quad','wrap_quad',@()), @('fir','tb_quad_mini','quad_mini',@()),
  @('fir','tb_fir_quad','quad_cont',@()),
  @('system','tb_board_reset72','board_reset72',@()), @('system','tb_board_reset','board_reset',@()), @('system','tb_soc_top_dual64','soc64',@()),
  @('system','tb_soc_top_dual128','soc128',@()),
  @('system','tb_soc_top_dual128_sched','soc128_sched',@()),
  @('audio','tb_i2s_audio_io','i2s_audio',@()),
  @('audio','tb_uart_audio','uart_audio',@()),
  @('audio','tb_dma_audio_prefill','dma_audio_prefill',@()),
  @('audio','tb_audio_clock_gen','audio_clock_gen',@()),
  @('audio','tb_audio_status_snapshot','audio_status_snapshot',@()),
  @('audio','tb_fir_audio_owner','fir_audio_owner',@()),
  @('audio','tb_audio_quad_stream','audio_quad_stream',@()),
  @('audio','tb_audio_end_to_end','audio_end_to_end',@()),
  @('audio','tb_audio_master_end_to_end','audio_master_end_to_end',@()),
  @('perf','tb_soc_latency71','latency128_cpu71',@()),
  @('perf','tb_soc_general','general_cpu_uart',@()),
  @('perf','tb_soc_audio_smoke','audio_cpu_smoke',@()),
  @('perf','tb_soc_audio_uart','audio_uart_soc',@()),
  @('perf','tb_soc_latency72','latency128_cpu72',@()),
  @('perf','tb_soc_latency','latency128',@()),
  @('perf','tb_soc_perf','perf128',@()),
  @('perf','tb_soc_perf64','perf64',@()),
  @('perf','tb_soc_perf_corrupt','perf128_corrupt',@())
)
$selected = @($tests | Where-Object { (($Suite -eq 'all' -and $_[0] -ne 'perf') -or $_[0] -eq $Suite) -and $_[2] -match $CaseFilter })
if ($selected.Count -eq 0) { throw 'No test cases selected' }
if ($AudioCommandsOnly -and ($selected.Count -ne 1 -or $selected[0][2] -ne 'audio_uart_soc')) { throw 'AudioCommandsOnly requires the audio_uart_soc case alone' }
if ($AudioDmaCandidate -and ($Suite -ne 'memory' -or ($selected | Where-Object { $_[2] -notin @('wide64','wide128','wide128_stall') }))) { throw 'AudioDmaCandidate requires only native wide DMA cases' }
if ($AudioDmaCandidate -and $ReuseSnapshot) { throw 'AudioDmaCandidate requires a fresh compilation' }
if ($selected | Where-Object { $_[0] -eq 'audio' }) { $src += @('src/audio/uart_audio.v','src/audio/i2s_audio_io.v','src/audio/audio_quad_stream.v','src/audio/audio_clock_gen.v') }
if ($selected | Where-Object { $_[2] -eq 'audio_master_end_to_end' }) { $src += 'src/audio/i2s_audio_master_io.v' }
if ($selected | Where-Object { $_[2] -eq 'dma_audio_prefill' }) { $src += 'src/audio/dma6_audio.v' }
if ($selected | Where-Object { $_[2] -in @('fir_audio_owner','audio_status_snapshot') }) { $src += @('src/audio/fir_wrap_audio.v','src/audio/audio_status_snapshot.v') }
if ($selected | Where-Object { $_[2] -eq 'audio_cpu_smoke' }) { $src += @('src/audio/uart_audio.v','src/audio/soc_top_audio.v','src/audio/fir_wrap_audio.v','src/audio/audio_status_snapshot.v','src/audio/i2s_audio_master_io.v','src/audio/audio_quad_stream.v') }
if ($selected | Where-Object { $_[2] -eq 'audio_uart_soc' }) { $src += @('src/audio/uart_audio.v','src/audio/soc_top_audio.v','src/audio/fir_wrap_audio.v','src/audio/audio_status_snapshot.v','src/audio/i2s_audio_master_io.v','src/audio/audio_quad_stream.v','src/audio/soc_board_audio.v','src/audio/audio_clock_gen.v','src/soc/clk_gen_dual64_130.v') }
if ($AudioDmaCandidate -or ($selected | Where-Object { $_[2] -in @('audio_uart_soc','audio_cpu_smoke') })) { $src += 'src/audio/dma6_audio.v' }
if ($selected | Where-Object { $_[2] -match '^board_reset' }) { $src += @('src/soc/soc_top_board64.v','src/soc/clk_gen_dual64_130.v') }
if ($selected | Where-Object { $_[2] -eq 'round_equivalence' }) { $src += @('src/sim/model/fixed_round_shift_saturate_legacy.v','src/sim/model/fixed_round_shift_saturate_p10_candidate.v') }
if ($Suite -eq 'perf' -and !$FirmwareMem) { throw 'Perf tests require a -PerfTest firmware image via -FirmwareMem' }
$tops = @($selected | ForEach-Object { $_[1] } | Select-Object -Unique)
$testFiles = @{ tb_soc_latency71='tb_soc_perf'; tb_soc_latency72='tb_soc_perf'; tb_board_reset72='tb_board_reset'; tb_soc_latency='tb_soc_perf'; tb_dma_wide64='tb_dma_wide'; tb_soc_top_dual128='tb_soc_top_dual64'; tb_soc_top_dual128_sched='tb_soc_top_dual64'; tb_soc_perf64='tb_soc_perf'; tb_soc_perf_corrupt='tb_soc_perf'; tb_fir128_sched='tb_fir128_dma' }
$src += $tops | ForEach-Object {
  $testFile = if ($testFiles.ContainsKey($_)) { $testFiles[$_] } else { $_ }
  "src/sim/$testFile.v"
} | Select-Object -Unique
$files = @($src | ForEach-Object { if ([IO.Path]::IsPathRooted($_)) { $_ } else { Join-Path $root $_ } } | Select-Object -Unique)
$glbl = Join-Path $VivadoBin '../data/verilog/src/glbl.v'
$files += [IO.Path]::GetFullPath($glbl)
$runtimeFiles = @()
if ($selected | Where-Object { $_[0] -in @('system','perf') }) {
  if ($FirmwareMem) { $FirmwareMem = [IO.Path]::GetFullPath((Join-Path $root $FirmwareMem)) }
  else { $FirmwareMem = Join-Path $root 'src/firmware/fw.mem' }
  $firmwareRows = @(Get-Content -LiteralPath $FirmwareMem | Where-Object { $_.Trim() })
  if (!$firmwareRows.Count -or @($firmwareRows | Where-Object { $_.Trim() -notmatch '^[0-9A-Fa-f]{8}$' }).Count) {
    throw 'CPU simulation requires 32-bit fw.mem rows; the testbench packs them for the selected bus width'
  }
  $runtimeFiles += $FirmwareMem
}
if ($selected | Where-Object { $_[2] -in @('quad_cont','audio_end_to_end','audio_master_end_to_end','fir_audio_owner') }) {
  $runtimeFiles += @('coeff.hex','input.hex','expect.hex') | ForEach-Object {
    Join-Path $root "src/sim/vec_fir/$_"
  }
}
if ($selected | Where-Object { $_[2] -eq 'quad_mini' }) {
  $runtimeFiles += Join-Path $root 'src/sim/vec_fir/wrap_feed.hex'
}
# Record the exact inputs before compilation, so a previous successful snapshot
# cannot be mistaken for validation of subsequently edited RTL.
if ($ReuseSnapshot) {
  $previous = Get-Content (Join-Path $out 'sources.json') -Raw | ConvertFrom-Json
  if ([bool]$previous.audio_dma_candidate -ne [bool]$AudioDmaCandidate) { throw 'Snapshot DMA compile profile differs' }
  foreach ($sourceFile in $files) {
    $recorded = @($previous.sources | Where-Object { $_.path -eq $sourceFile })
    if ($recorded.Count -ne 1 -or $recorded[0].sha256 -ne (Get-FileHash -LiteralPath $sourceFile -Algorithm SHA256).Hash) {
      throw "Snapshot source changed or missing: $sourceFile"
    }
  }
  foreach ($testCase in $selected) {
    $snap = $testCase[2]
    if (!(Test-Path (Join-Path $out "xsim.dir/$snap/xsimk.exe")) -or
        (Get-Content (Join-Path $out "$snap.elab.log") -Raw) -notmatch 'Built simulation snapshot') {
      throw "No completed snapshot for $snap"
    }
  }
}
$manifest = [ordered]@{
  captured_at = (Get-Date).ToString('o')
  suite = $Suite
  cases = @($selected | ForEach-Object { $_[2] })
  reused_snapshot = [bool]$ReuseSnapshot
  audio_dma_candidate = [bool]$AudioDmaCandidate
  audio_commands_only = [bool]$AudioCommandsOnly
  sources = @(@($files) + @($runtimeFiles) | Select-Object -Unique | ForEach-Object {
    [ordered]@{ path = $_; sha256 = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash }
  })
}
$manifest | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $out 'sources.json') -Encoding UTF8
Push-Location $out
try {
  if (!$ReuseSnapshot) {
    $compileFlags = @()
    if ($AudioDmaCandidate) { $compileFlags += @('-d','DMA_AUDIO_CANDIDATE') }
    & (Join-Path $VivadoBin 'xvlog.bat') @compileFlags @files *> compile.log
    if ($LASTEXITCODE -ne 0) { Get-Content compile.log -Tail 35; throw 'Compilation failed' }
  }
  foreach ($testCase in $selected) {
    $top = $testCase[1]; $snap = $testCase[2]; $extra = $testCase[3]
    Write-Output "RUN $snap"
    if (!$ReuseSnapshot) {
      & (Join-Path $VivadoBin 'xelab.bat') $top glbl -L unisims_ver -timescale 1ns/1ps -mt 4 -s $snap @extra *> "$snap.elab.log"
      if ($LASTEXITCODE -ne 0) {
        $elabText = Get-Content "$snap.elab.log" -Raw
        if ($elabText -match 'Built simulation snapshot' -and
            $elabText -match 'Could not remove the obj directory' -and $elabText -notmatch 'ERROR:') {
          Write-Output "NOTE $snap`: snapshot built; Windows locked a temporary obj file. Validating with xsim."
        } else { Get-Content "$snap.elab.log" -Tail 35; throw "Elaboration failed: $snap" }
      }
    }
    $simArgs = @($snap,'-runall')
    if ($SchedAbTest) { $simArgs += @('-testplusarg','ab_test') }
    if ($snap -eq 'quad_cont') { $simArgs += @('-testplusarg','cont') }
    if ($snap -eq 'wide128_stall') { $simArgs += @('-testplusarg','stall') }
    if ($testCase[0] -in @('system','perf')) {
      if ($AudioCommandsOnly) { $simArgs += @('-testplusarg','audio_commands_only') }
      $simArgs += @('-testplusarg',"fw=$FirmwareMem",'-testplusarg',"print_base=$PrintBase")
      if ($StreamSamples) { $simArgs += @('-testplusarg',"stream_samples=$StreamSamples") }
    }
    # Windows batch CALL treats '=' as an argument separator. Let XSim parse
    # a response file so fw=... and stream_samples=... reach $value$plusargs intact.
    $simArgs | ForEach-Object { '"' + $_.Replace('\','/').Replace('"','\"') + '"' } |
      Set-Content "$snap.args" -Encoding ASCII
    & (Join-Path $VivadoBin 'xsim.bat') -f "$snap.args" *> "$snap.sim.log"
    if ($LASTEXITCODE -ne 0) { Get-Content "$snap.sim.log" -Tail 35; throw "Simulation failed: $snap" }
    $result = Get-Content "$snap.sim.log" -Raw
    $failureText = $result
    if ($snap -eq 'perf128_corrupt') {
      # Only this exact, expected software verification failure is permitted;
      # the testbench must independently confirm injection and a clean abort.
      $failureText = $result -replace '(?m)^  BURST1 \(single\)  FAIL\r?$', ''
    }
    if ($failureText -match '\bFAIL\b|\bMISMATCH\b|\bTIMEOUT\b|Fatal:|ERROR:' -or $result -notmatch 'ALL PASS') {
      Get-Content "$snap.sim.log" -Tail 40
      throw "Missing pass marker or test failure: $snap"
    }
    Select-String -Path "$snap.sim.log" -Pattern '\[BW\]|cyc=|STREAM cyc|ALL PASS|\[perf\]' | ForEach-Object { $_.Line }
  }
  Write-Output "WIDE REGRESSION ALL PASS: $($selected.Count) cases"
} finally { Pop-Location }
