/* Included only in generated main_audio.c. No grading firmware change. */
#define AUDIO_REG(off) (*(volatile unsigned int *)(FIR_BASE + (off)))
#define AUDIO_CTRL AUDIO_REG(0x200u)
#define AUDIO_STATUS AUDIO_REG(0x204u)
static int audio_wait(unsigned int active)
{
  unsigned int i;
  for (i=0;i<1000000u;i++)
    if (((AUDIO_STATUS>>1)&1u)==active && (active || !(FIR_STATUS&1u))) return 0;
  print_str("AUDIO TIMEOUT");
  return -1;
}
static int audio_stop(void)
{
  AUDIO_CTRL=0u;
  return audio_wait(0u);
}
static int audio_snapshot(void)
{
  unsigned int i;
  AUDIO_REG(0x210u)=1u;
  for (i=0;i<1000000u;i++)
    if ((AUDIO_STATUS&24u)==16u) return 0;
  print_str("AUDIO SNAP TIMEOUT");
  return -1;
}
static void audio_status(void)
{
  if (audio_snapshot()) return;
  print_kv("AUDIO status=",AUDIO_STATUS);
  print_kv("AUDIO in_samples=",AUDIO_REG(0x214u));
  print_kv("AUDIO out_samples=",AUDIO_REG(0x218u));
  print_kv("AUDIO rx_overruns=",AUDIO_REG(0x208u));
  print_kv("AUDIO tx_underruns=",AUDIO_REG(0x20cu));
  print_str("AUDIO SNAP PASS");
}
static void audio_start(unsigned int bypass)
{
  if (!(AUDIO_CTRL&1u)) {
    if (audio_stop()) return;
    fir_load_coeffs(fir_demo_coeff_get());
  }
  AUDIO_CTRL=1u|(bypass<<1);
  if (audio_wait(1u)) return;
#ifndef FW_SIM_PRINT_ONLY
  /* ADC initialization/analog fade-in is not part of steady-state counting. */
  SYST_RVR=FW_CPU_HZ/1000u-1u;
  SYST_CVR=0u; SYST_CSR=5u;
  for (unsigned int i=0;i<500u;i++) while (!(SYST_CSR&(1u<<16)));
  SYST_CSR=0u;
#endif
  print_str(bypass?"AUDIO BYPASS ACTIVE":"AUDIO FIR ACTIVE");
  audio_status();
}
#ifdef FW_AUDIO_SELFTEST
static void audio_cpu_selftest(void)
{
  print_str("AUDIO CPU START");
  if (AUDIO_REG(0x21cu)!=0x100u) {print_str("AUDIO CPU FAIL version");return;}
  fir_load_coeffs(fir_demo_coeff_get());
  AUDIO_CTRL=3u;
  if (audio_wait(1u) || audio_snapshot()) return;
  AUDIO_CTRL=1u;
  if (AUDIO_CTRL!=1u) {print_str("AUDIO CPU FAIL mode");return;}
  if (audio_stop()) return;
  if ((AUDIO_STATUS&3u) || fir_run_one_check_quiet(64u)) {
    print_str("AUDIO CPU FAIL restore");return;
  }
  print_str("AUDIO CPU CTRL PASS");
}

#endif
