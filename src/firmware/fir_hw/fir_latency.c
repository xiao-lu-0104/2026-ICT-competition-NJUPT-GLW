/* P00c dedicated N=256 benchmark. Packing/checking/UART outside timing. */
#include "fir_demo.h"
#include "fir_demo_data.h"
#include "dma_regs.h"
void print_str(const char *s);
#define REG(a) (*(volatile uint32_t *)(a))
#define CSR REG(0xe000e010u)
#define RVR REG(0xe000e014u)
#define CVR REG(0xe000e018u)
static void value(const char *label,uint32_t v) {
 char line[64],tmp[12]; unsigned n=0,k=0;
 while (*label) line[k++]=*label++;
 do {tmp[n++]='0'+v%10;v/=10;} while(v);
 while(n) line[k++]=tmp[--n];
 line[k]=0; print_str(line);
}
static void cfg(unsigned ch,uint32_t src,uint32_t dst) {
 uint32_t p=DMA_CH(ch);
 DMA_SRC(p)=src;DMA_DST(p)=dst;DMA_LEN(p)=512;
 DMA_STATUS(p)=DMA_ST_DONE|DMA_ST_ERR;
}
static void go(unsigned ch) {
 DMA_CTRL(DMA_CH(ch))=DMA_CTRL_START|DMA_CTRL_BURST16|DMA_CTRL_LONG|DMA_CTRL_SINC|DMA_CTRL_DINC;
}
static int wait_dma(unsigned ch) {
 unsigned t=200000,s=0;
 do {s=DMA_STATUS(DMA_CH(ch));} while(!(s&(DMA_ST_DONE|DMA_ST_ERR)) && --t);
 return !t || (s&DMA_ST_ERR);
}
void fir_latency_demo(void) {
 volatile uint32_t *in=(volatile uint32_t *)0xd800u,*out=(volatile uint32_t *)0xd000u;
 unsigned i,r; uint32_t t0,cycles,maxerr,got; int d;
 for(i=0;i<128;i++) in[i]=(fir_demo_input[2*i]&65535u)|((fir_demo_input[2*i+1]&65535u)<<16);
 fir_load_coeffs(fir_demo_coeff);
 for(r=0;r<2;r++) {
  for(i=0;i<128;i++) out[i]=0xa55aa55au;
  FIR_CTRL=FIR_CTRL_PACK; FIR_BLEN=256; FIR_STATUS=FIR_ST_DONE;
  cfg(0,0xd800u,FIR_IN_BUF);cfg(1,FIR_OUT_BUF,0xd000u);
  RVR=0xffffffu;CVR=0;CSR=5;t0=CVR;
  go(0);
  if(wait_dma(0)) goto fail;
  FIR_CTRL=FIR_CTRL_START|FIR_CTRL_PACK;
  if(fir_wait_done(200000)) goto fail;
  go(1);
  if(wait_dma(1)) goto fail;
  cycles=(t0-CVR)&0xffffffu;CSR=0;
  maxerr=0;
  for(i=0;i<256;i++) {
   got=(out[i>>1]>>((i&1)*16))&65535u;
   d=(int16_t)got-(int16_t)fir_demo_expect[i];if(d<0)d=-d;
   if((unsigned)d>maxerr)maxerr=d;
  }
  value("LATENCY run=",r);value("LATENCY cpu_cycles=",cycles);value("LATENCY maxerr=",maxerr);
  if(maxerr) goto fail;
  print_str("LATENCY PASS");
 }
 print_str("LATENCY DONE");return;
fail:
 CSR=0;print_str("LATENCY FAIL");
}
