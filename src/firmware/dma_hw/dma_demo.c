#include "dma_demo.h"

// blocking dma copy, src -> dst, len bytes; returns 0 or -1
int dma_copy(int ch, uint32_t src, uint32_t dst, uint32_t len)
{
    uint32_t p = DMA_CH(ch);
    DMA_SRC(p) = src;
    DMA_DST(p) = dst;
    DMA_LEN(p) = len;
    DMA_STATUS(p) = DMA_ST_DONE | DMA_ST_ERR;
    DMA_CTRL(p) = DMA_CTRL_START | DMA_CTRL_IEN | DMA_CTRL_BURST8
                | DMA_CTRL_SINC | DMA_CTRL_DINC;
    while (!(DMA_STATUS(p) & (DMA_ST_DONE | DMA_ST_ERR)))
    {
    }
    if (DMA_STATUS(p) & DMA_ST_ERR) return -1;
    DMA_STATUS(p) = DMA_ST_DONE;
    return 0;
}

// hardware relay: ch1 moves the FIR output after fir done
void fir_chain_run(uint32_t in_base, uint32_t out_base, uint32_t nbytes)
{
    DMA_SRC(DMA_CH(1)) = FIR_OUT_BUF;
    DMA_DST(DMA_CH(1)) = out_base;
    DMA_LEN(DMA_CH(1)) = nbytes;
    DMA_TRIG(DMA_CH(1)) = 2; //2 = ext trigger: fir done (no START)
    DMA_CTRL(DMA_CH(1)) = DMA_CTRL_IEN | DMA_CTRL_BURST8
                        | DMA_CTRL_SINC | DMA_CTRL_DINC;

    dma_copy(0, in_base, FIR_IN_BUF, nbytes);
    FIR_CTRL = 1u; //start fir; ch1 fires on fir done
    //ch0 input moved by dma_copy above
}