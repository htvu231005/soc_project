// UART with uart_tx looped back to uart_rx (+UART_LOOPBACK): byte echo for
// all 256 values, FIFO order, TX overflow, RX overrun, sticky-flag clearing,
// and a runtime baud divisor change.
#include "soc.h"

static void drain_rx(void)
{
    while (!(UART_RXDATA & UART_RXDATA_EMPTY))
        ;
}

static uint32_t rx_wait(void)
{
    uint32_t v;
    int spins = 0;
    do {
        v = UART_RXDATA;
    } while ((v & UART_RXDATA_EMPTY) && ++spins < 20000);
    return v;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("uart: loopback echo, fifo, overflow, overrun, divisor\n");
    uart_flush();
    drain_rx();                                     // our own text came back too
    UART_STATUS = UART_ST_RX_OVERRUN | UART_ST_RX_FRAME | UART_ST_TX_OVF;
    CHECK((UART_STATUS & 0xE0u) == 0);
    CHECK(UART_DIV == SOC_UART_DIV);

    int bad = 0;                                    // every byte value
    for (int c = 0; c < 256; c++) {
        UART_TXDATA = (uint32_t)c;
        uint32_t v = rx_wait();
        if ((v & UART_RXDATA_EMPTY) || (v & 0xFFu) != (uint32_t)c) bad++;
    }
    CHECK(bad == 0);

    for (int i = 0; i < 4; i++)                     // four queued bytes keep order
        UART_TXDATA = 'a' + i;
    uart_flush();
    CHECK(UART_STATUS & UART_ST_RX_FULL);
    for (int i = 0; i < 4; i++)
        CHECK((rx_wait() & 0x1FFu) == (uint32_t)('a' + i));
    CHECK(UART_RXDATA & UART_RXDATA_EMPTY);

    for (int i = 0; i < 7; i++)                     // shifter + 4 FIFO entries, 2 dropped
        UART_TXDATA = 'A' + i;
    CHECK(UART_STATUS & UART_ST_TX_OVF);
    uart_flush();                                   // 5 bytes sent, RX FIFO holds 4
    CHECK(UART_STATUS & UART_ST_RX_OVERRUN);
    for (int i = 0; i < 4; i++)
        CHECK((rx_wait() & 0x1FFu) == (uint32_t)('A' + i));
    CHECK(UART_RXDATA & UART_RXDATA_EMPTY);
    UART_STATUS = UART_ST_RX_OVERRUN | UART_ST_TX_OVF;
    CHECK((UART_STATUS & (UART_ST_RX_OVERRUN | UART_ST_TX_OVF)) == 0);

    UART_DIV = 8;                                   // both ends follow the new rate
    for (int c = 0x30; c < 0x38; c++) {
        UART_TXDATA = (uint32_t)c;
        CHECK((rx_wait() & 0x1FFu) == (uint32_t)c);
    }
    uart_flush();
    UART_DIV = SOC_UART_DIV;
    CHECK((UART_STATUS & UART_ST_RX_FRAME) == 0);
    // The testbench monitor decodes at the old rate and saw garbage; give it
    // an idle line long enough to resynchronize before the verdict.
    for (volatile int i = 0; i < 200; i++)
        ;
    uart_puts("\n");
    return soc_errors;
}
