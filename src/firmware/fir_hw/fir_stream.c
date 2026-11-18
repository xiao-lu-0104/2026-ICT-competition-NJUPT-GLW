// fir_stream.c - system-level streaming demo: dual-page ping-pong + CONT + long-burst dma
// schedule follows tb_perf P5: 504 samples per block flow through the FIR; dma moves the
// next input and the previous output inside the FIR compute shadow, blocks chain back-to-back.
// 504 fits the 9-bit BLEN field and makes every block 1008 bytes (16-byte aligned),
// so both 64-bit and 128-bit DMA paths use full-width beats without tail padding.
//
// self-check: the same data is processed twice --
//   run A: ping-pong overlap (this schedule)
//   run B: same blocks / CONT semantics but strictly serial on page0
// both outputs must match bit-exactly (the FIR core sees the same sample stream).
//
// timebase: SysTick (24-bit down counter, CPU clock).

#include "fir_stream.h"
#include "fir_demo.h"
#include "dma_demo.h"
#include "../platform_config.h"
#ifdef FW_ENABLE_SCHED
#include "fir_sched.h"
#endif

void print_str(const char *s);

/* ---- data layout (image ends well below 0x2000) ---- */
#define IN_SRC    0x00004000u   /* input, four packed blocks */
#define OUT_DST   0x00006000u   /* run A results */
#define REF_DST   0x00009000u   /* run B results */

/* ---- fir_wrap buffer pages ---- */
#define FB_IN0    0x40000400u   /* in page0 */
#define FB_IN1    0x40002400u   /* in page1 (0x4000_2000 window +0x400) */
#define FB_OUT0   0x40000800u   /* out page0 */
#define FB_OUT1   0x40002800u   /* out page1 */

/* ---- channels: in/out tied to page, keeps dma order in(k) -> out(k-1) ---- */
#define CH_IN0    0u            /* odd block input -> page0 */
#define CH_OUT0   1u            /* odd block output <- page0 */
#define CH_IN1    2u            /* even block input -> page1 */
#define CH_OUT1   3u            /* even block output <- page1 */

#define NBLK      4u
#define BLK_SMP   FW_STREAM_SAMPLES
#define BLK_BYTES (2u * BLK_SMP)

/* CTRL: START|IEN|BURST16|SINC|DINC|LONG */
#define DMA_CB    (DMA_CTRL_START | DMA_CTRL_IEN | DMA_CTRL_BURST16 | \
                   DMA_CTRL_SINC | DMA_CTRL_DINC | DMA_CTRL_LONG)

/* FIR CTRL: START|CONT|PACK + page select (page1 = IN_PG1|OUT_PG1) */
#define FIR_A(pg1) (FIR_CTRL_START | FIR_CTRL_CONT | FIR_CTRL_PACK | \
                    ((pg1) ? (FIR_CTRL_IN_PG1 | FIR_CTRL_OUT_PG1) : 0u))
#define FIR_B0     (FIR_CTRL_START | FIR_CTRL_PACK)   /* first block: CONT=0 forces a core reset */

/* ---- SysTick ---- */
#define SYST_CSR  (*(volatile uint32_t *)0xE000E010u)
#define SYST_RVR  (*(volatile uint32_t *)0xE000E014u)
#define SYST_CVR  (*(volatile uint32_t *)0xE000E018u)

static void syst_run(void)
{
  SYST_RVR = 0x00FFFFFFu;
  SYST_CVR = 0u;
  SYST_CSR = 5u;                    /* enable + core clock, no irq */
}

static uint32_t syst_now(void)
{
  return SYST_CVR;
}

static uint32_t syst_stop(uint32_t t0)
{
  uint32_t t1 = SYST_CVR;
  SYST_CSR = 0u;
  return (t0 - t1) & 0x00FFFFFFu;   /* down counter: invert the delta */
}

/* ---- DMA helpers ---- */
static void dma_cfg(uint32_t ch, uint32_t src, uint32_t dst, uint32_t len)
{
  uint32_t p = DMA_CH(ch);
  DMA_SRC(p) = src;
  DMA_DST(p) = dst;
  DMA_LEN(p) = len;
}

static void dma_clr(uint32_t ch)
{
  DMA_STATUS(DMA_CH(ch)) = DMA_ST_DONE | DMA_ST_ERR;   /* W1C, only when the channel is idle */
}

static void dma_go(uint32_t ch)
{
  DMA_CTRL(DMA_CH(ch)) = DMA_CB;
}

static int dma_wait(uint32_t ch)
{
  uint32_t p = DMA_CH(ch);
  uint32_t st;
  uint32_t spin = 200000u;
  do { st = DMA_STATUS(p); } while (!(st & (DMA_ST_DONE | DMA_ST_ERR)) && --spin);
  DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
  if (spin == 0u) return -2;
  return (st & DMA_ST_ERR) ? -1 : 0;
}

