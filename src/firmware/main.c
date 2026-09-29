#include "fir_hw/fir_demo.h"
#include "fir_hw/fir_stream.h"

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
  const char *s = "Hello";
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    i++;
  }

  addr[i] = '\0';

  fir_demo();
  fir_stream_demo();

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
