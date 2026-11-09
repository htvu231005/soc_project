// Load from an unmapped address: the crossbar answers DECERR and the core
// must trap with cause 5 (load access fault), tval = 0x3000_0000.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect load access fault at 0x30000000\n");
    uart_flush();
    volatile uint32_t v = REG32(0x30000000u);
    (void)v;
    uart_puts("FAIL: no trap\n");
    return 1;
}
