// Reset entry at 0x0000_0000: stack, global pointer, .bss, then main.
// main's return value goes to soc_exit, which reports and executes ECALL.
    .section .text.init, "ax"
    .globl _start
_start:
    la sp, _stack_top
    .option push
    .option norelax
    la gp, __global_pointer$
    .option pop
    la t0, _bss_start
    la t1, _bss_end
1:
    bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b
2:
    call main
    call soc_exit
3:
    j 3b
