#include "soc.h"

int soc_errors;

void uart_init(uint32_t div)
{
    uart_flush();
    UART_DIV = div;
}

void uart_putc(char c)
{
    while (UART_TXDATA & UART_TXDATA_FULL)
        ;
    UART_TXDATA = (uint8_t)c;
}

void uart_puts(const char *s)
{
    while (*s)
        uart_putc(*s++);
}

void uart_puthex(uint32_t v)
{
    static const char digits[] = "0123456789abcdef";
    for (int shift = 28; shift >= 0; shift -= 4)
        uart_putc(digits[(v >> shift) & 15]);
}

void uart_putdec(uint32_t v)
{
    char buf[11];
    int n = 0;
    do {
        buf[n++] = (char)('0' + v % 10);
        v /= 10;
    } while (v);
    while (n)
        uart_putc(buf[--n]);
}

// Wait until every queued byte, including its stop bit, has left the pin.
void uart_flush(void)
{
    while (!(UART_STATUS & UART_ST_TX_IDLE))
        ;
}

// Consistent 64-bit read of a counter that may carry between the halves.
uint64_t timer_read(void)
{
    uint32_t hi, lo;
    do {
        hi = TIMER_MTIME_HI;
        lo = TIMER_MTIME_LO;
    } while (hi != TIMER_MTIME_HI);
    return ((uint64_t)hi << 32) | lo;
}

// Print the verdict, drain the UART, then halt the core with ECALL.
void soc_exit(int code)
{
    if (code == 0) {
        uart_puts("PASS\n");
    } else {
        uart_puts("FAIL ");
        uart_putdec((uint32_t)code);
        uart_putc('\n');
    }
    uart_flush();
    for (;;)
        __asm__ volatile("ecall");
}

static uint32_t pack(const int8_t *v)
{
    return (uint32_t)(uint8_t)v[0] | (uint32_t)(uint8_t)v[1] << 8 |
           (uint32_t)(uint8_t)v[2] << 16 | (uint32_t)(uint8_t)v[3] << 24;
}

void accel_matmul(const int8_t a[4][4], const int8_t b[4][4], int32_t c[4][4], int accumulate)
{
    for (int i = 0; i < 4; i++) {
        ACCEL_A(i) = pack(a[i]);
        ACCEL_B(i) = pack(b[i]);
    }
    ACCEL_CTRL = ACCEL_CTRL_START | (accumulate ? ACCEL_CTRL_ACCUM : 0);
    while (!(ACCEL_STATUS & ACCEL_ST_DONE))
        ;
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            c[i][j] = (int32_t)ACCEL_C(i, j);
}

// Sign-extend the low 20 bits, as the hardware accumulator wraps.
static int32_t wrap20(int32_t v)
{
    return (int32_t)((uint32_t)v << 12) >> 12;
}

void ref_matmul(const int8_t a[4][4], const int8_t b[4][4], int32_t c[4][4], int accumulate)
{
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) {
            int32_t sum = accumulate ? c[i][j] : 0;
            for (int k = 0; k < 4; k++)
                sum += (int32_t)a[i][k] * b[k][j];
            c[i][j] = wrap20(sum);
        }
}
