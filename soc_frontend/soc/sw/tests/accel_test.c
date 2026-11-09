// Lab 2 accelerator (4x4 int8 systolic array) over AXI4-Lite: ID, register
// read-back and byte writes, reset state of C, identity products, extreme
// values, 24 random products against software, accumulate mode including the
// 20-bit wrap-around, and done/W1C.
#include "soc.h"

static int same(const int32_t x[4][4], const int32_t y[4][4])
{
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            if (x[i][j] != y[i][j]) return 0;
    return 1;
}

static void fill(int8_t m[4][4], int8_t v)
{
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            m[i][j] = v;
}

int main(void)
{
    uart_init(SOC_UART_DIV);
    uart_puts("accel: systolic 4x4 int8, registers, products, accumulate\n");
    int8_t a[4][4], b[4][4], eye[4][4];
    int32_t hw[4][4], ref[4][4];

    CHECK(ACCEL_ID == 0xACC00002u);
    CHECK(ACCEL_STATUS == 0 && ACCEL_CTRL == 0);
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            CHECK(ACCEL_C(i, j) == 0);                     // reset state
    ACCEL_A(1) = 0x11223344u;
    ACCEL_B(3) = 0xA5A5A5A5u;
    CHECK(ACCEL_A(1) == 0x11223344u && ACCEL_B(3) == 0xA5A5A5A5u);
    *(volatile uint8_t *)(ACCEL_BASE + 0x16) = 0xEE;      // A row 1, byte 2
    CHECK(ACCEL_A(1) == 0x11EE3344u);

    uint32_t x = 0x2468ACE1u;                              // random matrices
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++) {
            x = x * 1664525u + 1013904223u;
            a[i][j] = (int8_t)(x >> 24);
            b[i][j] = (int8_t)(x >> 16);
            eye[i][j] = (i == j);
        }
    accel_matmul(eye, b, hw, 0);                           // I x B = B
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            ref[i][j] = b[i][j];
    CHECK(same(hw, ref));
    accel_matmul(a, eye, hw, 0);                           // A x I = A
    for (int i = 0; i < 4; i++)
        for (int j = 0; j < 4; j++)
            ref[i][j] = a[i][j];
    CHECK(same(hw, ref));
    CHECK((ACCEL_STATUS & (ACCEL_ST_BUSY | ACCEL_ST_DONE)) == ACCEL_ST_DONE);
    ACCEL_STATUS = ACCEL_ST_DONE;                          // write 1 to clear
    CHECK(ACCEL_STATUS == 0);

    fill(a, -128); fill(b, -128);                          // largest product: 4 * 16384
    accel_matmul(a, b, hw, 0);
    CHECK(hw[0][0] == 65536 && hw[3][3] == 65536);
    fill(b, 127);                                          // most negative: 4 * -16256
    accel_matmul(a, b, hw, 0);
    CHECK(hw[2][1] == -65024);

    int bad = 0;
    for (int n = 0; n < 24; n++) {
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 4; j++) {
                x = x * 1664525u + 1013904223u;
                a[i][j] = (int8_t)(x >> 24);
                b[i][j] = (int8_t)(x >> 8);
            }
        accel_matmul(a, b, hw, 0);
        ref_matmul(a, b, ref, 0);
        if (!same(hw, ref)) bad++;
    }
    CHECK(bad == 0);

    ref_matmul(a, b, ref, 0);                              // accumulate: C += A x B
    accel_matmul(a, b, hw, 0);
    for (int n = 0; n < 3; n++) {
        x = x * 1664525u + 1013904223u;
        a[n][n] = (int8_t)x;
        ref_matmul(a, b, ref, 1);
        accel_matmul(a, b, hw, 1);
    }
    CHECK(same(hw, ref));

    fill(a, -128); fill(b, -128);                          // 8 x 65536 wraps the 20-bit sum
    accel_matmul(a, b, hw, 0);
    ref_matmul(a, b, ref, 0);
    for (int n = 1; n < 8; n++) {
        accel_matmul(a, b, hw, 1);
        ref_matmul(a, b, ref, 1);
    }
    CHECK(same(hw, ref));
    CHECK(hw[1][2] == -524288);
    return soc_errors;
}
