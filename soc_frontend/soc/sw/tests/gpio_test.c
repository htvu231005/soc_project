// GPIO: reset values, direction, output register, set/clear/toggle, byte
// writes, synchronized inputs. tb_soc drives undriven pins with 0x5AA5 and
// loops driven pins back: gpio_in = (oe & out) | (~oe & 0x5AA5).
#include "soc.h"

#define TB_PATTERN 0x5AA5u
#define PINS_MASK  0xFFFFu          // GPIO_W = 16

static uint32_t din(void)
{
    (void)GPIO_DIN;                 // let the two-flop synchronizer settle
    return GPIO_DIN;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("gpio: dir, dout, set/clr/tgl, byte write, inputs\n");

    CHECK(GPIO_DIR == 0 && GPIO_DOUT == 0);
    CHECK(din() == TB_PATTERN);

    GPIO_DIR = 0x00FF;
    GPIO_DOUT = 0x0012;
    CHECK(GPIO_DIR == 0x00FF && GPIO_DOUT == 0x0012);
    CHECK(din() == ((TB_PATTERN & 0xFF00u) | 0x12u));

    GPIO_SET = 0x00C0;
    CHECK(GPIO_DOUT == 0x00D2);
    GPIO_CLR = 0x0002;
    CHECK(GPIO_DOUT == 0x00D0);
    GPIO_TGL = 0x00FF;
    CHECK(GPIO_DOUT == 0x002F);
    CHECK(din() == ((TB_PATTERN & 0xFF00u) | 0x2Fu));

    GPIO_DIR = 0xFFFFFFFFu;
    GPIO_DOUT = 0xFFFFFFFFu;
    CHECK(GPIO_DIR == PINS_MASK && GPIO_DOUT == PINS_MASK);   // only 16 pins exist
    *(volatile uint8_t *)(GPIO_BASE + 0x05) = 0x3C;           // byte write, bits 15:8
    CHECK(GPIO_DOUT == 0x3CFF);
    CHECK(din() == 0x3CFF);
    CHECK(GPIO_SET == 0 && GPIO_CLR == 0 && GPIO_TGL == 0);   // write-only read as zero

    // walking one and walking zero over every pin, read back through the loop
    for (uint32_t i = 0; i < 16; i++) {
        GPIO_DOUT = 1u << i;
        CHECK(din() == (1u << i));
        GPIO_DOUT = PINS_MASK & ~(1u << i);
        CHECK(din() == (PINS_MASK & ~(1u << i)));
    }
    GPIO_DOUT = 0;
    CHECK(din() == 0);

    GPIO_DIR = 0;
    CHECK(din() == TB_PATTERN);
    return soc_errors;
}
