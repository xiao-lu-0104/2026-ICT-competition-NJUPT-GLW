# Cortex-M0 SoC with an 81st-Order FIR Digital Filter

**Enqi Lu | Nanjing University of Posts and Telecommunications**

## 1. Project Overview

This project achieved **6th place nationally** in the **3rd China Electronics Cup University ICT Industry-Education Integration Innovation Competition**, addressing **Challenge 3: SoC Processor Design with a High-Order FIR Digital Filter**, proposed by **Phytium Information Technology Co., Ltd.**

Implemented on the **QMTECH Wukong V1** board with a **Xilinx Artix-7 XC7A100T-FGG676-2**, the SoC combines Cortex-M0 control, a 128-bit DMA, and an 82-tap FIR accelerator supporting independently programmable coefficients and symmetric acceleration. A PCM1808 ADC and PCM5102A DAC extend the system to real-time audio filtering with a 2 kHz low-pass demonstration.

### Performance

| Metric | Result |
|---|---:|
| CPU / MAC clock | **71.724138 / 130 MHz** |
| DMA bandwidth, board hardware counters | **2016.97 MB/s** |
| Symmetric FIR steady-state throughput | **4 samples/cycle; 520 MSa/s** |
| General FIR steady-state throughput | **2 samples/cycle; 260 MSa/s** |
| Relative RMS error | **0.019514%** |
| PC-to-PC response through USB/UART and FPGA | **Approximately 3.8-3.9 ms** |

| Resource | Used / available | Utilization |
|---|---:|---:|
| LUT | 15,439 / 63,400 | 24.35% |
| Flip-flop | 10,618 / 126,800 | 8.37% |
| RAMB36 | 18 / 135 | 13.33% |
| DSP48E1 | 167 / 240 | 69.58% |

## 2. SoC Architecture

![SoC Architecture](assets/architecture.png)

Cortex-M0 configures tasks through an AHB-to-AXI bridge, a five-channel asynchronous bridge, and a 32-bit Crossbar. A six-channel DMA shares one 128-bit transfer engine, accessing SRAM and FIR buffers through dedicated mergers. The FIR reuses four multiplier engines for symmetric and arbitrary coefficients, with fixed-point rounding and saturation. Double-page buffers and a hardware block scheduler overlap input prefetch, computation, and output writeback. CPU and data logic operate in separate clock domains. The audio configuration connects PCM1808 and PCM5102A through I2S FIFOs, reusing the FIR core for continuous filtering and bypass comparison at a nominal 48 kHz sampling rate.

## 3. Repository Structure

```text
.
|-- README.md
|-- assets/                    Architecture diagram and LaTeX source
|-- challenge/                 Original challenge statement
|-- constraints/               Pin assignments and timing constraints
|-- src/
|   |-- soc/                  SoC top levels, CPU wrapper, clock generation
|   |-- axi/                  Bridges, Crossbar, DMA, SRAM, FIR wrapper, scheduler
|   |-- fir/                  FIR computation and fixed-point arithmetic
|   |-- firmware/             C firmware, startup assembly, linker script
|   |-- audio/                I2S, audio SoC, and 2 kHz demonstration firmware
|   |-- uart/                 APB UART
|   |-- m0-Kernel/            Licensed CPU source placement instructions
|   `-- sim/                  Testbenches, simulation models, and test vectors
`-- tools/                     Build, programming, and demonstration scripts
```

## 4. Build and Program in Vivado

### Step 1. Prepare the environment

Install Vivado 2022.2, Arm GNU Toolchain, and Python 3, place the licensed Cortex-M0 RTL in `src/m0-Kernel/`, and use an ASCII-only repository path.

```powershell
cd E:\ICT
$vivado = 'D:\Xilinx\Vivado\2022.2\bin\vivado.bat'
python -m pip install -r tools/requirements.txt
```

### Step 2. Build the serial demonstration

Compile the firmware and run Vivado synthesis, implementation, and bitstream generation for the 128-bit SoC.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_firmware.ps1 `
    -OutDir logs/firmware_serial -SchedDemo -PrintBase 12288 -CpuHz 71724138

& $vivado -mode batch -source tools/build_board_wide.tcl `
    -tclargs 128 bit serial logs/firmware_serial/fw128.mem 4 1 default none 18.125
```

### Step 3. Build the audio demonstration

Compile the 2 kHz audio firmware and generate the audio SoC bitstream in a fresh output directory.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build_audio_firmware.ps1 `
    -OutDir logs/firmware_audio_2k -PrintBase 12288 -CpuHz 71724138

