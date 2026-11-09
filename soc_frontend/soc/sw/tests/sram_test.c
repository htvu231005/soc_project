// SRAM through AXI4-Lite: byte/half/word lanes, sign extension, and a
// march-style pattern test over 2 KiB while instructions are fetched from
// the same single-port SRAM.
#include "soc.h"

static volatile uint32_t lanes[4];
static uint32_t region[512];

// GCC may lower signed byte/half loads to LBU/LHU plus shifts; issue the
// real LB/LH instructions so the core's sign extension is exercised.
static int32_t load_lb(const volatile void *p)
{
    int32_t v;
    __asm__ volatile("lb %0, 0(%1)" : "=r"(v) : "r"(p) : "memory");
    return v;
}

static int32_t load_lh(const volatile void *p)
{
    int32_t v;
    __asm__ volatile("lh %0, 0(%1)" : "=r"(v) : "r"(p) : "memory");
    return v;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("sram: lanes, sign extension, march over 2 KiB\n");

    volatile uint8_t *b = (volatile uint8_t *)lanes;
    volatile uint16_t *h = (volatile uint16_t *)lanes;

    lanes[0] = 0x11223344u;
    CHECK(b[0] == 0x44 && b[1] == 0x33 && b[2] == 0x22 && b[3] == 0x11);   // little endian
    b[1] = 0xAA;                                        // SB lane 1
    CHECK(lanes[0] == 0x1122AA44u);
    h[1] = 0xBEEF;                                      // SH upper half
    CHECK(lanes[0] == 0xBEEFAA44u);
    CHECK(h[0] == 0xAA44u);                             // LHU
    CHECK(h[1] == 0xBEEFu);
    CHECK(load_lh(&h[1]) == -16657);                    // LH sign-extends 0xBEEF
    CHECK(load_lh(&h[0]) == -21948);                    // LH sign-extends 0xAA44
    CHECK(load_lb(&b[1]) == -86);                       // LB sign-extends 0xAA
    CHECK(load_lb(&b[0]) == 0x44);                      // LB, positive byte
    CHECK(load_lb(&b[3]) == -66);                       // LB lane 3, 0xBE
    CHECK(b[1] == 0xAAu);                               // LBU zero-extends
    for (int i = 0; i < 4; i++)
        b[4 + i] = (uint8_t)(0x80 + i);                 // SB to every lane
    CHECK(lanes[1] == 0x83828180u);
    h[4] = 0x1234;                                      // SH to both halves
    h[5] = 0x5678;
    CHECK(lanes[2] == 0x56781234u);
    lanes[3] = 0xFFFFFFFFu;
    b[13] = 0x00;                                       // clear one byte only
    CHECK(lanes[3] == 0xFFFF00FFu);

    int bad = 0;
    for (int pass = 0; pass < 2; pass++) {
        uint32_t seed = pass ? 0xA5A5A5A5u : 0x12345678u;
        for (int i = 0; i < 512; i++)
            region[i] = seed ^ (uint32_t)i * 0x9E3779B9u;
        for (int i = 0; i < 512; i++) {                 // up: read, then complement
            if (region[i] != (seed ^ (uint32_t)i * 0x9E3779B9u)) bad++;
            region[i] = ~region[i];
        }
        for (int i = 511; i >= 0; i--)                  // down: check the complement
            if (region[i] != ~(seed ^ (uint32_t)i * 0x9E3779B9u)) bad++;
    }
    CHECK(bad == 0);
    return soc_errors;
}
