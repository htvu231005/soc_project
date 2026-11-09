// Misaligned halfword store to 0xFFFF_FFFD: the core must trap with cause 6
// (store address misaligned) before any bus access, tval = 0xFFFF_FFFD.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect store address misaligned at 0xfffffffd\n");
    uart_flush();
    // inline asm: for a known misaligned pointer GCC would emit byte stores
    uint32_t addr = 0xfffffffdu, v = 0x1234u;
    __asm__ volatile("sh %0, 0(%1)" : : "r"(v), "r"(addr) : "memory");
    uart_puts("FAIL: no trap\n");
    return 1;
}
