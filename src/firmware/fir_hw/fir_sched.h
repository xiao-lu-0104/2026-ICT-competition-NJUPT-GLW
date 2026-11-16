#ifndef FIR_SCHED_REGS_H
#define FIR_SCHED_REGS_H

#include <stdint.h>
#include "fir_regs.h"

/* P05 block scheduler window: FIR_BASE + 0x300 (32-bit registers) */
#define SCH_BASE      (FIR_BASE + 0x300u)
#define SCH_REG(off)  (*(volatile uint32_t*)(SCH_BASE + (off)))

#define SCH_CTRL      SCH_REG(0x00u)  /* bit0 start, bit2 CONT, bit9 ien */
#define SCH_STATUS    SCH_REG(0x04u)  /* bit0 busy, bit1 done(W1C), bit2 err(W1C),
                                         [15:8] block index, [23:16] err code */
#define SCH_SRC       SCH_REG(0x08u)  /* input block 0 base (bytes) */
#define SCH_DST       SCH_REG(0x0Cu)  /* output block 0 base (bytes) */
#define SCH_STRIDE    SCH_REG(0x10u)  /* bytes per block */
#define SCH_BLEN      SCH_REG(0x14u)  /* samples per block (<= 508, x2 aligned) */
#define SCH_NBLK      SCH_REG(0x18u)  /* number of blocks */
#define SCH_DONE      SCH_REG(0x1Cu)  /* completed block count */

#define SCH_CTRL_START (1u << 0)
#define SCH_CTRL_CONT  (1u << 2)
#define SCH_ST_BUSY    (1u << 0)
#define SCH_ST_DONE    (1u << 1)
#define SCH_ST_ERR     (1u << 2)

#endif
