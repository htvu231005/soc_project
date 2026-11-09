// RV32I SoC memory map and register helpers (see soc/docs/soc_spec.md).
#ifndef SOC_H
#define SOC_H
#include <stdint.h>

#define REG32(addr) (*(volatile uint32_t *)(addr))

#define SRAM_BASE   0x00000000u
#define SRAM_SIZE   (16u * 1024u)
#define APB_BASE    0x10000000u
#define TIMER_BASE  (APB_BASE + 0x0000u)
#define UART_BASE   (APB_BASE + 0x1000u)
#define GPIO_BASE   (APB_BASE + 0x2000u)
#define ACCEL_BASE  0x20000000u

// Timer
#define TIMER_CTRL         REG32(TIMER_BASE + 0x00)
#define TIMER_PRESCALE     REG32(TIMER_BASE + 0x04)
#define TIMER_MTIME_LO     REG32(TIMER_BASE + 0x08)
#define TIMER_MTIME_HI     REG32(TIMER_BASE + 0x0C)
#define TIMER_MTIMECMP_LO  REG32(TIMER_BASE + 0x10)
#define TIMER_MTIMECMP_HI  REG32(TIMER_BASE + 0x14)
#define TIMER_STATUS       REG32(TIMER_BASE + 0x18)
#define TIMER_CTRL_EN      (1u << 0)
#define TIMER_CTRL_IRQ_EN  (1u << 1)
#define TIMER_STATUS_MATCH (1u << 0)

// UART
#define UART_TXDATA REG32(UART_BASE + 0x00)
#define UART_RXDATA REG32(UART_BASE + 0x04)
#define UART_STATUS REG32(UART_BASE + 0x08)
#define UART_DIV    REG32(UART_BASE + 0x0C)
#define UART_TXDATA_FULL   (1u << 31)
#define UART_RXDATA_EMPTY  (1u << 31)
#define UART_ST_TX_FULL    (1u << 0)
#define UART_ST_TX_EMPTY   (1u << 1)
#define UART_ST_TX_IDLE    (1u << 2)
#define UART_ST_RX_VALID   (1u << 3)
#define UART_ST_RX_FULL    (1u << 4)
#define UART_ST_RX_OVERRUN (1u << 5)
#define UART_ST_RX_FRAME   (1u << 6)
#define UART_ST_TX_OVF     (1u << 7)

// GPIO
#define GPIO_DIN  REG32(GPIO_BASE + 0x00)
#define GPIO_DOUT REG32(GPIO_BASE + 0x04)
#define GPIO_DIR  REG32(GPIO_BASE + 0x08)
#define GPIO_SET  REG32(GPIO_BASE + 0x0C)
#define GPIO_CLR  REG32(GPIO_BASE + 0x10)
#define GPIO_TGL  REG32(GPIO_BASE + 0x14)

// Accelerator: Lab 2 4x4 int8 systolic array, C = A x B or C += A x B
#define ACCEL_ID      REG32(ACCEL_BASE + 0x00)
#define ACCEL_CTRL    REG32(ACCEL_BASE + 0x04)
#define ACCEL_STATUS  REG32(ACCEL_BASE + 0x08)
#define ACCEL_A(i)    REG32(ACCEL_BASE + 0x10 + 4u * (i))           // row i, byte j = A[i][j]
#define ACCEL_B(k)    REG32(ACCEL_BASE + 0x20 + 4u * (k))           // row k, byte j = B[k][j]
#define ACCEL_C(i, j) REG32(ACCEL_BASE + 0x40 + 4u * (4u * (i) + (j)))
#define ACCEL_CTRL_START (1u << 0)
#define ACCEL_CTRL_ACCUM (1u << 1)
#define ACCEL_ST_BUSY (1u << 0)
#define ACCEL_ST_DONE (1u << 1)

// Simulation UART bit time; tb_soc uses +UART_DIV with the same value.
#ifndef SOC_UART_DIV
#define SOC_UART_DIV 16u
#endif

void uart_init(uint32_t div);
void uart_putc(char c);
void uart_puts(const char *s);
void uart_puthex(uint32_t v);
void uart_putdec(uint32_t v);
void uart_flush(void);
uint64_t timer_read(void);
void soc_exit(int code) __attribute__((noreturn));
// 4x4 int8 matrix multiply on the accelerator (accumulate: C += A x B) and
// the software reference with the same 20-bit accumulator wrap-around.
void accel_matmul(const int8_t a[4][4], const int8_t b[4][4], int32_t c[4][4], int accumulate);
void ref_matmul(const int8_t a[4][4], const int8_t b[4][4], int32_t c[4][4], int accumulate);

// Report a failed check with its line number; main returns the error count.
extern int soc_errors;
#define CHECK(cond) do { if (!(cond)) { soc_errors++; \
    uart_puts("check failed line "); uart_putdec(__LINE__); uart_putc('\n'); } } while (0)

#endif
