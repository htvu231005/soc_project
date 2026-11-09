/* RV32I SoC: everything in the 16 KiB SRAM at 0x0000_0000 (preloaded image). */
OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    SRAM (rwx) : ORIGIN = 0x00000000, LENGTH = 16K
}

SECTIONS
{
    .text : {
        KEEP(*(.text.init))
        *(.text .text.*)
    } > SRAM
    .rodata : {
        *(.rodata .rodata.* .srodata .srodata.*)
    } > SRAM
    .data : ALIGN(4) {
        *(.data .data.* .sdata .sdata.*)
    } > SRAM
    __global_pointer$ = ADDR(.data) + 0x800;
    .bss (NOLOAD) : ALIGN(4) {
        _bss_start = .;
        *(.sbss .sbss.* .bss .bss.* COMMON)
        . = ALIGN(4);
        _bss_end = .;
    } > SRAM
    _stack_top = ORIGIN(SRAM) + LENGTH(SRAM);
    /* Keep at least 1 KiB for the stack. */
    ASSERT(_bss_end + 1024 <= _stack_top, "program too large for SRAM")
}