& $vivado -mode batch -source tools/build_audio_demo.tcl `
    -tclargs audio2k logs/firmware_audio_2k/fw128.mem
```

### Step 4. Program the FPGA

Connect board power and JTAG, then load the selected bitstream with Vivado Hardware Manager or the commands below.

```powershell
# Serial demonstration
& $vivado -mode batch -source tools/program_fpga.tcl `
    -tclargs logs/board128_build_serial/soc_board128.bit

# Audio demonstration
& $vivado -mode batch -source tools/program_fpga.tcl `
    -tclargs logs/audio_soc_build_audio2k/soc_board_audio.bit
```

## 5. Reproduce the Demonstrations

### Step 1. Run the serial tests

Load the serial bitstream, open the board's COM port at **115200 baud, 8N1, no flow control**, press reset, and send these single-character commands.

```powershell
python -m serial.tools.list_ports
python -m serial.tools.miniterm COM12 115200
```

| Command | Demonstration |
|---|---|
| `p` | DMA burst sweep and software FIR performance |
| `k` | Hardware counters and symmetric steady-state throughput |
| `b` | CPU-per-block versus hardware-scheduled processing |
| `e` | Coefficient fault injection and recovery |
| `g` | Arbitrary 82-coefficient FIR and general-mode throughput |
| `h` | Command help |

### Step 2. Run the host demonstrations

Exit the terminal with **Ctrl+]**, replace `COM12` with your port, and run waveform capture before uploading custom coefficients.

```powershell
python tools/demo.py wave --port COM12
python tools/demo.py sym --port COM12
python tools/demo.py asym --port COM12
python tools/demo.py crc --port COM12
python tools/demo.py latency --port COM12
```

| Host command | Demonstration |
|---|---|
| `wave` | Capture and plot 256 input/output pairs using the current coefficients |
| `sym` | Load symmetric 2 kHz coefficients and check numerical precision |
| `asym` | Load arbitrary coefficients and verify general mode |
| `crc` | Reject a corrupted coefficient packet and verify unchanged output |
| `latency` | Measure ten PC input-to-matching-output responses |

### Step 3. Connect the audio hardware

With power off, wire the Wukong V1, PCM1808, PCM5102A, PC headphone adapter, and powered speaker according to this table.

| Source / Wukong V1 pin | FPGA package pin | PCM1808 ADC | PCM5102A DAC / destination |
|---|---|---|---|
| JP2 pin 1: 3.3 V | Power rail | Left-header `3.3` | -- |
| JP2 pin 2: GND | Ground | `GND` | `GND` and external supply negative |
| JP2 pin 3: BCLK output | H21 | `BCK` | `BCK` |
| JP2 pin 4: LRCK output | H22 | `LRC` | `LCK` / `LRCK` |
| JP2 pin 5: ADC data input | K21 | `OUT` / `DOUT` | -- |
| JP2 pin 6: DAC data output | J21 | -- | `DIN` |
| JP2 pin 7: MCLK output | H26 | `SCK` / `SCKI` | -- |
| Regulated external +5 V | -- | `+5V` | `VIN` |
| Common GND | -- | `MD0`, `MD1`, `FMT` / `FMY` | `SCK`, `FLT`, `DEMP`, `FMT` |
| DAC's own `3V3` output | -- | -- | `XSMT` |
| PC headphone tip: left | -- | `LIN` | -- |
| PC headphone ring: right | -- | `RIN` | -- |
| PC headphone sleeve: ground | -- | Analog input GND | -- |
| Speaker 3.5 mm plug | -- | -- | DAC analog output socket |
| Speaker USB lead | -- | -- | USB power source |

Power the FPGA through its normal regulated 5 V DC input, use 3.3 V digital signals, keep DAC `3V3` separate from FPGA `3.3 V`, and apply the listed DAC straps only when its configuration bridges are open.

### Step 4. Compare bypass and FIR audio

Load the audio bitstream, reopen the terminal, play each tone at low volume, and compare **`d` bypass** with **`a` FIR**: 1 kHz remains audible while 4 kHz is strongly attenuated.

```powershell
python tools/generate_audio_tones.py
Start-Process (Resolve-Path logs/audio_tones/tone_1000Hz.wav).Path
# Run after completing the 1 kHz bypass/FIR comparison.
Start-Process (Resolve-Path logs/audio_tones/tone_4000Hz.wav).Path
```

### Step 5. Check stream status

Send **`q`** twice to check advancing sample counters and any new overruns or underruns, then send **`x`** to stop.
