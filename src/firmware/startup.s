  .syntax unified
  .thumb

  .global _estack
  .global Reset_Handler

  .section .vectors, "a"
  .word _estack
  .word Reset_Handler

  .section .text
  .thumb_func
Reset_Handler:
  bl main
  b .
