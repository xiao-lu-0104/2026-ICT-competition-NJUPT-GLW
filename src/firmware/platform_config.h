#ifndef PLATFORM_CONFIG_H
#define PLATFORM_CONFIG_H

/* Override for the selected MMCM profile. The 130 MHz board profile uses
   1300 MHz / 18.5 = 70,270,270.27 Hz for the CPU. */
#ifndef FW_CPU_HZ
#define FW_CPU_HZ 70000000u
#endif
#define FW_CPU_KHZ (FW_CPU_HZ / 1000u)

#ifndef FW_PRINT_BASE
#define FW_PRINT_BASE 0x2000u
#endif

#ifndef FW_PERF_BYTES
#define FW_PERF_BYTES 8192u
#endif

#ifndef FW_STREAM_SAMPLES
#define FW_STREAM_SAMPLES 504u
#endif
#if FW_STREAM_SAMPLES < 4 || FW_STREAM_SAMPLES > 508 || FW_STREAM_SAMPLES % 4
#error "Stream block must contain 4..508 samples in groups of four"
#endif

#define FW_FIR_BENCH_SAMPLES 504u
#define FW_FIR_BENCH_BLOCKS 100u

#endif
