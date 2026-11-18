#ifndef FIR_STREAM_H
#define FIR_STREAM_H

/* streaming demo: dual-page ping-pong + CONT + long-burst DMA.
   results are printed as three lines through print_str:
     STREAM cyc=... perblk=...
     STREAM err=...
     STREAM PASS / STREAM FAIL */
void fir_stream_demo(void);
#ifdef FW_ENABLE_SCHED
void fir_sched_compare(void);
#endif

#endif
