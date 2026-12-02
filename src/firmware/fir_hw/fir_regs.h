#ifndef FIR_REGS_H
#define FIR_REGS_H

#include <stdint.h>

#define FIR_BASE      0x40000000u
#define FIR_CTRL      (*(volatile uint32_t*)(FIR_BASE + 0x000u))
#define FIR_STATUS    (*(volatile uint32_t*)(FIR_BASE + 0x004u))
#define FIR_TAPNUM    (*(volatile uint32_t*)(FIR_BASE + 0x008u))
#define FIR_BLEN      (*(volatile uint32_t*)(FIR_BASE + 0x00Cu))
#define FIR_COEFF(i)  (*(volatile uint32_t*)(FIR_BASE + 0x100u + (i)*4u))
#define FIR_COEFF_FULL(i) (*(volatile uint32_t*)(FIR_BASE + 0xC00u + (i)*4u))
#define FIR_IN(i)     (*(volatile uint32_t*)(FIR_BASE + 0x400u + (i)*4u))
#define FIR_OUT(i)    (*(volatile uint32_t*)(FIR_BASE + 0x800u + (i)*4u))

#define FIR_ST_BUSY   (1u << 0)
#define FIR_ST_DONE   (1u << 1)

//CTRL bit0 = start (self clearing), bit1 = CONT, bit2 = PACK
//CONT chains blocks as one continuous stream: core keeps coefficients and
//history across blocks; the very first block after reset still does a full
//init. leave CONT=0 for independent blocks (fir_demo golden run)
//PACK packs 2 samples per bus word: write IN_BUF/read OUT_BUF half the
//words, low half = even sample, high half = odd sample, BLEN stays in
//samples and must be even. bus interface only, core and dma unaware
#define FIR_CTRL_START (1u << 0)
#define FIR_CTRL_CONT  (1u << 1)
#define FIR_CTRL_PACK  (1u << 2)
//CTRL bit3 = in_page, bit4 = out_page: per-block buffer page select (ping-pong)
//page0: 0x4000_0000 window; page1: 0x4000_2000 window (in at +0x400, out at +0x800)
#define FIR_CTRL_IN_PG1  (1u << 3)
#define FIR_CTRL_OUT_PG1 (1u << 4)
/* Four-lane builds: 82 independent coefficients, two samples/MAC cycle.
   Clear for the legacy 41-coefficient symmetric fast mode (four/cycle). */
#define FIR_CTRL_GENERAL (1u << 5)

#define FIR_IN_BUF   (FIR_BASE + 0x400u)
#define FIR_OUT_BUF  (FIR_BASE + 0x800u)
#define FIR_IN_BUF_PG1  (FIR_BASE + 0x2400u)
#define FIR_OUT_BUF_PG1 (FIR_BASE + 0x2800u)

/* P01: block performance counters at FIR_BASE+0x18/0x1C/0x20..0x38.
   Frozen snapshot of the LAST block (latched at done); write 1 to SNAP to
   freeze the live set on demand. INW/OUTW count core stream groups consumed/produced
   (one group carries SPC samples), so INW*SPC ~= BLEN. */
#define FIR_P_REG(off)  (*(volatile uint32_t*)(FIR_BASE + (off)))
#define FIR_P_SNAP      FIR_P_REG(0x18u)  /* WO bit0: freeze live counters */
#define FIR_P_VER       FIR_P_REG(0x1Cu)  /* 0x0000_0201 */
#define FIR_P_CYC       FIR_P_REG(0x20u)  /* engine accept -> final out_fire; excludes RAM commit drain */
#define FIR_P_RUN       FIR_P_REG(0x24u)  /* cycles in F_RUN */
#define FIR_P_INW       FIR_P_REG(0x28u)  /* consumed input groups */
#define FIR_P_OUTW      FIR_P_REG(0x2Cu)  /* produced output groups */
#define FIR_P_INWAIT    FIR_P_REG(0x30u)  /* input valid&&!ready cycles */
#define FIR_P_OUTBP     FIR_P_REG(0x34u)  /* output valid&&!ready cycles */
#define FIR_P_BLEN      FIR_P_REG(0x38u)  /* BLEN captured at block start */
#define FIR_P_STEADY_CYC FIR_P_REG(0x40u)
#define FIR_P_STEADY_SAMPLES FIR_P_REG(0x44u)

#endif
