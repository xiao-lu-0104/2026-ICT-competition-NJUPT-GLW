ENTRY(Reset_Handler)
PROVIDE(__fw_limit = 0x2000);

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
  ASSERT(. <= __fw_limit, "Firmware overlaps the print buffer")

  _estack = ORIGIN(RAM) + LENGTH(RAM);
}
