// Store to an APB slot without a slave (0x1000_5000): PSLVERR -> SLVERR,
// the core must trap with cause 7 (store access fault).
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect store access fault at 0x10005000\n");
    uart_flush();
    REG32(0x10005000u) = 0x12345678u;
    uart_puts("FAIL: no trap\n");
    return 1;
}
