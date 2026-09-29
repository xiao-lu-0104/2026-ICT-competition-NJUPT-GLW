#ifndef FIR_STREAM_H
#define FIR_STREAM_H

/* 系统级流式调度演示：双页乒乓 + CONT 连续流 + 长笔 DMA。
   结果通过 print_str（magic 地址）输出三行：
     STREAM cyc=... perblk=...
     STREAM err=...
     STREAM PASS / STREAM FAIL */
void fir_stream_demo(void);

#endif
