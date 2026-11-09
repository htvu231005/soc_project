// Jump to the last word of the address space: the fetch gets DECERR and the
// core must trap with cause 1, tval = pc = 0xFFFF_FFFC (every PC bit above
// bit 1 set). Run with +REBOOT_AFTER_HALT so the PC and trap registers return
// to 0 afterwards.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect instruction access fault at 0xfffffffc\n");
    uart_flush();
    void (*target)(void) = (void (*)(void))0xfffffffcu;
    target();
    uart_puts("FAIL: no trap\n");
    return 1;
}
