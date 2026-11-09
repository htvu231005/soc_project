// Timer: reset values, enable, prescaler ratio, stop, 64-bit carry,
// compare/match flag.
#include "soc.h"

static void delay(int n)
{
    for (volatile int i = 0; i < n; i++)
        ;
}

static uint32_t elapsed(int loops)
{
    uint32_t t0 = TIMER_MTIME_LO;
    delay(loops);
    return TIMER_MTIME_LO - t0;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("timer: reset, prescaler, stop, carry, compare\n");

    CHECK(TIMER_CTRL == 0 && TIMER_PRESCALE == 0);
    CHECK(TIMER_MTIME_LO == 0 && TIMER_MTIME_HI == 0);
    CHECK(TIMER_MTIMECMP_LO == 0xFFFFFFFFu && TIMER_MTIMECMP_HI == 0xFFFFFFFFu);
    CHECK((TIMER_STATUS & TIMER_STATUS_MATCH) == 0);

    TIMER_CTRL = TIMER_CTRL_EN;                         // one tick per clock
    uint32_t d0 = elapsed(50);
    TIMER_PRESCALE = 9;                                 // one tick per 10 clocks
    uint32_t d1 = elapsed(50);
    TIMER_PRESCALE = 0;
    uart_puts("50 loops: ");
    uart_putdec(d0);
    uart_puts(" ticks /1, ");
    uart_putdec(d1);
    uart_puts(" ticks /10\n");
    CHECK(d0 > 100);
    CHECK(d1 + 2 >= d0 / 10 && d1 <= d0 / 10 + 2);

    TIMER_CTRL = 0;                                     // stopped counter holds
    uint32_t held = TIMER_MTIME_LO;
    delay(10);
    CHECK(TIMER_MTIME_LO == held);

    TIMER_MTIME_HI = 0;                                 // carry into the high word
    TIMER_MTIME_LO = 0xFFFFFFF0u;
    TIMER_CTRL = TIMER_CTRL_EN;
    delay(10);
    uint64_t t = timer_read();
    CHECK((uint32_t)(t >> 32) == 1);

    TIMER_CTRL = 0;                                     // compare
    TIMER_MTIME_LO = 0;
    TIMER_MTIME_HI = 0;
    TIMER_MTIMECMP_HI = 0;
    TIMER_MTIMECMP_LO = 600;
    CHECK((TIMER_STATUS & TIMER_STATUS_MATCH) == 0);
    TIMER_CTRL = TIMER_CTRL_EN | TIMER_CTRL_IRQ_EN;
    CHECK(TIMER_CTRL == (TIMER_CTRL_EN | TIMER_CTRL_IRQ_EN));
    int spins = 0;
    while (!(TIMER_STATUS & TIMER_STATUS_MATCH) && ++spins < 10000)
        ;
    CHECK(spins < 10000);
    CHECK(TIMER_MTIME_LO >= 600);
    TIMER_MTIMECMP_HI = 1;                              // compare moved ahead
    CHECK((TIMER_STATUS & TIMER_STATUS_MATCH) == 0);
    return soc_errors;
}
