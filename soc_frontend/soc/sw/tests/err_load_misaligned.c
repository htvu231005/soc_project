// Misaligned word load from 0xFFFF_FFFF: the core must trap with cause 4
// (load address misaligned) before any bus access, tval = 0xFFFF_FFFF.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect load address misaligned at 0xffffffff\n");
    uart_flush();
    // inline asm: for a known misaligned pointer GCC would emit byte loads
    uint32_t addr = 0xffffffffu, v;
    __asm__ volatile("lw %0, 0(%1)" : "=r"(v) : "r"(addr) : "memory");
    (void)v;
    uart_puts("FAIL: no trap\n");
    return 1;
}
