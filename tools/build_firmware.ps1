param(
  [string]$OutDir = 'logs/firmware_native504',
  [ValidateRange(1000000,80000000)][int]$CpuHz = 70270270,
  [ValidateRange(4,508)][int]$StreamSamples = 504,
  [switch]$PerfTest,
  [switch]$SchedTest,
  [ValidateSet(512,8192)][int]$PerfBytes = 8192
)
$ErrorActionPreference = 'Stop'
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
  '-Wl,--gc-sections,--no-warn-rwx-segments',"-Wl,-Map=$out/fw.map")
if ($PerfTest) { $argsGcc += @('-DFW_PERF_ONLY','-DFW_SIM_PRINT_ONLY',"-DFW_PERF_BYTES=$PerfBytes") }
if ($SchedTest) { $argsGcc += @('-DFW_SCHED_SELFTEST') }
$inputs = @('startup.s','main.c','fir_hw/fir_demo.c','fir_hw/fir_stream.c','dma_hw/dma_demo.c') |
  ForEach-Object { Join-Path $fw $_ }
& arm-none-eabi-gcc @argsGcc @inputs -o $elf -lgcc
if ($LASTEXITCODE -ne 0) { throw 'Firmware compilation/link failed' }
& arm-none-eabi-objcopy -O binary $elf $bin
if ($LASTEXITCODE -ne 0) { throw 'objcopy failed' }
& arm-none-eabi-size $elf
if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $bin).Length -gt 8192) {
  throw 'Firmware exceeds the 0x2000 print-buffer boundary'
}
foreach ($width in @(32,64,128)) {
  $name = if ($width -eq 32) { 'fw.mem' } else { "fw$width.mem" }
  & python (Join-Path $root 'tools/bin2mem_wide.py') $bin (Join-Path $out $name) --width $width
  if ($LASTEXITCODE -ne 0) { throw "Memory image conversion failed ($width)" }
}
$sourceFiles = @(Get-ChildItem $fw -Recurse -File | Where-Object { $_.Extension -in @('.c','.h','.s','.ld') })
[ordered]@{
  built_at = (Get-Date).ToString('o'); cpu_hz = $CpuHz; stream_samples = $StreamSamples
  perf_test_only = [bool]$PerfTest; perf_bytes = $PerfBytes; compiler_args = $argsGcc
  # Trimmed test image: the scheduler self-test build removes the e/w/k demos to
  # stay below the 0x2000 print buffer. It is NOT the delivered firmware.
  sched_test_only = [bool]$SchedTest
  sources = @($sourceFiles | ForEach-Object {
    [ordered]@{ path = $_.FullName; sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
  })
  binary_sha256 = (Get-FileHash -LiteralPath $bin -Algorithm SHA256).Hash
} | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $out 'build.json') -Encoding UTF8
Write-Output "FIRMWARE BUILD PASS: $out"
