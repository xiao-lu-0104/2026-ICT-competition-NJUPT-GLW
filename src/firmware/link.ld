ENTRY(Reset_Handler)

MEMORY
{
  RAM : ORIGIN = 0x00000000, LENGTH = 64K
}

SECTIONS
{
  .text : {
    KEEP(*(.vectors))
    *(.text*)
    *(.rodata*)
  } > RAM

  .data : {
    *(.data*)
  } > RAM

  .bss : {
    *(.bss*)
    *(COMMON)
  } > RAM

  /* print_str uses 0x2000, followed by fixed-address demo scratch buffers. */
  ASSERT(. <= 0x2000, "Firmware overlaps the 0x2000 print buffer")

  _estack = ORIGIN(RAM) + LENGTH(RAM);
}
