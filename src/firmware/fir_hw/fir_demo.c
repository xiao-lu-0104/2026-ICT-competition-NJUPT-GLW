#include "fir_demo.h"
#include "fir_demo_data.h"
#include "dma_demo.h"

void print_str(const char *s);

void fir_load_coeffs(const uint32_t *c)
{
    FIR_CTRL = FIR_CTRL_PACK;
    for (int i = 0; i < 41; i++) FIR_COEFF(i) = c[i];
}

int fir_load_coeffs_general(const int16_t *c)
{
    if (FIR_STATUS & FIR_ST_BUSY) return -1;
    FIR_CTRL = FIR_CTRL_PACK | FIR_CTRL_GENERAL;
    if (!(FIR_CTRL & FIR_CTRL_GENERAL)) return -1;
    for (unsigned i = 0; i < 82; i++) FIR_COEFF_FULL(i) = (uint16_t)c[i];
    return 0;
}

const uint32_t *fir_demo_coeff_get(void)
{
    return fir_demo_coeff;
}

void fir_run(int n)
{
    FIR_BLEN = (uint32_t)n;
    FIR_CTRL = FIR_CTRL_START | FIR_CTRL_PACK | (FIR_CTRL & FIR_CTRL_GENERAL);
}

int fir_wait_done(int spin_max)
{
    while (spin_max-- > 0)
    {
        uint32_t st = FIR_STATUS;
        if (st & FIR_ST_DONE) { FIR_STATUS = FIR_ST_DONE; return 0; }
    }
    return -1;
}

int16_t fir_read_out(int i)
{
    return (int16_t)(FIR_OUT(i) & 0xFFFFu);
}

static char *append_str(char *p, const char *s)
{
  while (*s)
    *p++ = *s++;
  return p;
}

static char *append_u32(char *p, uint32_t v)
{
  char tmp[12];
  char *e = tmp + sizeof(tmp);
  char *q = e;
  do
  {
    *(--q) = '0' + (v % 10);
    v /= 10;
  }while (v);
  while (q < e)
    *p++ = *q++;
  return p;
}

static void print_result(uint32_t n, uint32_t err)
{
  char line[40];
  char *p = line;
  p = append_str(p, "FIR N=");
  p = append_u32(p, n);
  p = append_str(p, " err=");
  p = append_u32(p, err);
  *p = '\0';
  print_str(line);
}

/* dma landing buffers live in scratch SRAM (outside the image) so the firmware
   image keeps clear of the 0x2000 sim-print window; see link.ld budget */
#define FIR_OUT_BUF_ADDR   0x0000D000u
#define FIR_PACK_BUF_ADDR  0x0000D800u
/* DMA changes memory outside the C execution model. Keep accesses observable
   even when the complete firmware is optimized with LTO. */
static volatile uint32_t * const out_buf  = (volatile uint32_t *)FIR_OUT_BUF_ADDR;
static volatile uint32_t * const pack_buf = (volatile uint32_t *)FIR_PACK_BUF_ADDR;

/* run one block through the full chain (dma in -> core -> dma out -> compare)
   and return the max |hw - golden| error; exported so perf/fault demos reuse it */
static int fir_check_block(uint32_t n, int report)
{
  uint32_t nwords = n >> 1;      /* PACK layout: two samples per bus word */
  uint32_t err = 0;
  uint32_t j, w;
  int ok = 1;

  for (w = 0; w < nwords; w++)
    pack_buf[w] = ((fir_demo_input[2*w + 1] & 0xFFFFu) << 16) |
                  (fir_demo_input[2*w] & 0xFFFFu);

  FIR_CTRL = FIR_CTRL_PACK;      /* layout for the IN_BUF DMA writes below */

  if (dma_copy(0, (uint32_t)pack_buf, FIR_IN_BUF, nwords * 4u) != 0)
    ok = 0;

  if (ok)
  {
    fir_run((int)n);
    if (fir_wait_done(1000000) != 0)
      ok = 0;
  }

  if (ok && dma_copy(1, FIR_OUT_BUF, (uint32_t)out_buf, nwords * 4u) != 0)
    ok = 0;

  if (!ok)
  {
    if (report) print_result(n, 0xFFFFFFFFu);
    return -1;
  }

  for (j = 0; j < n; j++)
  {
    uint16_t got = (j & 1u) ? (uint16_t)(out_buf[j >> 1] >> 16)
                            : (uint16_t)(out_buf[j >> 1] & 0xFFFFu);
    int d = (int16_t)got - (int16_t)(fir_demo_expect[j] & 0xFFFFu);
    if (d < 0)
      d = -d;
    if ((uint32_t)d > err)
      err = (uint32_t)d;
  }

  if (report) print_result(n, err);
  /* Bit-exact GOLDEN MODEL self-check. Relative RMS against the numerical
     software reference is evaluated separately, never as a 32-LSB proxy. */
  return (err == 0u) ? 0 : -1;
}

int fir_run_one_check(uint32_t n)
{
  return fir_check_block(n, 1);
}

/* Same packing, DMA, computation and golden check, with UART outside timing. */
int fir_run_one_check_quiet(uint32_t n)
{
  return fir_check_block(n, 0);
}

/* run one block through the full chain (dma in -> core -> dma out) with a custom
   input buffer; unpacked results land in out[] (int16). returns 0 on success.
   exported for the 'w' square-wave demo in main.c */
int fir_run_custom(const int16_t *in, int16_t *out, uint32_t n)
{
  uint32_t nwords = n >> 1;
  uint32_t j, w;

  if (!n || n > 508u || (n & 3u) || (FIR_STATUS & FIR_ST_BUSY)) return -1;

  for (w = 0; w < nwords; w++)
    pack_buf[w] = ((uint16_t)in[2*w + 1] << 16) | (uint16_t)in[2*w];

  FIR_CTRL = FIR_CTRL_PACK | (FIR_CTRL & FIR_CTRL_GENERAL);

  if (dma_copy(0, (uint32_t)pack_buf, FIR_IN_BUF, nwords * 4u) != 0)
    return -1;

  fir_run((int)n);
  if (fir_wait_done(1000000) != 0)
    return -1;

  if (dma_copy(1, FIR_OUT_BUF, (uint32_t)out_buf, nwords * 4u) != 0)
    return -1;

  for (j = 0; j < n; j++)
    out[j] = (j & 1u) ? (int16_t)(out_buf[j >> 1] >> 16)
                      : (int16_t)(out_buf[j >> 1] & 0xFFFFu);
  return 0;
}

void fir_demo(void)
{
  int ok = 1;

  if (FIR_TAPNUM != 82u)
  {
    print_str("FIR DEMO FAIL");
    return;
  }

  fir_load_coeffs(fir_demo_coeff);

  if (fir_run_one_check(64u) != 0)
    ok = 0;
  if (fir_run_one_check(128u) != 0)
    ok = 0;
  if (fir_run_one_check(256u) != 0)
    ok = 0;

  if (ok)
    print_str("FIR DEMO PASS");
  else
    print_str("FIR DEMO FAIL");
}
