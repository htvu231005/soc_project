// Long run (about 3 million cycles): 20 rounds, each filling 4 KiB with a
// fresh pseudo-random pattern, verifying it through word and halfword reads,
// comparing two CRC-32 implementations (word and byte access), sorting a
// slice, a systolic-array matrix product, timer monotonicity and GPIO loopback.
#include "soc.h"

#define WORDS  1024
#define ROUNDS 20

static uint32_t buf[WORDS];
static uint32_t slice[32];

static uint32_t next(uint32_t x)
{
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    return x;
}

static uint32_t crc_step(uint32_t crc, uint8_t b)
{
    crc ^= b;
    for (int k = 0; k < 8; k++)
        crc = (crc >> 1) ^ (0xEDB88320u & -(crc & 1u));
    return crc;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("long: 20 rounds of memory, crc, sort, accel, timer, gpio\n");
    TIMER_CTRL = TIMER_CTRL_EN;
    GPIO_DIR = 0xFF;
    uint64_t last = timer_read();
    int bad_mem = 0, bad_crc = 0, bad_sort = 0, bad_acc = 0, bad_time = 0, bad_gpio = 0;

    for (int round = 0; round < ROUNDS; round++) {
        uint32_t seed = 0x12345678u + (uint32_t)round * 0x9E3779B9u;
        uint32_t x = seed;
        for (int i = 0; i < WORDS; i++)
            buf[i] = x = next(x);

        x = seed;                                    // verify with mixed access widths
        const volatile uint16_t *h = (const volatile uint16_t *)buf;
        for (int i = 0; i < WORDS; i++) {
            x = next(x);
            uint32_t v = (i & 1) ? ((uint32_t)h[2 * i + 1] << 16 | h[2 * i]) : buf[i];
            if (v != x) bad_mem++;
        }

        uint32_t crc_w = 0xFFFFFFFFu, crc_b = 0xFFFFFFFFu;
        const volatile uint8_t *b = (const volatile uint8_t *)buf;
        for (int i = 0; i < 64; i++) {
            uint32_t w = buf[i];
            for (int k = 0; k < 4; k++)
                crc_w = crc_step(crc_w, (uint8_t)(w >> (8 * k)));
        }
        for (int i = 0; i < 256; i++)
            crc_b = crc_step(crc_b, b[i]);
        if (crc_w != crc_b) bad_crc++;

        for (int i = 0; i < 32; i++)
            slice[i] = buf[i * 32];
        for (int i = 1; i < 32; i++) {
            uint32_t v = slice[i];
            int j = i - 1;
            while (j >= 0 && slice[j] > v) {
                slice[j + 1] = slice[j];
                j--;
            }
            slice[j + 1] = v;
        }
        for (int i = 1; i < 32; i++)
            if (slice[i - 1] > slice[i]) bad_sort++;

        int8_t ma[4][4], mb[4][4];                   // one matrix product per round
        int32_t hw[4][4], ref[4][4];
        const int8_t *src = (const int8_t *)&buf[round * 8];
        for (int i = 0; i < 16; i++) {
            ma[i / 4][i % 4] = src[i];
            mb[i / 4][i % 4] = src[16 + i];
        }
        accel_matmul(ma, mb, hw, 0);
        ref_matmul(ma, mb, ref, 0);
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 4; j++)
                if (hw[i][j] != ref[i][j]) bad_acc++;

        uint64_t now = timer_read();
        if (now <= last) bad_time++;
        last = now;

        GPIO_DOUT = (uint32_t)round * 13u;
        (void)GPIO_DIN;
        if ((GPIO_DIN & 0xFFu) != (((uint32_t)round * 13u) & 0xFFu)) bad_gpio++;

        if ((round & 3) == 3) {
            uart_puts("round ");
            uart_putdec((uint32_t)round + 1);
            uart_puts(" crc ");
            uart_puthex(crc_w);
            uart_putc('\n');
        }
    }
    CHECK(bad_mem == 0);
    CHECK(bad_crc == 0);
    CHECK(bad_sort == 0);
    CHECK(bad_acc == 0);
    CHECK(bad_time == 0);
    CHECK(bad_gpio == 0);
    uart_puts("long cycles=");
    uart_putdec((uint32_t)timer_read());
    uart_putc('\n');
    return soc_errors;
}
