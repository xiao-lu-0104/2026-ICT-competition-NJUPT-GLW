#include "dma_demo.h"

/**
	* @brief 		阻塞式DMA
  * @param  	通道 源 终 长度 
  * @retval 	是否成功
  */
int dma_copy(int ch, uint32_t src, uint32_t dst, uint32_t len)
{
    uint32_t p = DMA_CH(ch);
    DMA_SRC(p)  = src;
    DMA_DST(p)  = dst;
    DMA_LEN(p)  = len;                                  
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

/**
	* @brief 		硬件接力DMA：CH1 等 FIR done 自动搬出
  * @param  	输入地址 输出地址 长度 
  * @retval 	无
  */
void fir_chain_run(uint32_t in_base, uint32_t out_base, uint32_t nbytes)
{
    DMA_SRC(DMA_CH(1)) = FIR_OUT_BUF;
    DMA_DST(DMA_CH(1)) = out_base;
    DMA_LEN(DMA_CH(1)) = nbytes;
    DMA_TRIG(DMA_CH(1)) = 2;                       //2=外部事件：FIR done 触发（不带START）
    DMA_CTRL(DMA_CH(1)) = DMA_CTRL_IEN | DMA_CTRL_BURST8
                        | DMA_CTRL_SINC | DMA_CTRL_DINC;   

    dma_copy(0, in_base, FIR_IN_BUF, nbytes);
    FIR_CTRL = 1u;                    //start fir; ch1 fires on fir done
    //ch0 input moved by dma_copy above
              
     


}