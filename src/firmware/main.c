#include "fir_hw/fir_demo.h"
#include "fir_hw/fir_stream.h"
#include "dma_hw/dma_demo.h"
#include "dma_hw/dma_regs.h"

/* UART @ 0x40010000: +0x0 data, +0x4 status (b0=tx_busy, b1=rx_vld, b3=tx_full, 16-deep TX FIFO) */
static void uart_putc(char c)
{
  volatile unsigned int *uart_data = (volatile unsigned int *)0x40010000;
  volatile unsigned int *uart_status = (volatile unsigned int *)0x40010004;

  while (*uart_status & 8u);          /* wait until the TX FIFO has room */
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

/* ====================== on-board measurement & demo commands ====================== */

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

static void print_kv(const char *k, unsigned int v)
{
  char l[48];
  char *p = l;
  p = ap_str(p, k);
  p = ap_u32(p, v);
  *p = '\0';
  print_str(l);
}

/* 8 KB SRAM->SRAM long-burst copy (same DMA configuration as the stream demo) */
static void dma_8k_bench(void)
{
  unsigned int p = DMA_CH(0u);
  DMA_SRC(p) = 0x0000A000u;
  DMA_DST(p) = 0x0000B000u;
  DMA_LEN(p) = 8192u;                 /* bytes; 4 KB boundary auto-split inside dma6 */
  DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
  DMA_CTRL(p) = DMA_CTRL_START | DMA_CTRL_IEN | DMA_CTRL_BURST16 |
                DMA_CTRL_SINC | DMA_CTRL_DINC | DMA_CTRL_LONG;
  while (!(DMA_STATUS(p) & (DMA_ST_DONE | DMA_ST_ERR))) { }
  DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
}

/* 'p': measured performance report -- every number comes from on-chip counters */
static void perf_demo(void)
{
  unsigned int t0, cyc;

  print_str("PERF DMA 8KB SRAM->SRAM (BURST16|LONG):");
  syst_run();
  t0 = SYST_CVR;
  dma_8k_bench();
  cyc = syst_stop(t0);
  print_kv("  cpu_cycles=", cyc);
  print_kv("  MBps=", (8192u * 70u) / cyc);           /* 8192 B x 70 MHz / cycles */

  print_str("PERF FIR N=256 end-to-end (dma-in + core + dma-out + compare):");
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

static void help_line(void)
{
  print_str("CMDS: p=perf report | e=fault-inject demo | h=help | any other key echoes");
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
