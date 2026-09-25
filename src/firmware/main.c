int main(void)
{
  volatile char *addr = (volatile char *)0x00002000;

  const char *s = "Hello";
  int i = 0;

  while(s[i])
  {
    addr[i] = s[i];
    i++;
  }

  addr[i] = '\0';

  while(1);
  return 0;
}
