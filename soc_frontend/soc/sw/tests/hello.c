// Smoke test: boot, stack, .bss, UART output, libgcc division.
#include "soc.h"

static uint32_t zeroed[8];

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("Hello from the RV32I SoC (AXI4-Lite + APB)\n");
    uart_puts("hex 0x");
    uart_puthex(0xC0FFEE42u);
    uart_puts(" dec ");
    uart_putdec(1234567890u);
    uart_putc('\n');
    for (int i = 0; i < 8; i++)
        CHECK(zeroed[i] == 0);
    return soc_errors;
}
