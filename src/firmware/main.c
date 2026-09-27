void print_str(const char *s)
{
  volatile char *addr = (volatile char *)0x00002000;
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    i++;
  }

  addr[i] = '\n';
  addr[i + 1] = '\0';
}

int main(void)
{
  volatile char *addr = (volatile char *)0x00002000;
  volatile unsigned int *uart_data = (volatile unsigned int *)0x40010000;
  volatile unsigned int *uart_status = (volatile unsigned int *)0x40010004;
  volatile unsigned int *in_buf = (volatile unsigned int *)0x00003000;
  volatile unsigned int *out_buf = (volatile unsigned int *)0x00003200;
  volatile unsigned int *fir_ctrl = (volatile unsigned int *)0x40000000;
  volatile unsigned int *fir_blen = (volatile unsigned int *)0x4000000C;
  volatile unsigned int *fir_coeff = (volatile unsigned int *)0x40000100;
  volatile unsigned int *dma0 = (volatile unsigned int *)0x40001100;
  volatile unsigned int *dma1 = (volatile unsigned int *)0x40001120;

  const char *s = "Hello";
  int i = 0;
  unsigned int acc;
  unsigned int err;

  while(s[i])
  {
    addr[i] = s[i];
    i++;
  }

  addr[i] = '\0';

  //fill input all 1, coeff c[i] = i + 1
  for(i = 0; i < 64; i++)
    in_buf[i] = 1;
  for(i = 0; i < 41; i++)
    fir_coeff[i] = i + 1;
  *fir_blen = 64;

  //dma ch1: fir out to sram, wait fir done
  dma1[0] = 0x40000800;
  dma1[1] = (unsigned int)out_buf;
  dma1[2] = 64 * 4;
  dma1[4] = 0x5;
  dma1[3] = (3 << 2) | (1 << 4) | (1 << 5);
  dma1[6] = 2;

  //dma ch0: sram to fir in, software start
  dma0[0] = (unsigned int)in_buf;
  dma0[1] = 0x40000400;
  dma0[2] = 64 * 4;
  dma0[4] = 0x5;
  dma0[3] = (3 << 2) | (1 << 4) | (1 << 5) | 1;
  while(!(dma0[4] & 1));

  //start fir, chain back when fir done
  *fir_ctrl = 1;
  while(!(dma1[4] & 1));

  //compare with prefix sums of symmetric coefficients
  acc = 0;
  err = 0;
  for(i = 0; i < 64; i++)
  {
    if(i <= 81)
      acc += (i <= 40) ? (i + 1) : (82 - i);
    if((out_buf[i] & 0xFFFF) != acc)
      err++;
  }

  if(err == 0)
    print_str("Chain OK");
  else
    print_str("Chain FAIL");

  while(1)
  {
    if(*uart_status & 2)
    {
      unsigned int c = *uart_data & 0xFF;
      while(*uart_status & 1);
      *uart_data = c;
    }
  }
  return 0;
}
