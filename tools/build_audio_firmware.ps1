param(
  [string]$OutDir = 'logs/firmware_native504',
  [ValidateRange(1000000,80000000)][int]$CpuHz = 70270270,
  [ValidateRange(4,508)][int]$StreamSamples = 504,
  [switch]$PerfTest,
  [switch]$LatencyTest,
  [switch]$AudioSelfTest,
  [switch]$SchedTest,
  [switch]$SchedDemo,
  [switch]$SchedAbTest,
  [switch]$SimPrintOnly,
  [ValidateSet(8192,12288)][int]$PrintBase = 8192,
  [ValidateSet(512,8192)][int]$PerfBytes = 8192
)
$ErrorActionPreference = 'Stop'
if ($SchedDemo -or $SchedTest -or $SchedAbTest) { throw 'Audio candidate requires scheduler disabled' }
if ($LatencyTest -and ($PerfTest -or $SchedTest -or $SchedDemo -or $SchedAbTest)) { throw 'LatencyTest must be a separate firmware mode' }
if ($StreamSamples % 4) { throw 'Stream samples must be a multiple of four' }
if (!$PerfTest -and $PerfBytes -ne 8192) { throw 'Short-copy mode is only allowed with -PerfTest' }
$root = Split-Path $PSScriptRoot -Parent
$fw = Join-Path $root 'src/firmware'
$out = [IO.Path]::GetFullPath((Join-Path $root $OutDir))
New-Item -ItemType Directory -Force -Path $out | Out-Null
$elf = Join-Path $out 'fw.elf'
$bin = Join-Path $out 'fw.bin'
$argsGcc = @('-mcpu=cortex-m0','-mthumb','-Os','-flto','-Wall','-Wextra',
  '-ffunction-sections','-fdata-sections','-ffreestanding','-nostdlib','-nostartfiles',
  '-T',(Join-Path $fw 'link.ld'),"-I$fw","-I$fw/fir_hw","-I$fw/dma_hw",
  "-DFW_CPU_HZ=$CpuHz","-DFW_STREAM_SAMPLES=$StreamSamples",
  "-DFW_PRINT_BASE=$PrintBase", "-Wl,--defsym=__fw_limit=$PrintBase",
  '-Wl,--gc-sections,--no-warn-rwx-segments',"-Wl,-Map=$out/fw.map")
if ($AudioSelfTest) { $argsGcc += @('-DFW_AUDIO_SELFTEST','-Wno-unused-function') }
if ($LatencyTest) { $argsGcc += @('-DFW_LATENCY_ONLY','-Wno-unused-function') }
if ($PerfTest) { $argsGcc += @('-DFW_PERF_ONLY','-DFW_SIM_PRINT_ONLY',"-DFW_PERF_BYTES=$PerfBytes") }
if ($SchedTest) { $argsGcc += @('-DFW_SCHED_SELFTEST') }
if ($SchedTest -or $SchedDemo -or $SchedAbTest) { $argsGcc += @('-DFW_ENABLE_SCHED') }
if ($SchedAbTest) { $argsGcc += @('-DFW_SCHED_AB_ONLY','-DFW_SIM_PRINT_ONLY','-Wno-unused-function') }
if ($SimPrintOnly) { $argsGcc += @('-DFW_SIM_PRINT_ONLY') }
$inputs = @('startup.s','fir_hw/fir_demo.c','fir_hw/fir_latency.c','fir_hw/fir_stream.c','dma_hw/dma_demo.c') |
  ForEach-Object { Join-Path $fw $_ }
$inputs += Join-Path $root 'src/audio/main_audio_2k.c'
& arm-none-eabi-gcc @argsGcc @inputs -o $elf -lgcc
if ($LASTEXITCODE -ne 0) { throw 'Firmware compilation/link failed' }
& arm-none-eabi-objcopy -O binary $elf $bin
if ($LASTEXITCODE -ne 0) { throw 'objcopy failed' }
& arm-none-eabi-size $elf
if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $bin).Length -gt $PrintBase) {
  throw 'Firmware exceeds the selected print-buffer boundary'
}
foreach ($width in @(32,64,128)) {
  $name = if ($width -eq 32) { 'fw.mem' } else { "fw$width.mem" }
  & python (Join-Path $root 'tools/bin2mem_wide.py') $bin (Join-Path $out $name) --width $width
  if ($LASTEXITCODE -ne 0) { throw "Memory image conversion failed ($width)" }
}
$audioMain = Get-Item (Join-Path $root 'src/audio/main_audio_2k.c')
$sourceFiles = @(Get-ChildItem $fw -Recurse -File | Where-Object { $_.Extension -in @('.c','.h','.s','.ld') })
$sourceFiles += $audioMain
[ordered]@{
  built_at = (Get-Date).ToString('o'); cpu_hz = $CpuHz; stream_samples = $StreamSamples
  latency_test_only = [bool]$LatencyTest
  perf_test_only = [bool]$PerfTest; perf_bytes = $PerfBytes; compiler_args = $argsGcc
  # Trimmed test image: the scheduler self-test build removes the e/w/k demos to
  # stay below the 0x2000 print buffer. It is NOT the delivered firmware.
  sched_test_only = [bool]$SchedTest
  audio_candidate = $true; audio_selftest = [bool]$AudioSelfTest
  scheduler_demo = [bool]($SchedTest -or $SchedDemo -or $SchedAbTest);
  scheduler_ab_only = [bool]$SchedAbTest; print_base = $PrintBase
  sim_print_only = [bool]($SimPrintOnly -or $PerfTest -or $SchedAbTest)
  sources = @($sourceFiles | ForEach-Object {
    [ordered]@{ path = $_.FullName; sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
  })
  binary_sha256 = (Get-FileHash -LiteralPath $bin -Algorithm SHA256).Hash
} | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $out 'build.json') -Encoding UTF8
Write-Output "FIRMWARE BUILD PASS: $out"