/* ---- input: 16-bit LFSR, amplitude +-4096 (no overflow, blocks uncorrelated) ---- */
static void gen_input(void)
{
  volatile uint32_t *dst = (volatile uint32_t *)IN_SRC;
  uint32_t lfsr = 0xACE1u;
  uint32_t w, x0, x1;
  for (w = 0u; w < (NBLK * BLK_SMP) / 2u; w++)
  {
    lfsr = (lfsr >> 1) ^ ((0u - (lfsr & 1u)) & 0xB400u);
    x0 = (((lfsr >> 4) & 0x1FFFu) - 0x1000u) & 0xFFFFu;
    lfsr = (lfsr >> 1) ^ ((0u - (lfsr & 1u)) & 0xB400u);
    x1 = (((lfsr >> 4) & 0x1FFFu) - 0x1000u) & 0xFFFFu;
    dst[w] = (x1 << 16) | x0;       /* word = {x[2w+1], x[2w]}, matches PACK */
  }
}

/* ---- run A vs run B bit compare ---- */
static uint32_t stream_check(void)
{
  volatile uint32_t *a = (volatile uint32_t *)OUT_DST;
  volatile uint32_t *b = (volatile uint32_t *)REF_DST;
  uint32_t n = (NBLK * BLK_BYTES) / 4u;
  uint32_t i, err = 0u;
  for (i = 0u; i < n; i++)
    if (a[i] != b[i]) err++;
  return err;
}

/* ---- report helpers ---- */
static char *app_str(char *p, const char *s)
{
  while (*s) *p++ = *s++;
  return p;
}

static char *app_u32(char *p, uint32_t v)
{
  char t[11];
  int n = 0;
  do
  {
    /* shift-subtract divide for v/10 and v%10 (M0 has no divider, avoids libcall) */
    uint32_t q = 0u, rem = 0u, bit = 0x80000000u, i;
    for (i = 0u; i < 32u; i++)
    {
      rem = (rem << 1) | ((v & bit) ? 1u : 0u);
      bit >>= 1;
      if (rem >= 10u) { rem -= 10u; q = (q << 1) | 1u; }
      else q <<= 1;
    }
    t[n++] = (char)('0' + rem);
    v = q;
  } while (v);
  while (n) *p++ = t[--n];
  return p;
}

static void stream_report(uint32_t cyc, uint32_t err, int fail)
{
  char line[48];
  char *p = line;

  p = app_str(p, "STREAM cyc="); p = app_u32(p, cyc);
  p = app_str(p, " perblk="); p = app_u32(p, cyc / NBLK);
  p = app_str(p, " n="); p = app_u32(p, BLK_SMP);
  *p = '\0';
  print_str(line);

  p = line;
  p = app_str(p, "STREAM err="); p = app_u32(p, err);
  *p = '\0';
  print_str(line);

  print_str((fail || err) ? "STREAM FAIL" : "STREAM PASS");
}

