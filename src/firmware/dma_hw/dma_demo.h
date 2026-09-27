#ifndef DMA_DEMO_H
#define DMA_DEMO_H

#include "dma_regs.h"
#include "fir_regs.h"

int dma_copy(int ch, uint32_t src, uint32_t dst, uint32_t len);
void fir_chain_run(uint32_t in_base, uint32_t out_base, uint32_t nbytes);

#endif