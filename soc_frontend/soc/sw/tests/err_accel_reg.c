// Read of an undefined accelerator register: the slot answers SLVERR and
// the core must trap with cause 5 (load access fault).
#include "soc.h"

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("expect load access fault at 0x20000100\n");
    uart_flush();
    volatile uint32_t v = REG32(ACCEL_BASE + 0x100u);
    (void)v;
    uart_puts("FAIL: no trap\n");
    return 1;
}
