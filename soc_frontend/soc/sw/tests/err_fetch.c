// Jump into the peripheral window: the instruction port may only reach the
// SRAM, so the fetch gets DECERR and the core must trap with cause 1
// (instruction access fault), tval = 0x1000_0000.
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect instruction access fault at 0x10000000\n");
    uart_flush();
    void (*target)(void) = (void (*)(void))0x10000000u;
    target();
    uart_puts("FAIL: no trap\n");
    return 1;
}
