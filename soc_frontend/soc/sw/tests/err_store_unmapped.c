// Store to an unmapped address through the whole SoC: the crossbar takes AW
// and W, answers DECERR, and the core must trap with cause 7 (store access
// fault), tval = 0x3000_0004.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect store access fault at 0x30000004\n");
    uart_flush();
    REG32(0x30000004u) = 0xCAFEF00Du;
    uart_puts("FAIL: no trap\n");
    return 1;
}
