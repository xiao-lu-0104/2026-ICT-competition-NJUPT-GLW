// fir_stream.c - 系统级流式调度（双页乒乓 + CONT + 长笔 DMA）
// 参考 tb_perf.v P5 调度：510 样本/块连续流经 FIR；DMA 在 FIR 计算影子内
// 并行搬运下一块输入和上一块输出；块与块零等待衔接。
//
// 自证方法：同一数据跑两遍 --
//   运行 A：乒乓重叠（本文件调度）
//   运行 B：同样的分块 / CONT 语义，但严格串行单页
// 两次输出必须逐位相同（FIR 核看到的样本流完全一致）。
//
// 时间基准：SysTick（24 位递减，CPU 时钟）。

#include "fir_stream.h"
#include "fir_demo.h"
#include "dma_demo.h"

void print_str(const char *s);

/* ---- SRAM 布局（代码镜像远小于 0x2000）---- */
#define IN_SRC    0x00004000u   /* 6 x 1020B 输入（PACK 样本对） */
#define OUT_DST   0x00006000u   /* 运行 A 结果 */
#define REF_DST   0x00009000u   /* 运行 B 结果 */

/* ---- FIR 缓冲页（fir_wrap）---- */
#define FB_IN0    0x40000400u   /* 页0 输入 */
#define FB_IN1    0x40002400u   /* 页1 输入（0x4000_2000 窗口 +0x400） */
#define FB_OUT0   0x40000800u   /* 页0 输出 */
#define FB_OUT1   0x40002800u   /* 页1 输出 */

/* ---- 通道分配：固定 in/out x 页号，保证 DMA 任务顺序 in(k) -> out(k-1) ---- */
#define CH_IN0    0u            /* 奇数块输入 -> 页0 */
#define CH_OUT0   1u            /* 奇数块输出 <- 页0 */
#define CH_IN1    2u            /* 偶数块输入 -> 页1 */
#define CH_OUT1   3u            /* 偶数块输出 <- 页1 */

#define NBLK      4u
#define BLK_SMP   510u
#define BLK_BYTES 1020u

/* CTRL: START|IEN|BURST16|SINC|DINC|LONG */
#define DMA_CB    (DMA_CTRL_START | DMA_CTRL_IEN | DMA_CTRL_BURST16 | \
                   DMA_CTRL_SINC | DMA_CTRL_DINC | DMA_CTRL_LONG)

/* FIR CTRL: START|CONT|PACK + 页选择（页1 = IN_PG1|OUT_PG1） */
#define FIR_A(pg1) (FIR_CTRL_START | FIR_CTRL_CONT | FIR_CTRL_PACK | \
                    ((pg1) ? (FIR_CTRL_IN_PG1 | FIR_CTRL_OUT_PG1) : 0u))
#define FIR_B0     (FIR_CTRL_START | FIR_CTRL_PACK)   /* 首块：CONT=0 强制清历史 */

/* ---- SysTick ---- */
#define SYST_CSR  (*(volatile uint32_t *)0xE000E010u)
#define SYST_RVR  (*(volatile uint32_t *)0xE000E014u)
#define SYST_CVR  (*(volatile uint32_t *)0xE000E018u)

static void syst_run(void)
{
  SYST_RVR = 0x00FFFFFFu;
  SYST_CVR = 0u;
  SYST_CSR = 5u;                    /* enable + core clock + 无中断 */
}

static uint32_t syst_now(void)
{
  return SYST_CVR;
}

static uint32_t syst_stop(uint32_t t0)
{
  uint32_t t1 = SYST_CVR;
  SYST_CSR = 0u;
  return (t0 - t1) & 0x00FFFFFFu;   /* 递减计数 -> 差值取反 */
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
  DMA_STATUS(DMA_CH(ch)) = DMA_ST_DONE | DMA_ST_ERR;   /* W1C，仅通道空闲时调用 */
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

/* ---- 输入激励：16 位 LFSR 伪随机，幅度 ±4096（不溢出，块间不相关）---- */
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
    dst[w] = (x1 << 16) | x0;       /* 字 = {x[2w+1], x[2w]}，与 PACK 一致 */
  }
}

/* ---- 运行 A / 运行 B 结果逐位比对 ---- */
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

/* ---- 三行输出 ---- */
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
    /* 二进制长除求 v/10 与 v%10（M0 无硬件除法，避免 libcall） */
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

  p = app_str(p, "STREAM cyc=");  p = app_u32(p, cyc);
  p = app_str(p, " perblk=");     p = app_u32(p, cyc / NBLK);
  *p = '\0';
  print_str(line);

  p = line;
  p = app_str(p, "STREAM err=");  p = app_u32(p, err);
  *p = '\0';
  print_str(line);

  print_str((fail || err) ? "STREAM FAIL" : "STREAM PASS");
}