/* ---- demo main ---- */
static uint32_t stream_cpu_run(void)
{
  uint32_t k, b, fail = 0u, cyc, err, t0;

  fir_load_coeffs(fir_demo_coeff_get());
  FIR_BLEN = BLK_SMP;
  FIR_CTRL = FIR_CTRL_PACK;         /* set PACK only (bit0=0): the first dma write must use the PACK layout */
  gen_input();
  /* ---- run A: ping-pong overlap ---- */
  dma_cfg(CH_IN0, IN_SRC, FB_IN0, BLK_BYTES); /* in(1) page0 */
  dma_cfg(CH_IN1, IN_SRC + BLK_BYTES, FB_IN1, BLK_BYTES); /* in(2) page1 */
  dma_cfg(CH_OUT0, FB_OUT0, OUT_DST, BLK_BYTES); /* out(1) page0 */
  dma_clr(CH_IN0);
  dma_clr(CH_IN1);
  dma_clr(CH_OUT0);
  dma_clr(CH_OUT1);

  syst_run();
  t0 = syst_now();

  dma_go(CH_IN0);                   /* in(1) */
  if (dma_wait(CH_IN0)) fail = 1u;
  FIR_CTRL = FIR_B0;                /* FIR(1): CONT=0 resets history, page0 */
  if (fir_wait_done(20000)) fail = 1u;

  for (k = 2u; k <= NBLK; k++)
  {
    uint32_t chin = (k & 1u) ? CH_IN0 : CH_IN1; /* in(k) */
    uint32_t chout = (k & 1u) ? CH_OUT1 : CH_OUT0; /* out(k-1) */
    uint32_t choutk = (k & 1u) ? CH_OUT0 : CH_OUT1; /* out(k) */
    uint32_t chinn = ((k + 1u) & 1u) ? CH_IN0 : CH_IN1; /* in(k+1) */

    dma_go(chin);                   /* start in(k): config written in the previous round */
    if (dma_wait(chin)) fail = 1u;  /* wait for the input block, clears done */
    dma_go(chout);                  /* start out(k-1) now: it reads the other page, safe */
    FIR_CTRL = FIR_A((k - 1u) & 1u);/* fire FIR(k) on page (k-1)%2 */
    if (k >= 3u)
    {
      if (dma_wait(choutk)) fail = 1u;  /* out(k-2) must be done (dma task order) */
    }
    dma_cfg(choutk,                 /* config out(k): channel idle now */
            (k & 1u) ? FB_OUT0 : FB_OUT1,
            OUT_DST + (k - 1u) * BLK_BYTES,
            BLK_BYTES);
    if (k + 1u <= NBLK)             /* config in(k+1): channel idle now */
    {
      dma_cfg(chinn,
              IN_SRC + k * BLK_BYTES,
              (k & 1u) ? FB_IN1 : FB_IN0,
              BLK_BYTES);
    }
    if (fir_wait_done(20000)) fail = 1u;  /* FIR(k) done */
  }
  dma_go(CH_OUT1);                  /* final out(4) */
  if (dma_wait(CH_OUT1)) fail = 1u;

  cyc = syst_stop(t0);

  /* ---- run B: reference, serial single page ---- */
  for (b = 0u; b < NBLK; b++)
  {
    dma_clr(CH_IN0);
    dma_cfg(CH_IN0, IN_SRC + b * BLK_BYTES, FB_IN0, BLK_BYTES);
    dma_go(CH_IN0);
    if (dma_wait(CH_IN0)) fail = 1u;

    FIR_CTRL = (b == 0u) ? FIR_B0 : FIR_A(0u);  /* first block resets history, then CONT */
    if (fir_wait_done(20000)) fail = 1u;

    dma_clr(CH_OUT0);
    dma_cfg(CH_OUT0, FB_OUT0, REF_DST + b * BLK_BYTES, BLK_BYTES);
    dma_go(CH_OUT0);
    if (dma_wait(CH_OUT0)) fail = 1u;
  }

  err = stream_check();
  stream_report(cyc, err, (int)fail);
  return (fail || err) ? 0u : cyc;
}

void fir_stream_demo(void)
{
  (void)stream_cpu_run();
}

#ifdef FW_ENABLE_SCHED
void fir_sched_compare(void)
{
    uint32_t fail = 0, err, t0, k;
    volatile uint32_t *cpu_out = (volatile uint32_t *)OUT_DST;
    volatile uint32_t *ref = (volatile uint32_t *)REF_DST;
    for (k = 0; k < NBLK * BLK_BYTES / 4u; k++)
    {
      cpu_out[k] = 0xA5A5A5A5u;
      ref[k] = 0x5A5A5A5Au;
    }
    uint32_t i, status, hw_cycles, cpu_cycles = stream_cpu_run();
    if (!cpu_cycles) { print_str("AB FAIL"); return; }
    volatile uint32_t *out = (volatile uint32_t *)OUT_DST;
    /* Re-stage the same coefficients so both measured runs start dirty.
       Each first block clears history; later blocks use CONT. */
    fir_load_coeffs(fir_demo_coeff_get());
    for (i = 0; i < NBLK * BLK_BYTES / 4u; i++) out[i] = 0xA5A5A5A5u;
    SCH_SRC = IN_SRC;
    SCH_DST = OUT_DST;
    SCH_STRIDE = BLK_BYTES;
    SCH_BLEN = BLK_SMP;
    SCH_NBLK = NBLK;
    SCH_STATUS = SCH_ST_DONE | SCH_ST_ERR;
    syst_run();
    t0 = syst_now();
    SCH_CTRL = SCH_CTRL_START | SCH_CTRL_CONT;
    i = 200000u;
    do { status = SCH_STATUS; }
    while (!(status & (SCH_ST_DONE | SCH_ST_ERR)) && --i);
    hw_cycles = syst_stop(t0);
    if (!i || (status & SCH_ST_ERR) || !(status & SCH_ST_DONE) || SCH_DONE != NBLK)
      fail = 1;
    err = stream_check();
    {
      char line[64];
      char *p = app_str(line, "AB cpu_cycles=");
      p = app_u32(p, cpu_cycles); *p = 0; print_str(line);
      p = app_str(line, "AB hw_cycles=");
      p = app_u32(p, hw_cycles); *p = 0; print_str(line);
      p = app_str(line, "AB blocks="); p = app_u32(p, NBLK);
      p = app_str(p, " n="); p = app_u32(p, BLK_SMP); *p = 0; print_str(line);
      p = app_str(line, "AB err="); p = app_u32(p, err); *p = 0; print_str(line);
    }
    print_str((fail || err) ? "AB FAIL" : "AB PASS");
}
#endif
