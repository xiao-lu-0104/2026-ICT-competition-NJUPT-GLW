  .syntax unified
  .thumb

  .global _estack
  .global Reset_Handler

  .section .vectors, "a"
  .word _estack
  .word Reset_Handler
  .rept 14
  .word Fault_Handler
  .endr

  .section .text
  .thumb_func
Reset_Handler:
  bl main
  b .

  .align 2
fault_str:
  .asciz "FAULT"
  .thumb_func
Fault_Handler:
  ldr r0, =fault_str
  bl print_str
  b .
