#include "fir_hw/fir_demo.h"
#include "fir_hw/fir_stream.h"
#include "fir_hw/fir_wave_data.h"
#include "dma_hw/dma_demo.h"
#include "dma_hw/dma_regs.h"

/* UART @ 0x40010000: +0x0 data, +0x4 status (b0=tx_busy, b1=rx_vld, b3=tx_full, 16-deep TX FIFO) */
static void uart_putc(char c)
{
  volatile unsigned int *uart_data = (volatile unsigned int *)0x40010000;
  volatile unsigned int *uart_status = (volatile unsigned int *)0x40010004;

  while (*uart_status & 8u);
  *uart_data = (unsigned int)(unsigned char)c;
}

/* write the line into the sim print buffer (0x2000) AND push it out of the real UART */
void print_str(const char *s)
{
  volatile char *addr = (volatile char *)0x00002000;
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    uart_putc(s[i]);
    i++;
  }

  addr[i] = '\n';
  addr[i + 1] = '\0';
  uart_putc('\n');
}

/* SysTick: 24-bit down counter on the CPU clock (70 MHz domain) */
#define SYST_CSR  (*(volatile unsigned int *)0xE000E010u)
#define SYST_RVR  (*(volatile unsigned int *)0xE000E014u)
#define SYST_CVR  (*(volatile unsigned int *)0xE000E018u)

static void syst_run(void)
{
  SYST_RVR = 0x00FFFFFFu;
  SYST_CVR = 0u;
  SYST_CSR = 5u;                      /* enable + core clock, no irq */
}

static unsigned int syst_stop(unsigned int t0)
{
  unsigned int t1 = SYST_CVR;
  SYST_CSR = 0u;
  return (t0 - t1) & 0x00FFFFFFu;     /* down counter: invert the delta */
}

static char *ap_str(char *p, const char *s)
{
  while (*s) *p++ = *s++;
  return p;
}

static char *ap_u32(char *p, unsigned int v)
{
  char t[12];
  char *e = t + sizeof(t);
  char *q = e;
  do { *(--q) = (char)('0' + (v % 10u)); v /= 10u; } while (v);
  while (q < e) *p++ = *q++;
  return p;
}

static char *ap_i16(char *p, int v)
{
  if (v < 0) { *p++ = '-'; v = -v; }
  return ap_u32(p, (unsigned int)v);
}

static void print_kv(const char *k, unsigned int v)
{
  char l[48];
  char *p = l;
  p = ap_str(p, k);
  p = ap_u32(p, v);
  *p = '\0';
  print_str(l);
}

/* 8 KB SRAM->SRAM copy with a configurable burst setting; the 4 KB boundary
   auto-split inside dma6 applies to every mode, so the same length compares fair */
static void dma_8k_sweep(unsigned int cfg)
{
  unsigned int p = DMA_CH(0u);
  unsigned int spin = 40000000u;      /* deadline guard: a demo must never hang */

  DMA_SRC(p) = 0x0000A000u;
  DMA_DST(p) = 0x0000B000u;
  DMA_LEN(p) = 8192u;
  DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
  DMA_CTRL(p) = DMA_CTRL_START | DMA_CTRL_IEN | DMA_CTRL_SINC | DMA_CTRL_DINC | cfg;
  while (!(DMA_STATUS(p) & (DMA_ST_DONE | DMA_ST_ERR)) && --spin) { }
  DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
}

static void burst_line(const char *name, unsigned int cfg)
{
  char l[64];
  char *p = l;
  unsigned int t0, cyc;

  syst_run();
  t0 = SYST_CVR;
  dma_8k_sweep(cfg);
  cyc = syst_stop(t0);

  p = ap_str(p, "  ");
  p = ap_str(p, name);
  p = ap_str(p, " cyc=");
  p = ap_u32(p, cyc);
  p = ap_str(p, " MBps=");
  p = ap_u32(p, (8192u * 70u) / cyc);
  *p = '\0';
  print_str(l);
}

/* pure-FIR-core re-trigger loop: preload one 508-sample block once, then fire
   back-to-back CONT blocks -- no dma, no per-sample cpu work. Measures the
   fastest cadence the M0 + register interface can drive the core. */
#define FC_BLK   508u
#define FC_K     100u
#define FC_SRC   0x0000C000u          /* scratch SRAM, outside image/stack/demo buffers */

static void fir_core_bench(void)
{
  volatile uint32_t *src = (volatile uint32_t *)FC_SRC;
  uint32_t lfsr = 0xACE1u;
  unsigned int w, k, t0, cyc;

  for (w = 0u; w < (FC_BLK / 2u); w++)
  {
    uint32_t x0, x1;
    lfsr = (lfsr >> 1) ^ ((0u - (lfsr & 1u)) & 0xB400u);
    x0 = (((lfsr >> 4) & 0x1FFFu) - 0x1000u) & 0xFFFFu;
    lfsr = (lfsr >> 1) ^ ((0u - (lfsr & 1u)) & 0xB400u);
    x1 = (((lfsr >> 4) & 0x1FFFu) - 0x1000u) & 0xFFFFu;
    src[w] = (x1 << 16) | x0;         /* word = {x[2w+1], x[2w]}, PACK layout */
  }

  FIR_BLEN = FC_BLK;
  FIR_CTRL = FIR_CTRL_PACK;           /* the dma write below must use the PACK layout */
  if (dma_copy(0, FC_SRC, FIR_IN_BUF, (FC_BLK / 2u) * 4u) != 0)
  {
    print_str("FIRCORE DMA FAIL");
    return;
  }

  fir_run((int)FC_BLK);               /* first block: CONT=0 resets history */
  if (fir_wait_done(200000) != 0) { print_str("FIRCORE TIMEOUT"); return; }

  syst_run();
  t0 = SYST_CVR;
  for (k = 0u; k < FC_K; k++)
  {
    FIR_CTRL = FIR_CTRL_START | FIR_CTRL_CONT | FIR_CTRL_PACK;
    if (fir_wait_done(200000) != 0) { print_str("FIRCORE TIMEOUT"); break; }
  }
  cyc = syst_stop(t0);

  print_kv("  cpu_cycles=", cyc);
  print_kv("  MSa_per_s=", (FC_BLK * FC_K * 70u) / cyc);   /* samples x 70 MHz / cycles */
}

