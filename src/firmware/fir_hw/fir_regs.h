#ifndef FIR_REGS_H
#define FIR_REGS_H

#include <stdint.h>

#define FIR_BASE      0x40000000u
#define FIR_CTRL      (*(volatile uint32_t*)(FIR_BASE + 0x000u))
#define FIR_STATUS    (*(volatile uint32_t*)(FIR_BASE + 0x004u))
#define FIR_TAPNUM    (*(volatile uint32_t*)(FIR_BASE + 0x008u))
#define FIR_BLEN      (*(volatile uint32_t*)(FIR_BASE + 0x00Cu))
#define FIR_COEFF(i)  (*(volatile uint32_t*)(FIR_BASE + 0x100u + (i)*4u))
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

#define FIR_IN_BUF   (FIR_BASE + 0x400u)
#define FIR_OUT_BUF  (FIR_BASE + 0x800u)

#endif