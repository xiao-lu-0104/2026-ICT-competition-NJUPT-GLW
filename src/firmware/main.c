#include "fir_hw/fir_demo.h"
#include "fir_hw/fir_stream.h"

/* UART @ 0x40010000: +0x0 data, +0x4 status (b0=tx_busy, b1=rx_vld, b3=tx_full, 16-deep TX FIFO) */
static void uart_putc(char c)
{
  volatile unsigned int *uart_data = (volatile unsigned int *)0x40010000;
  volatile unsigned int *uart_status = (volatile unsigned int *)0x40010004;

  while (*uart_status & 8u);          /* wait until the TX FIFO has room */
  *uart_data = (unsigned int)(unsigned char)c;
}

/* write the line into the sim print buffer (0x2000) AND push it out of the real UART */
void print_str(const char *s)
{
  volatile char *addr = (volatile char *)0x00002000;
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    uart_putc(s[i]);
    i++;
  }

  addr[i] = '\n';
  addr[i + 1] = '\0';
  uart_putc('\n');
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
    while (*uart_status & 8u);
    *uart_data = (unsigned int)(unsigned char)s[i];
    i++;
  }

  addr[i] = '\0';
  while (*uart_status & 8u);
  *uart_data = (unsigned int)'\n';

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