/* 'p': measured performance report -- every number comes from on-chip counters */
static void perf_demo(void)
{
  unsigned int t0, cyc;

  print_str("PERF DMA 8KB SRAM->SRAM burst sweep (CPU=70MHz):");
  burst_line("BURST1 (single) ", 0u);
  burst_line("BURST4          ", DMA_CTRL_BURST4);
  burst_line("BURST8          ", DMA_CTRL_BURST8);
  burst_line("BURST16|LONG    ", DMA_CTRL_BURST16 | DMA_CTRL_LONG);

  print_str("PERF FIRCORE 508x100 re-trigger (no dma, no per-sample cpu):");
  fir_core_bench();

  print_str("PERF FIR N=256 end-to-end (incl cpu per-sample, worst case):");
  syst_run();
  t0 = SYST_CVR;
  fir_run_one_check(256u);
  cyc = syst_stop(t0);
  print_kv("  cpu_cycles=", cyc);
  print_kv("  kSa_per_s=", (256u * 70u * 1000u) / cyc);
  print_str("PERF DONE (timebase: SysTick @ CPU clock)");
}

/* 'e': deliberate fault injection -- proves the self-check is real, not print-only */
static void fault_demo(void)
{
  uint32_t c[41];
  int i;

  print_str("FAULT RUN1: golden coefficients:");
  fir_load_coeffs(fir_demo_coeff_get());
  fir_run_one_check(256u);

  print_str("FAULT RUN2: coeff[20] ^= 0x1000 (deliberate corruption):");
  for (i = 0; i < 41; i++) c[i] = fir_demo_coeff_get()[i];
  c[20] ^= 0x1000u;
  fir_load_coeffs(c);
  fir_run_one_check(256u);
  print_str("  (err above MUST be non-zero: the self-check is REAL)");

  print_str("FAULT RUN3: restored:");
  fir_load_coeffs(fir_demo_coeff_get());
  fir_run_one_check(256u);
  print_str("FAULT DEMO DONE");
}

/* 'w': square-wave demo -- feeds a 12-sample-period square wave through the real
   FIR chain (dma in -> core -> dma out) from scratch buffers, checks the result
   against the offline golden model (bit-exact), then dumps "in,out" CSV lines for
   the host plot script (tools/plot_serial_wave.py): square in, fundamental sine out. */
#define WAVE_IN   0x0000C000u
#define WAVE_OUT  0x0000C400u

static void wave_demo(void)
{
  int16_t *w_in  = (int16_t *)WAVE_IN;
  int16_t *w_out = (int16_t *)WAVE_OUT;
  unsigned int n;
  unsigned int err = 0u;

  print_str("WAVE N=256 P=12 A=16000");
  for (n = 0u; n < FIR_WAVE_N; n++)
    w_in[n] = (int16_t)fir_wave_in[n];

  if (fir_run_custom(w_in, w_out, FIR_WAVE_N) != 0)
  {
    print_str("WAVE FAIL");
    return;
  }

  for (n = 0u; n < FIR_WAVE_N; n++)
  {
    int d = (int)w_out[n] - (int)(int16_t)fir_wave_expect[n];
    if (d < 0) d = -d;
    if ((unsigned int)d > err) err = (unsigned int)d;
  }
  print_kv("WAVE ERR=", err);

  for (n = 0u; n < FIR_WAVE_N; n++)
  {
    char l[24];
    char *p = l;
    p = ap_i16(p, w_in[n]);
    *p++ = ',';
    p = ap_i16(p, w_out[n]);
    *p = '\0';
    print_str(l);
  }
  print_str("WAVE DONE");
}

static void help_line(void)
{
  print_str("CMDS: p=perf+burst sweep | e=fault-inject demo | w=square->sine wave | h=help | any other key echoes");
}

int main(void)
{
  volatile char *addr = (volatile char *)0x00002000;
  volatile unsigned int *uart_data = (volatile unsigned int *)0x40010000;
  volatile unsigned int *uart_status = (volatile unsigned int *)0x40010004;
  const char *s = "Hello";
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    while (*uart_status & 8u);
    *uart_data = (unsigned int)(unsigned char)s[i];
    i++;
  }

  addr[i] = '\0';
  while (*uart_status & 8u);
  *uart_data = (unsigned int)'\n';

  fir_demo();
  fir_stream_demo();

  while(1)
  {
    if(*uart_status & 2)
    {
      unsigned int c = *uart_data & 0xFF;
      if ((c == 'p') || (c == 'P'))                   perf_demo();
      else if ((c == 'e') || (c == 'E'))              fault_demo();
      else if ((c == 'w') || (c == 'W'))              wave_demo();
      else if ((c == 'h') || (c == 'H') || (c == '?')) help_line();
      else
      {
        while(*uart_status & 1);
        *uart_data = c;
      }
    }
  }
  return 0;
}