/* ================= 演示主流程 ================= */
void fir_stream_demo(void)
{
  uint32_t k, b, fail = 0u, cyc, err, t0;

  fir_load_coeffs(fir_demo_coeff_get());
  FIR_BLEN = BLK_SMP;               /* 块长 510，全程不变 */
  FIR_CTRL = FIR_CTRL_PACK;         /* 先只置模式位（bit0=0 不启动）：首笔 DMA 必须按 PACK 布局写入 */
  gen_input();

  /* ---------- 运行 A：乒乓重叠 ---------- */
  dma_cfg(CH_IN0,  IN_SRC,         FB_IN0,  BLK_BYTES);   /* in(1) 页0 */
  dma_cfg(CH_IN1,  IN_SRC + 1020u, FB_IN1,  BLK_BYTES);   /* in(2) 页1 */
  dma_cfg(CH_OUT0, FB_OUT0,        OUT_DST, BLK_BYTES);   /* out(1) 页0 */
  dma_clr(CH_IN0);
  dma_clr(CH_IN1);
  dma_clr(CH_OUT0);
  dma_clr(CH_OUT1);

  syst_run();
  t0 = syst_now();

  dma_go(CH_IN0);                   /* in(1) */
  if (dma_wait(CH_IN0)) fail = 1u;
  FIR_CTRL = FIR_B0;                /* FIR(1)：CONT=0 清零历史，页0 */
  if (fir_wait_done(20000)) fail = 1u;

  for (k = 2u; k <= NBLK; k++)
  {
    uint32_t chin   = (k & 1u) ? CH_IN0 : CH_IN1;       /* in(k)   */
    uint32_t chout  = (k & 1u) ? CH_OUT1 : CH_OUT0;     /* out(k-1) */
    uint32_t choutk = (k & 1u) ? CH_OUT0 : CH_OUT1;     /* out(k)   */
    uint32_t chinn  = ((k + 1u) & 1u) ? CH_IN0 : CH_IN1;/* in(k+1)  */

    dma_go(chin);                   /* 启动 in(k)，配置上一轮已写好 */
    if (dma_wait(chin)) fail = 1u;  /* 等输入块到位并清 done */
    dma_go(chout);                  /* 立刻启动 out(k-1)：读另一页，安全 */
    FIR_CTRL = FIR_A((k - 1u) & 1u);/* 点火 FIR(k)，页 P(k)=(k-1)%2 */
    if (k >= 3u)
    {
      if (dma_wait(choutk)) fail = 1u;  /* out(k-2) 必已完成（DMA 任务顺序保证）*/
    }
    dma_cfg(choutk,                 /* 配 out(k)：该通道已空闲 */
            (k & 1u) ? FB_OUT0 : FB_OUT1,
            OUT_DST + (k - 1u) * BLK_BYTES,
            BLK_BYTES);
    if (k + 1u <= NBLK)             /* 配 in(k+1)：该通道已空闲 */
    {
      dma_cfg(chinn,
              IN_SRC + k * BLK_BYTES,
              (k & 1u) ? FB_IN1 : FB_IN0,
              BLK_BYTES);
    }
    if (fir_wait_done(20000)) fail = 1u;  /* FIR(k) 完成 */
  }
  dma_go(CH_OUT1);                  /* 收尾 out(6) */
  if (dma_wait(CH_OUT1)) fail = 1u;

  cyc = syst_stop(t0);

  /* ---------- 运行 B：参考，串行单页 ---------- */
  for (b = 0u; b < NBLK; b++)
  {
    dma_clr(CH_IN0);
    dma_cfg(CH_IN0, IN_SRC + b * BLK_BYTES, FB_IN0, BLK_BYTES);
    dma_go(CH_IN0);
    if (dma_wait(CH_IN0)) fail = 1u;

    FIR_CTRL = (b == 0u) ? FIR_B0 : FIR_A(0u);  /* 首块清历史，之后 CONT 连续 */
    if (fir_wait_done(20000)) fail = 1u;

    dma_clr(CH_OUT0);
    dma_cfg(CH_OUT0, FB_OUT0, REF_DST + b * BLK_BYTES, BLK_BYTES);
    dma_go(CH_OUT0);
    if (dma_wait(CH_OUT0)) fail = 1u;
  }

  err = stream_check();
  stream_report(cyc, err, (int)fail);
}
