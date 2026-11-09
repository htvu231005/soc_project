// CPU workload with known answers: sorting, CRC-32, recursion, libgcc
// multiply/divide, string handling. Reports the cycle count from the timer.
#include "soc.h"

static uint32_t data[96];

static void insertion_sort(uint32_t *a, int n)
{
    for (int i = 1; i < n; i++) {
        uint32_t v = a[i];
        int j = i - 1;
        while (j >= 0 && a[j] > v) {
            a[j + 1] = a[j];
            j--;
        }
        a[j + 1] = v;
    }
}

static uint32_t crc32(const char *s)
{
    uint32_t crc = 0xFFFFFFFFu;
    while (*s) {
        crc ^= (uint8_t)*s++;
        for (int k = 0; k < 8; k++)
            crc = (crc >> 1) ^ (0xEDB88320u & -(crc & 1u));
    }
    return ~crc;
}

static int fib(int n)
{
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

static int str_len(const char *s)
{
    int n = 0;
    while (s[n])
        n++;
    return n;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("algo: sort, crc32, fib, mul/div\n");
    TIMER_CTRL = TIMER_CTRL_EN;
    uint32_t t0 = TIMER_MTIME_LO;

    uint32_t x = 2463534242u, sum = 0;
    for (int i = 0; i < 96; i++) {
        x ^= x << 13; x ^= x >> 17; x ^= x << 5;      // xorshift32
        data[i] = x;
        sum += x;
    }
    insertion_sort(data, 96);
    int sorted = 1;
    uint32_t sum2 = 0;
    for (int i = 0; i < 96; i++) {
        if (i && data[i - 1] > data[i]) sorted = 0;
        sum2 += data[i];
    }
    CHECK(sorted && sum == sum2);

    CHECK(crc32("123456789") == 0xCBF43926u);        // standard check value
    CHECK(fib(15) == 610);
    CHECK(str_len("RV32I SoC") == 9);

    volatile uint32_t a = 0xFFFFFFFFu, b = 7, m1 = 12345, m2 = 6789;
    volatile int32_t sa = -100, sb = 7;
    CHECK(a / b == 613566756u && a % b == 3);
    CHECK(sa / sb == -14 && sa % sb == -2);
    CHECK(m1 * m2 == 83810205u);
    CHECK((uint64_t)a * a == 0xFFFFFFFE00000001ull);

    uint32_t cycles = TIMER_MTIME_LO - t0;
    uart_puts("algo cycles=");
    uart_putdec(cycles);
    uart_putc('\n');
    return soc_errors;
}
