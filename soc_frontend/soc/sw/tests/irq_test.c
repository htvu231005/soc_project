// Interrupt request lines of the timer and the accelerator. The core has no
// interrupt input yet, so the testbench (+IRQ_TO_GPIO) feeds them into
// gpio_in[14] (timer) and gpio_in[15] (accelerator) and the firmware checks
// their level: enable gating, match/compare, done and its W1C clearing.
#include "soc.h"

#define IRQ_TIMER (1u << 14)
#define IRQ_ACCEL (1u << 15)

static uint32_t irqs(void)
{
    (void)GPIO_DIN;                                 // two-flop synchronizer delay
    return GPIO_DIN & (IRQ_TIMER | IRQ_ACCEL);
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("irq: timer and accelerator request lines\n");
    GPIO_DIR = 0;
    CHECK(irqs() == 0);

    TIMER_MTIMECMP_HI = 0;
    TIMER_MTIMECMP_LO = 200;
    TIMER_CTRL = TIMER_CTRL_EN;                     // match without irq enable
    int spins = 0;
    while (!(TIMER_STATUS & TIMER_STATUS_MATCH) && ++spins < 10000)
        ;
    CHECK(spins < 10000);
    CHECK(irqs() == 0);
    TIMER_CTRL = TIMER_CTRL_EN | TIMER_CTRL_IRQ_EN;
    CHECK(irqs() == IRQ_TIMER);
    TIMER_MTIMECMP_HI = 1;                          // compare moved ahead: request drops
    CHECK(irqs() == 0);
    TIMER_MTIMECMP_HI = 0;
    CHECK(irqs() == IRQ_TIMER);
    TIMER_CTRL = TIMER_CTRL_EN;                     // irq disabled again
    CHECK(irqs() == 0);
    TIMER_CTRL = 0;

    static const int8_t two[4][4] = {{2, 0, 0, 0}, {0, 2, 0, 0}, {0, 0, 2, 0}, {0, 0, 0, 2}};
    int32_t c[4][4];
    accel_matmul(two, two, c, 0);                   // returns once done is set
    CHECK(irqs() == IRQ_ACCEL);
    CHECK(c[0][0] == 4 && c[0][1] == 0);
    ACCEL_STATUS = ACCEL_ST_DONE;                   // W1C clears the request
    CHECK(irqs() == 0);
    accel_matmul(two, two, c, 1);                   // a new run raises it again
    CHECK(irqs() == IRQ_ACCEL);
    CHECK(c[3][3] == 8);
    ACCEL_STATUS = ACCEL_ST_DONE;
    CHECK(irqs() == 0);
    return soc_errors;
}
