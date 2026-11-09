// Run code from the upper SRAM. The image only fills the first few KiB, so
// fetches never reach PC bits 12/13 otherwise. The program stores a small
// loop at 0x3000 and 0x1400 (data writes through the D-port), reads it back,
// then calls it through the I-port.
#include "soc.h"

// int f(int a, int n) { do { a++; } while (--n); return a; }
static const uint32_t loop_code[4] = {
    0x00150513u,    // addi a0, a0, 1
    0xfff58593u,    // addi a1, a1, -1
    0xfe059ce3u,    // bne  a1, x0, -8
    0x00008067u,    // ret
};

static int place_and_call(uint32_t addr, int a, int n)
{
    volatile uint32_t *dst = (volatile uint32_t *)addr;
    for (int i = 0; i < 4; i++)
        dst[i] = loop_code[i];
    for (int i = 0; i < 4; i++)
        if (dst[i] != loop_code[i])
            return -1;
    int (*fn)(int, int) = (int (*)(int, int))addr;
    return fn(a, n);
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    CHECK(place_and_call(0x3000u, 5, 7) == 12);
    CHECK(place_and_call(0x1400u, -3, 3) == 0);
    CHECK(place_and_call(0x2800u, 100, 1) == 101);
    return soc_errors;
}
