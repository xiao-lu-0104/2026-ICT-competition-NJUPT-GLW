#ifndef DMA_REGS_H
#define DMA_REGS_H

#include <stdint.h>

#define DMA_BASE      0x40001000u
#define DMA_CH(n)     (DMA_BASE + 0x100u + (n)*0x20u)
#define DMA_VER       (DMA_BASE + 0x000u)
#define DMA_GSTATUS   (DMA_BASE + 0x004u)

#define DMA_SRC(p)    (*(volatile uint32_t*)((p) + 0x00u))
#define DMA_DST(p)    (*(volatile uint32_t*)((p) + 0x04u))
#define DMA_LEN(p)    (*(volatile uint32_t*)((p) + 0x08u))
#define DMA_CTRL(p)   (*(volatile uint32_t*)((p) + 0x0Cu))
#define DMA_STATUS(p) (*(volatile uint32_t*)((p) + 0x10u))
#define DMA_NEXT(p)   (*(volatile uint32_t*)((p) + 0x14u))
#define DMA_TRIG(p)   (*(volatile uint32_t*)((p) + 0x18u))

/* CTRL bits */
#define DMA_CTRL_START   (1u << 0)
#define DMA_CTRL_IEN     (1u << 1)
#define DMA_CTRL_BURST4  (1u << 2)
#define DMA_CTRL_BURST8  (2u << 2)
#define DMA_CTRL_BURST16 (3u << 2)
#define DMA_CTRL_SINC    (1u << 4)
#define DMA_CTRL_DINC    (1u << 5)
#define DMA_CTRL_LONG    (1u << 6)   /* long burst: up to 256 beats, clipped at 4KB */

/* STATUS bits */
#define DMA_ST_DONE  (1u << 0)
#define DMA_ST_BUSY  (1u << 1)
#define DMA_ST_ERR   (1u << 2)

/* P01: data-domain performance counter window at 0x4000_1200..0x121F.
   Values are frozen snapshots of the LAST granted task (latched at done/err);
   write 1 to SNAP to freeze the live set on demand (e.g. mid-transfer). */
#define DMA_P_REG(off)  (*(volatile uint32_t*)(DMA_BASE + 0x200u + (off)))
#define DMA_P_VER       DMA_P_REG(0x00u)  /* 0x0000_0201 */
#define DMA_P_CYC       DMA_P_REG(0x04u)  /* granted busy cycles */
#define DMA_P_RBYTES    DMA_P_REG(0x08u)  /* accepted good read bytes */
#define DMA_P_WBYTES    DMA_P_REG(0x0Cu)  /* accepted write bytes (WSTRB popcount) */
#define DMA_P_RWAIT     DMA_P_REG(0x10u)  /* AR/R valid&&!ready cycles */
#define DMA_P_WWAIT     DMA_P_REG(0x14u)  /* AW/W valid&&!ready cycles */
#define DMA_P_BURSTS    DMA_P_REG(0x18u)  /* accepted AR bursts */
#define DMA_P_SNAP      DMA_P_REG(0x1Cu)  /* WO bit0: freeze live counters */

#endif