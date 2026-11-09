// One trap per boot. tb_soc reboots the SoC after every halt
// (+REBOOT_AFTER_HALT) and checks each trap (+HALT<k>_CAUSE / _TVAL). The
// SRAM keeps its contents across a reset, so a boot counter at a fixed
// address selects the next entry: the program copies that instruction to
// SLOT and calls it. After the last entry it ends normally (PASS, ECALL).
// The list in soc/scripts/run_soc_tests.py must follow this table.
#include "soc.h"

#define BOOT_COUNT (*(volatile uint32_t *)0x2F00u)   // the SRAM model starts at zero
#define SLOT       0x2E00u

static const uint32_t bad[] = {
    0xffffffffu,    // 0  illegal (all ones): every tval bit set
    0x02000033u,    // 1  OP     funct3 0, funct7 1
    0x02001033u,    // 2  OP     funct3 1, funct7 1
    0x02002033u,    // 3  OP     funct3 2, funct7 1
    0x02003033u,    // 4  OP     funct3 3, funct7 1
    0x02004033u,    // 5  OP     funct3 4, funct7 1
    0x02005033u,    // 6  OP     funct3 5, funct7 1 (neither SRL nor SRA)
    0x02006033u,    // 7  OP     funct3 6, funct7 1
    0x02007033u,    // 8  OP     funct3 7, funct7 1
    0x02001013u,    // 9  OP-IMM SLLI with funct7 1
    0x02005013u,    // 10 OP-IMM funct3 5, funct7 1 (neither SRLI nor SRAI)
    0x0020006fu,    // 11 jal x0, +2: misaligned target SLOT + 2
    0x00100073u,    // 12 ebreak
};
#define N_BAD (sizeof bad / sizeof bad[0])

int main(void)
{
    uint32_t n = BOOT_COUNT;
    BOOT_COUNT = n + 1;
    uart_init(SOC_UART_DIV);
    if (n < N_BAD) {
        volatile uint32_t *slot = (volatile uint32_t *)SLOT;
        slot[0] = bad[n];
        slot[1] = 0x00008067u;                      // ret, never reached
        if (slot[0] != bad[n])
            return 1;
        ((void (*)(void))SLOT)();
        uart_puts("FAIL: no trap\n");
        return 1;
    }
    CHECK(n == N_BAD);
    return soc_errors;
}
