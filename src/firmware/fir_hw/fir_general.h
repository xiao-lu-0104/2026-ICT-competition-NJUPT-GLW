#ifndef FIR_GENERAL_H
#define FIR_GENERAL_H
#include <stdint.h>
int16_t fir_reference_q15(const int16_t *in, const int16_t *coeff, uint32_t index);
void fir_general_demo(void);
void fir_coefficients_uart(void);
void fir_uart_latency(void);
void fir_restore_demo_if_needed(void);
#endif
