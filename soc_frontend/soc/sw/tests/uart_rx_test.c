// UART receiver driven by the testbench (+UART_RX_DRIVE): 32 frames, the
// first 16 back to back at the nominal rate, then 8 at -3 % and 8 at +3 %
// baud; then a frame whose stop bit stays low for three bit times (must be
// dropped and flag a framing error, without creating a spurious byte), then
// 0x5A. GPIO 0 tells the testbench that the firmware is listening, GPIO 1
// that it is ready for the broken frame.
#include "soc.h"

#define FRAMES 32

static uint8_t got[FRAMES];

static uint32_t rx_wait(void)
{
    uint32_t v;
    int spins = 0;
    do {
        v = UART_RXDATA;
    } while ((v & UART_RXDATA_EMPTY) && ++spins < 100000);
    return v;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("uart rx: external frames, +-3% baud, framing error\n");
    uart_flush();
    UART_STATUS = UART_ST_RX_OVERRUN | UART_ST_RX_FRAME | UART_ST_TX_OVF;
    GPIO_DIR = 1;
    GPIO_DOUT = 1;                                  // ready: testbench starts sending

    int received = 0;
    for (int i = 0; i < FRAMES; i++) {              // no printing while frames arrive
        uint32_t v = rx_wait();
        if (v & UART_RXDATA_EMPTY)
            break;
        got[i] = (uint8_t)v;
        received++;
    }
    CHECK(received == FRAMES);
    int bad = 0;
    for (int i = 0; i < received; i++)
        if (got[i] != (uint8_t)(i * 37 + 11)) bad++;
    CHECK(bad == 0);
    CHECK((UART_STATUS & (UART_ST_RX_OVERRUN | UART_ST_RX_FRAME)) == 0);
    GPIO_DIR = 3;
    GPIO_DOUT = 3;                                  // now send the broken frame

    uint32_t v = rx_wait();                         // the broken frame must not appear
    CHECK((v & 0x1FFu) == 0x5Au);
    CHECK(UART_STATUS & UART_ST_RX_FRAME);
    CHECK(UART_RXDATA & UART_RXDATA_EMPTY);
    UART_STATUS = UART_ST_RX_FRAME;
    CHECK((UART_STATUS & UART_ST_RX_FRAME) == 0);
    GPIO_DOUT = 0;
    uart_puts("received ");
    uart_putdec((uint32_t)received);
    uart_puts(" frames\n");
    return soc_errors;
}
