#ifndef FIR_DEMO_H
#define FIR_DEMO_H

#include <stdint.h>
#include "fir_regs.h"

void fir_load_coeffs(const uint32_t *c);
int fir_load_coeffs_general(const int16_t *c);
const uint32_t *fir_demo_coeff_get(void);
int fir_run_one_check(uint32_t n);
int fir_run_one_check_quiet(uint32_t n);
int fir_run_custom(const int16_t *in, int16_t *out, uint32_t n);
void fir_run(int n);
int fir_wait_done(int spin_max);
int16_t fir_read_out(int i);
void fir_demo(void);

#endif
