# Báo cáo kiểm chứng (DV) SoC RV32I — UVM 1.2

Ngày chạy: 26/10/2026. Công cụ: QuestaSim 10.7c (UVM 1.2), RISC-V GCC 15.2, Vivado 2025.2.
Toàn bộ số liệu dưới đây lấy từ thư mục `soc/build/dv_final` và được điền tự động từ báo cáo
của Questa / `summary.json` / `mutations.json`. Không có con số nào được ước lượng hay chép tay.
Nguồn gốc: firmware + testbench khối + core regression từ lượt `run_dv.py --jobs 8` cuối; phần
UVM chạy lại bằng `run_dv.py --only uvm` sau lần chỉnh stimulus cuối (thêm DIV = 0xFFFF);
sau đó `--only report` gộp tất cả và áp exclusion. Bộ mutation chạy trên cùng RTL, trước lần
thêm DIV = 0xFFFF đó (thay đổi chỉ nằm trong `soc_uart_vseq`, không ảnh hưởng mutant nào).

## 1. Tóm tắt

| Hạng mục | Yêu cầu | Kết quả |
|---|---|---|
| Random UVM | ~100.000 lần, chia theo chức năng | **104.074** lần (17 lượt, 9 test × 2 seed), 30.185.510 phép so sánh, **0 sai lệch** |
| Kết quả test | tất cả PASS | UVM **17/17**, firmware + testbench khối **27/27**, core regression **392/392** |
| Total coverage (theo design unit) | > 98 % | **99,98 %** |
| Functional coverage | 100 % | **100,00 %** — 19 covergroup, 434 bin, không bin nào trống |
| Assertion | — | 62 assertion: 0 lần fail, mọi assertion đều có lần pass; 30 cover directive đều trúng |
| Cấy lỗi (mutation) | testbench phải bắt được bug | **29/29** mutant bị bắt (lần đầu 26/29, xem §8) |
| Lỗi RTL tìm được | — | 1: lấy mẫu RX của UART (§7.1), đã sửa và chạy lại |
| Lỗi testbench / môi trường tìm được | — | 17, đã sửa và chạy lại (§7.2) |

Coverage theo instance (mỗi instance tính riêng, không gộp các lần chạy khác testbench) là
**91,84 %**. Con số này thấp hơn vì cùng một khối nằm ở nhiều cây hierarchy khác nhau:
ví dụ `soc_fabric` dưới UVM (`/tb_top/dut`) chạy random rất nhiều, nhưng bản dưới testbench firmware
(`/tb_soc/dut/u_fabric`) chỉ chạy firmware, và Questa không cộng hai bản này với nhau trong
view instance. Mục tiêu > 98 % được đo bằng view design unit — đây là con số "Total Coverage
By Design Unit" chuẩn của Questa, gộp mọi test chạy trên cùng một module.

## 2. Phạm vi và cách đo

**Thiết kế được đo:** mọi module RTL của SoC: core RV32I (`rv32i_*`), `soc_top`, `soc_fabric`,
crossbar, SRAM controller + 4 macro, cầu APB, APB mux, timer, UART, GPIO, wrapper accelerator +
systolic array, reset synchronizer, adapter core → AXI. Mô hình macro SRAM của thầy và
testbench không tính coverage.

**Các lần chạy được gộp:**

| Nguồn | Testbench | Đo gì |
|---|---|---|
| UVM 1.2 | `soc/dv/tb/tb_top.sv` trên `soc_fabric` | random có ràng buộc, reference model chu kỳ-chính-xác, SVA, 15 covergroup |
| Firmware | `soc/tb/tb_soc.v` trên `soc_top` (core thật) | 22 chương trình C/asm, kiểm tra trap, reset, reboot |
| Core regression | `RV32I/tb/tb_core.v`, `tb_reset.v` | 49 chương trình × 4 chế độ bộ nhớ × 2 seed + reset suite |

Hai testbench khối `tb_axil_xbar` (crossbar 3 master) và `tb_axil_slaves` (SRAM 10 bit địa
chỉ) vẫn chạy và phải PASS, nhưng **không** gộp vào tổng: tham số của chúng khác SoC nên Questa
thêm các bin không tồn tại trong SoC (ví dụ địa chỉ của master thứ 3) vào view design unit.
Coverage của chúng có trong `coverage_unit_tbs.txt`.

**Code coverage:** `vlog +cover=bcesft` (statement, branch, condition, expression, FSM,
toggle) chỉ trên RTL. **Functional coverage:** 15 covergroup của UVM (`soc_dv_pkg::soc_cov`) +
4 covergroup của core (`rv32i_fcov_pkg`, bind vào mọi `rv32i_core`).

**Exclusion:** chỉ loại các mục **không thể xảy ra** trong SoC, mỗi mục có lý do trong
`soc/dv/cov/exclusions.do` (tóm tắt ở §6). Không exclude mục nào chỉ vì "khó test": những
mục đạt được thì đã thêm stimulus (§5).

## 3. Môi trường UVM

```
soc/dv/
├── tb/tb_top.sv         top: soc_fabric, 2 cổng master AXI4-Lite do agent lái, interface, bind SVA
├── if/soc_dv_ifs.sv     axil_if, apb_if, rst_if, uart_if, gpio_if, probe_if
├── sva/soc_sva.sv       axil_sva (5 link AXI) + apb_sva
├── src/
│   ├── soc_dv_pkg.sv      package
│   ├── soc_dv_defs.svh    memory map, response mong đợi theo địa chỉ
│   ├── axil_agent.svh     item / driver (2 đọc + 2 ghi treo, delay ngẫu nhiên, thứ tự AW/W ngẫu nhiên) / monitor
│   ├── soc_io_agents.svh  driver UART (baud lệch, frame lỗi, glitch), driver GPIO (pha ngẫu nhiên), reset controller
│   ├── soc_checker.svh    reference model chu kỳ-chính-xác của toàn fabric
│   ├── soc_cov.svh        15 covergroup
│   ├── soc_env.svh        scoreboard (response + định tuyến) và env
│   ├── soc_vseqs.svh      9 virtual sequence
│   └── soc_tests.svh      9 test
├── cov/                 rv32i_fcov.sv, exclusions.do, holes.py (liệt kê lỗ còn lại)
├── mutation/uvm_mutations.py   29 mutant
└── run_dv.py            chạy tất cả, gộp coverage, viết báo cáo
```

(Các file `dv/agents`, `dv/env`, `dv/seq`, `dv/tests`, `dv/pkg`, `dv/ral`, `dv/sim` và
`axil_unit_*` là khung có sẵn từ trước, không thuộc regression này và không bị sửa.)

**DUT** là `soc_fabric` = mọi thứ trừ core: reset sync, crossbar 2 × 3, SRAM controller + 4
macro, cầu APB, timer, UART, GPIO, accelerator. Hai agent AXI4-Lite thay cho core: m0 (cổng dữ
liệu, mọi vùng) và m1 (cổng lệnh, chỉ SRAM). Ba link slave và bus APB có monitor thụ động.

**Các lớp kiểm tra:**

1. **Reference model** (`soc_checker`): mỗi cạnh clock, so mọi output của DUT với mô hình
   *trước* cạnh rồi mới cập nhật mô hình. Mô hình gồm nội dung SRAM (kể cả read-modify-write
   và ghi bị reset cắt ngang), từng giao dịch qua cầu APB, timer 64 bit + prescaler, UART TX
   theo từng bit và FIFO, cờ sticky / W1C, bộ đồng bộ GPIO 2 flop, accelerator theo đúng số chu
   kỳ (busy 10 chu kỳ, done từ E+12), chân `timer_irq` / `accel_irq` / `uart_tx` / `gpio_out` /
   `gpio_oe`, và một mô hình reset synchronizer độc lập. Mã lỗi: `SRAM_*`, `BRIDGE_*`,
   `APB_*`, `TIMER_IRQ`, `UART_RX`, `UART_TX_LINE`, `GPIO_PIN`, `ACCEL_*`, `RESET_SYNC`.
2. **UART RX đầu-cuối:** mỗi frame driver gửi vào `uart_rx` được ghép với sự kiện push /
   overrun / frame-error của bộ thu, so từng byte.
3. **Scoreboard:** response mong đợi theo địa chỉ và master (OKAY / SLVERR / DECERR) và
   kiểm tra định tuyến: mỗi giao dịch ở master phải xuất hiện đúng một lần ở đúng slave.
4. **SVA** trên 5 link AXI và APB: VALID/payload ổn định, không X, R/B chỉ sau AR/AW+W, số giao
   dịch treo tối đa, thứ tự SETUP→ACCESS, PSTRB = 0 khi đọc, và **liveness** (một kênh bị phía
   slave giữ quá 1000 chu kỳ là fatal). Lỗi assertion báo qua `uvm_report_error/fatal` nên làm
   test FAIL.
5. **Coverage** (§5).

## 4. Test và phân bổ random

| Test UVM | Chức năng | Seed | Lần random / seed | Chu kỳ | Phép so sánh | Kết quả |
|---|---|---|---:|---:|---:|---|
| `soc_smoke_test` | giá trị reset, một vòng mọi khối | 1 | 79 | 757 | 7.040 | PASS |
| `soc_sram_test` | SRAM 2 cổng, strobe, RMW, 4 bank | 1 | 20.000 | 53.650 | 518.916 | PASS |
| `soc_sram_test` | SRAM 2 cổng, strobe, RMW, 4 bank | 2 | 20.000 | 54.208 | 523.919 | PASS |
| `soc_chaos_test` | mọi vùng, 2 master, ghi mọi thanh ghi | 1 | 10.000 | 32.306 | 310.763 | PASS |
| `soc_chaos_test` | mọi vùng, 2 master, ghi mọi thanh ghi | 2 | 10.000 | 32.169 | 309.433 | PASS |
| `soc_err_test` | DECERR / SLVERR | 1 | 6.000 | 18.580 | 177.074 | PASS |
| `soc_err_test` | DECERR / SLVERR | 2 | 6.000 | 18.617 | 177.597 | PASS |
| `soc_timer_test` | timer, prescaler, compare, irq | 1 | 5.001 | 148.110 | 1.396.456 | PASS |
| `soc_timer_test` | timer, prescaler, compare, irq | 2 | 5.001 | 151.215 | 1.428.522 | PASS |
| `soc_uart_test` | UART TX/RX, FIFO, cờ, DIV, dung sai baud | 1 | 3.596 | 895.274 | 8.074.960 | PASS |
| `soc_uart_test` | UART TX/RX, FIFO, cờ, DIV, dung sai baud | 2 | 3.797 | 900.252 | 8.120.951 | PASS |
| `soc_gpio_test` | GPIO, đồng bộ input | 1 | 5.000 | 69.285 | 653.830 | PASS |
| `soc_gpio_test` | GPIO, đồng bộ input | 2 | 5.000 | 69.143 | 651.349 | PASS |
| `soc_accel_test` | accelerator, cộng dồn, tràn, busy | 1 | 2.000 | 328.211 | 3.041.085 | PASS |
| `soc_accel_test` | accelerator, cộng dồn, tràn, busy | 2 | 2.000 | 330.251 | 3.059.814 | PASS |
| `soc_reset_test` | reset bất đồng bộ khi đang chạy | 1 | 300 | 91.395 | 891.049 | PASS |
| `soc_reset_test` | reset bất đồng bộ khi đang chạy | 2 | 300 | 86.533 | 842.752 | PASS |
| **Tổng** | | | **104.074** | 3.279.956 | 30.185.510 | **17/17 PASS** |

"Lần random" = số giao dịch / frame / thao tác / xung reset được random hoá (mỗi test tự đếm).
UART đếm theo frame và burst nên ít hơn số đơn vị `+ITERS`.

Nội dung từng test:

- **smoke** — giá trị reset mọi thanh ghi, một lần đi qua mỗi khối.
- **sram** — 2 cổng song song, địa chỉ ngẫu nhiên + đầu/cuối 4 bank, strobe byte/half/word/rỗng
  (read-modify-write), không thẳng hàng, tranh chấp 2 master.
- **chaos** — mọi vùng địa chỉ cùng lúc từ 2 master (kể cả lỗ, địa chỉ không map), ghi ngẫu
  nhiên vào mọi thanh ghi; model dự đoán hết.
- **err** — DECERR (không map, cổng lệnh ra ngoài SRAM), SLVERR (lỗ APB, offset không hợp lệ).
- **timer** — prescaler 0/1/nhỏ/lớn và 0xFFFF (một tick đầy đủ), compare quanh counter, carry
  64 bit, ghi theo byte, ghi STATUS (read-only).
- **uart** — sweep dung sai baud ở biên spec (DIV 4..8 × nhanh/chậm), burst TX quá FIFO, frame
  tốt/lỗi stop/glitch, overrun có chủ đích rồi W1C, DIV = 1 / 0x0104, loopback, đuôi DIV = 0xFFFE.
- **gpio** — DIR/DOUT/SET/CLR/TGL theo byte, input đổi ở pha ngẫu nhiên, đọc DIN liên tục đúng
  lúc input đổi (kiểm độ trễ đồng bộ từng chu kỳ).
- **accel** — toán hạng 0 / −128 / 127 / ngẫu nhiên, ghi theo byte, start khi đang busy, đọc C
  khi busy, cộng dồn đến tràn 20 bit, start dồn dập đúng lúc busy vừa hạ, ghi CTRL/STATUS không
  có tác dụng.
- **reset** — traffic nền trên mọi khối + xung reset bất đồng bộ ngắn (3–15 ns < 1 chu kỳ) và dài,
  có lúc ngay sau khi accelerator bắt đầu; sau cùng đọc lại giá trị reset.

**Firmware (`tb_soc`, 22 chương trình):** `accel_test`, `algo_test`, `err_accel_reg`, `err_fetch`, `err_fetch_high`, `err_load_misaligned`, `err_load_unmapped`, `err_store_apb`, `err_store_misaligned`, `err_store_unmapped`, `gpio_test`, `hello`, `high_code`, `irq_test`, `long_test`, `reset_algo`, `reset_uart`, `sram_test`, `timer_test`, `trap_sweep`, `uart_rx_test`, `uart_test`. Năm test mới cho đợt DV này:
`high_code`, `err_fetch_high`, `err_load_misaligned`, `err_store_misaligned`, `trap_sweep` (13
lần boot, mỗi lần một trap; testbench kiểm cause/tval từng lần qua `+HALT<k>_CAUSE/_TVAL`),
và `gpio_test` được mở rộng (bit 1 / bit 0 chạy qua 16 chân). `+REBOOT_AFTER_HALT=N` reset SoC
sau mỗi lần halt và chạy lại, để thanh ghi trap và PC cũng trở về 0.

**Testbench khối:** `tb_axil_xbar` × 3 seed, `tb_axil_slaves` × 2 seed (trong `run_dv.py`);
`run_soc_tests.py` mặc định chạy 5 + 3 seed: 30/30 PASS.

## 5. Kết quả coverage

### 5.1 Tổng

| | Theo design unit | Theo instance |
|---|---:|---:|
| Statement | 853/853 = 100,00 % | 2.252/2.381 = 94,58 % |
| Branch | 476/476 = 100,00 % | 1.208/1.353 = 89,28 % |
| Condition (FEC) | 175/175 = 100,00 % | 350/425 = 82,35 % |
| Expression (FEC) | 273/273 = 100,00 % | 542/662 = 81,87 % |
| FSM state | 4/4 = 100,00 % | 8/8 = 100,00 % |
| FSM transition | 4/4 = 100,00 % | 7/8 = 87,50 % |
| Toggle | 9.855/9.862 = 99,93 % | 20.171/23.788 = 84,79 % |
| Covergroup bin | (như cột bên) | 434/434 = 100,00 % |
| Cover directive | (như cột bên) | 30/30 = 100,00 % |
| Assertion | (như cột bên) | 62/62 = 100,00 % |
| **Total coverage** | **99,98 %** | **91,84 %** |

### 5.2 Theo design unit

| Design unit | Stmt | Branch | Cond | Expr | FSM | Toggle |
|---|---:|---:|---:|---:|---:|---:|
| `accelerator_top` | 100,00 % | 100,00 % | 100,00 % | — | — | 100,00 % |
| `pe` | 100,00 % | 100,00 % | — | — | — | 100,00 % |
| `rv32i_alu` | 100,00 % | 100,00 % | — | — | — | 100,00 % |
| `rv32i_core` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 99,81 % |
| `rv32i_decode` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `rv32i_fetch` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 99,24 % |
| `rv32i_regfile` | 100,00 % | 100,00 % | 100,00 % | — | — | — |
| `soc_accel` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_apb_mux` | 100,00 % | 100,00 % | 100,00 % | — | — | 100,00 % |
| `soc_axil2apb` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | 100,00 % | 100,00 % |
| `soc_axil_regif` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_axil_sram` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_axil_xbar` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_core2axil` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_fabric` | — | — | — | — | — | 100,00 % |
| `soc_fifo` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_gpio` | 100,00 % | 100,00 % | — | 100,00 % | — | 100,00 % |
| `soc_reset_sync` | 100,00 % | 100,00 % | — | — | — | 100,00 % |
| `soc_sram_wrap` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_timer` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |
| `soc_top` | — | — | — | — | — | 100,00 % |
| `soc_uart` | 100,00 % | 100,00 % | 100,00 % | 100,00 % | — | 100,00 % |

### 5.3 Functional coverage

| Covergroup | Phủ |
|---|---:|
| `cg_rv32i_insn` (rv32i_fcov_pkg) | 100,00 % |
| `cg_rv32i_branch` (rv32i_fcov_pkg) | 100,00 % |
| `cg_rv32i_trap` (rv32i_fcov_pkg) | 100,00 % |
| `cg_rv32i_pipe` (rv32i_fcov_pkg) | 100,00 % |
| `cg_m0` (soc_dv_pkg) | 100,00 % |
| `cg_m1` (soc_dv_pkg) | 100,00 % |
| `cg_xbar` (soc_dv_pkg) | 100,00 % |
| `cg_sram` (soc_dv_pkg) | 100,00 % |
| `cg_timer_reg` (soc_dv_pkg) | 100,00 % |
| `cg_timer_ev` (soc_dv_pkg) | 100,00 % |
| `cg_uart_reg` (soc_dv_pkg) | 100,00 % |
| `cg_uart_ev` (soc_dv_pkg) | 100,00 % |
| `cg_uart_frame` (soc_dv_pkg) | 100,00 % |
| `cg_gpio` (soc_dv_pkg) | 100,00 % |
| `cg_gpio_in` (soc_dv_pkg) | 100,00 % |
| `cg_accel_reg` (soc_dv_pkg) | 100,00 % |
| `cg_accel_op` (soc_dv_pkg) | 100,00 % |
| `cg_accel_ev` (soc_dv_pkg) | 100,00 % |
| `cg_reset` (soc_dv_pkg) | 100,00 % |
| **Tổng (19 covergroup, 434 bin)** | **100,00 %** |

### 5.4 Những gì còn chưa phủ (không exclude)

Sau exclusion, những bin sau vẫn **chưa phủ** và được để nguyên (không exclude), vì chúng
đạt được về nguyên tắc:

| Design unit | Bin | Vì sao chưa phủ |
|---|---|---|
| `rv32i_fetch` | toggle `pc[1]`, `misaligned` | PC lệch hàng chỉ xuất hiện khi **reset vector** lệch hàng (test `reset_misaligned` của core TB, `RESET_VECTOR = 2`): EX báo lỗi đích lệch mà không redirect. Test đó phủ chiều 0→1; chiều 1→0 cần reset lại sau lần halt đó, core TB chưa làm. Trong SoC (`RESET_VECTOR = 0`) không thể xảy ra |
| `rv32i_core` | toggle `if_pc[1]`, `ex_pc[1]`, `mem_pc[1]`, `trap_pc[1]`, `if_misaligned` | cùng nguyên nhân |


### 5.5 Lỗ đã đóng bằng stimulus mới

Các mục dưới đây đạt được nhưng lần chạy đầu chưa phủ, nên đã thêm stimulus (không exclude):

| Mục | Stimulus thêm |
|---|---|
| `cg_timer_reg` ghi STATUS; bit cao của `prescale_cnt` | ghi STATUS ngẫu nhiên; một tick với prescaler 0xFFFF |
| `cg_uart_ev` xoá overrun; dữ liệu 0x00/0xFF/0x55/0xAA | overrun có chủ đích + W1C; dist dữ liệu cho cả RX và TX |
| `half_div` khi DIV ≤ 2; bit cao `div`/`rx_cnt`/`tx_cnt`/`ceil_half`; bit 9..15 của PRDATA | ghi DIV = 1 và 0x0104; một frame mỗi chiều với DIV = 0xFFFE rồi đọc DIV |
| `cg_accel_op` wrap; `cg_reset` khi accelerator chạy | chuỗi 9 lần start với −128 × −128; reset ngay sau start |
| điều kiện strb[0]=0 / bit dữ liệu 0 của CTRL/STATUS | ghi CTRL/STATUS không có tác dụng |
| `pe.v` dòng 36 (clear gặp valid) | start dồn dập đúng lúc busy hạ |
| `gpio_out[13:10]` ở `soc_top` | bit 1 / bit 0 chạy qua 16 chân trong `gpio_test` |
| PC bit 12/13, bit 14..31; `trap_*` 1→0; decode illegal | `high_code`, `err_fetch_high`, `err_*_misaligned`, `trap_sweep` + reboot |
| x_div_ppm (frame nhận × sai lệch baud) | covergroup mới + sweep dung sai |

## 6. Exclusion

File: `soc/dv/cov/exclusions.do` (áp vào UCDB đã gộp). Danh sách đầy đủ các mục bị loại kèm
dòng mã nguồn: `soc/build/dv_final/coverage_excluded.txt`. Tóm tắt:

| # | Nhóm | Ví dụ | Vì sao không thể xảy ra |
|---|---|---|---|
| 1 | Biến vòng lặp `integer` | `k m s sm ss idx n i` | không phải phần cứng |
| 2 | Bit địa chỉ cố định do giải mã | `sx_araddr[31:14]` (SRAM), `[31:16]` trừ bit 28/29 (APB/accel), `paddr`, `reg_addr` | giao dịch chỉ tới slave khi địa chỉ trúng cửa sổ |
| 3 | Bit response hằng | `resp[0]` trên link slave, `resp[1]` của SRAM | DECERR do crossbar tự tạo; SRAM không báo lỗi |
| 4 | APB không có wait state | `pready`, nhánh "ACCESS và !pready", assertion `a_wait_stable` | mọi slave APB trả lời trong ACCESS |
| 5 | Bit PRDATA không thanh ghi nào lái | UART `[30:16]`, GPIO `[31:16]` | thanh ghi UART 16 bit + bit 31, GPIO 16 chân |
| 6 | Bit UART hằng | `tx_shift[9]`, `half_div[15]` | stop bit luôn 1; half_div < 2^15 |
| 7 | Crossbar: m1 chỉ tới SRAM | `ar_hit[5:4]`, `r_gidx[2:1]`, … ; hàm `clog2` | `S_ALLOW = 3'b001`; hàm hằng lúc elaborate |
| 8 | Bắt tay AW/W tách rời | `aw_done`/`wd_done` (dòng 255–256), `w_done` của adapter | cả 3 slave nhận AW và W cùng chu kỳ; phủ trong `tb_axil_xbar` |
| 9 | Default không tới được | `row_sel` default (luôn one-hot), state default của cầu APB | |
| 10 | FIFO pop khi rỗng | điều kiện `empty` trong `pop && !empty` | cả hai nơi dùng đều chặn pop khi rỗng |
| 11 | Back-to-back ở accelerator | hàng điều kiện R/B đang được nhận khi có yêu cầu mới | chỉ m0 tới accelerator; crossbar giữ yêu cầu kế tiếp đến khi R/B xong |
| 12 | Thứ tự bắt tay slave không tạo ra | cover `c_w_first`, `c_rd_wr_together` | slave nhận AW+W cùng lúc, không nhận đọc và ghi cùng chu kỳ |
| 13 | Phía core của `soc_top` | `mx_*prot`, `bready/rready`, kênh ghi của cổng lệnh, `d_addr[1:0]` | tham số hằng / buộc 1 / cổng lệnh chỉ đọc / địa chỉ word |
| 14 | Core RV32I | bit cause [31:4]; `ex_cause[2]`; `request_pc[1:0]`; bit 0 của mọi PC; `retire_pc[31:14]`; điều kiện `!trap_valid` thừa; default của case funct3 đủ 8 giá trị và của ALU; `imem_addr[31:11]`; điều kiện `stop` ở fetch dòng 37 | xem chú thích từng dòng trong file |
| 15 | Không phải RTL | các term của biểu thức cổng trong lệnh bind coverage (`.fwd_mem(...)`), Questa tính dưới DU `rv32i_core` | là code testbench |

Ghi chú về `imem_addr[31:11]`: trong SoC port này được Questa gộp vào net cấp trên
`soc_top.i_addr`, và net đó toggle đủ mọi bit (fetch tới 0x3000 và lỗi tại 0xFFFF_FFFC, có
reboot); view design unit chỉ còn thấy bản của testbench core, nơi chương trình < 2 KiB.

## 7. Lỗi tìm thấy và cách sửa

Mọi lỗi dưới đây đã được sửa và **toàn bộ regression chạy lại sau khi sửa** (kết quả ở §1, §4,
§5 là của lượt chạy cuối).

### 7.1 Lỗi RTL

**UART RX lấy mẫu lệch ở DIV nhỏ** — `soc_uart.v`.
- *Phát hiện:* lượt UVM full đầu tiên, `soc_uart_test` seed 2: `UART_RX ... received 80, sent 00`
  (bit 7 sai). Chạy lại với log chi tiết: frame lỗi có DIV = 4, đường truyền nhanh 2,91 %.
- *Nguyên nhân:* cạnh start đi qua 2 flop đồng bộ + 1 chu kỳ phát hiện cạnh, nên với
  `half_div = div/2 − 1` bit k được lấy mẫu ở `div·k + div/2 + φ` (φ ∈ (0, 1] là pha của cạnh so
  với clock): **luôn trễ tới 1 chu kỳ** so với tâm bit khi DIV chẵn. Ở DIV = 4, stop bit (mẫu
  cuối) chỉ chịu được đường truyền nhanh −2,5 %.
- *Sửa:* `half_div = ceil(div/2) − 2` (kẹp về 0), mẫu nằm từ 1 chu kỳ trước đến ½ chu kỳ sau
  tâm bit. Dung sai mới: DIV = 4: −5,0 % / +2,7 %; DIV = 5: −4,0 % / +4,4 %; DIV ≥ 6: ít nhất
  ±3,7 %. Bản cũ yếu hơn ở phía yếu với mọi DIV chẵn (DIV = 4: 2,5 %; 6: 3,3 %; 8: 3,75 %).
- *Giới hạn còn lại (đã ghi vào `soc_spec.md`):* chỉ 4 mẫu mỗi bit và 1 chu kỳ bất định nên
  **không** offset nguyên nào đạt ±3 % ở DIV = 4; spec ghi: ±3 % khi DIV ≥ 5, ±2,7 % khi DIV = 4.
  Driver UART giới hạn sai lệch baud theo đúng spec này (`uart_item::max_ppm`).
- *Kiểm tra lại:* thêm sweep dung sai (DIV 4..8 × ±biên × 16 frame) vào `soc_uart_test` và
  covergroup `x_div_ppm`. Với 5 seed: RTL cũ FAIL 2/5, RTL mới PASS 5/5. RTL cũ được giữ làm
  mutant U5 (bị bắt). Vivado chạy lại: Fmax ≈ 91,0 MHz (trước 89,5 MHz; chênh lệch là dao động
  place & route, đường găng vẫn ở core), 4.763 LUT (+9), 2.782 FF (+5).

(Lỗi RTL trước đợt này — UART RX bắt đầu theo mức thấp thay vì cạnh xuống — đã sửa từ trước;
được giữ làm mutant U3 và vẫn bị bắt.)

### 7.2 Lỗi testbench / môi trường

| # | Lỗi | Hậu quả | Sửa |
|---|---|---|---|
| 1 | Tham số `run_phase` không tên `phase` | Questa không biên dịch | đổi tên |
| 2 | Tham số macro `NAME` trùng `.NAME(...)` | lỗi biên dịch SVA | đổi thành `LABEL` |
| 3 | Checker so chân khi còn X ở chu kỳ 1 | báo lỗi giả | chỉ so sau cạnh reset đầu tiên |
| 4 | Agent thụ động vẫn tạo driver (thiếu `super.build_phase`) | lái ngược link nội bộ, SIGSEGV | gọi `super.build_phase` |
| 5 | Mô hình reset-sync: cờ `rs_fell` lấy theo mức | báo sai | chỉ đặt bởi cạnh xuống, xoá mỗi cạnh |
| 6 | Mô hình reset-sync: xung ngắn giữa 2 cạnh | báo sai | `rs_sync = 2'b01` ở cạnh kế tiếp |
| 7 | SVA báo bằng `$error`, không làm test FAIL | mutant X1 bị ghi "MISSED" dù assertion đã bắn | báo qua `uvm_report_error` |
| 8 | Loopback UART chạy trong cửa sổ "rx_quiet" sau power-on | 4 byte bị bỏ qua, hàng đợi lệch (seed 2) | loopback chờ hết `rx_quiet` như driver |
| 9 | Đọc phần tử không tồn tại của mảng kết hợp trong scoreboard | hàng nghìn warning | hàm `count_route` |
| 10 | `--out` tương đối | UCDB không được lưu / merge lỗi | `resolve()` |
| 11 | Core regression biên dịch RTL bằng đường dẫn tương đối | mỗi module core thành 2 design unit khi merge | biên dịch bằng đường dẫn tuyệt đối khi đo coverage |
| 12 | Unit TB có tham số khác SoC | thêm bin không tồn tại vào tổng | báo cáo riêng |
| 13 | Firmware misaligned: GCC tự tách `lw`/`sh` thành lệnh byte | trap cause 5 thay vì 4/6 | inline asm |
| 14 | `bind` của `rv32i_fcov` ở phạm vi `$unit` | covergroup core **không hề được thu** | bọc trong `rv32i_fcov_bind`, nạp làm top phụ |
| 15 | Covergroup khai báo trong module | Questa tách type theo từng testbench, không gộp được (functional 86 %) | chuyển vào class trong `rv32i_fcov_pkg` |
| 16 | Không có kiểm tra liveness | bug gây deadlock làm test treo thay vì FAIL | assertion `a_live` (fatal sau 1000 chu kỳ) + timeout trong script mutation |
| 17 | `-togglenode` nhiều node trong một lệnh | Questa chỉ áp node đầu | mỗi node một lệnh |

## 8. Cấy lỗi (mutation)

`python soc/dv/mutation/uvm_mutations.py`: mỗi mutant sửa một dòng RTL, biên dịch lại môi
trường UVM trong thư mục riêng và chạy test tương ứng. Lần chạy đầu: **26/29**.

| Mutant bị lọt | Nguyên nhân | Sửa |
|---|---|---|
| X5 — crossbar không chặn write thứ hai của master | gán vào `soc_sram_test`: mọi write vào SRAM nên `w_open` đã chặn | chạy bằng `soc_chaos_test` (write tới 2 slave chồng nhau) |
| B2 — PSTRB khác 0 khi đọc | `soc_gpio_test` truy cập tuần tự, không có write chờ trên link APB lúc đọc | chạy bằng `soc_chaos_test` |
| G2 — đồng bộ GPIO chỉ 1 flop | **stimulus yếu**: chưa từng đọc DIN đúng chu kỳ input đổi | thêm case đọc DIN liên tục khi input đổi |

Lần chạy cuối (sau mọi sửa đổi): **29/29 bị bắt**.

| Mutant | Lỗi cấy | Test | Kết quả | Bị bắt bởi |
|---|---|---|---|---|
| X1 | xbar: AR grant not locked | `soc_chaos_test` | caught | SVA s0_sram |
| X2 | xbar: B routed to the other master | `soc_sram_test` | caught | AXIL_DRV, SVA m0, SVA m1 |
| X3 | xbar: I-port allowed everywhere (decode ignores S_ALLOW) | `soc_err_test` | caught | SB_RESP, SB_ROUTE |
| X4 | xbar: next read issued before R completes | `soc_sram_test` | caught | AXIL_DRV, SVA m0, SVA m1 |
| X5 | xbar: second write of a master not held off | `soc_chaos_test` | caught | SB_RESP, SVA m0, SVA m1 |
| X6 | xbar: DECERR coded as SLVERR | `soc_err_test` | caught | SB_RESP |
| S1 | SRAM: read-modify-write merges the wrong lanes | `soc_sram_test` | caught | SRAM_RDATA |
| S2 | SRAM: partial write done as a full-word write | `soc_sram_test` | caught | SRAM_RDATA, SRAM_RMW |
| S3 | SRAM: read data not held while RREADY is low | `soc_sram_test` | caught | SRAM_RDATA, SVA m0, SVA m1, SVA s0_sram |
| S4 | SRAM: output mux follows the current bank | `soc_sram_test` | caught | SRAM_RDATA |
| B1 | APB bridge: PSLVERR dropped on writes | `soc_err_test` | caught | BRIDGE_B, SB_RESP |
| B2 | APB bridge: PSTRB not cleared on reads | `soc_chaos_test` | caught | SVA apb |
| T1 | timer: prescaler off by one | `soc_timer_test` | caught | APB_RDATA, TIMER_IRQ |
| T2 | timer: irq ignores its enable bit | `soc_timer_test` | caught | TIMER_IRQ |
| T3 | timer: strobes ignored on MTIMECMP_HI | `soc_timer_test` | caught | APB_RDATA |
| U1 | UART: RX bit order reversed | `soc_uart_test` | caught | UART_RX |
| U2 | UART: TX overflow never flagged | `soc_uart_test` | caught | APB_RDATA |
| U3 | UART: RX starts on a low level (bug fixed earlier) | `soc_uart_test` | caught | UART_RX |
| U4 | UART: TX frame one bit short | `soc_uart_test` | caught | UART_RX, UART_TX_LINE |
| U5 | UART: RX sample offset div/2 - 1 (version before the DV fix) | `soc_uart_test` | caught | UART_RX |
| G1 | GPIO: SET overwrites DOUT | `soc_gpio_test` | caught | APB_RDATA, GPIO_PIN |
| G2 | GPIO: single-flop input synchronizer | `soc_gpio_test` | caught | APB_RDATA |
| A1 | accel: A operand not skewed by row | `soc_accel_test` | caught | ACCEL_RDATA |
| A2 | accel: accumulate bit ignored | `soc_accel_test` | caught | ACCEL_RDATA |
| A3 | accel: start accepted while busy | `soc_accel_test` | caught | ACCEL_IRQ, ACCEL_RDATA |
| A4 | accel: done cannot be cleared by W1C | `soc_accel_test` | caught | ACCEL_IRQ, ACCEL_RDATA |
| A5 | regif: write errors reported as OKAY | `soc_err_test` | caught | ACCEL_RESP, SB_RESP |
| R1 | reset sync: no asynchronous assertion | `soc_reset_test` | caught | ACCEL_IRQ, GPIO_PIN, RESET_SYNC, TIMER_IRQ, UART_TX_LINE |
| R2 | reset sync: one-flop release | `soc_reset_test` | caught | RESET_SYNC, SVA apb, SVA m0, SVA m1, SVA s0_sram |

## 9. Cách chạy lại

```
python soc/dv/run_dv.py --jobs 8                 # tất cả: UVM + firmware + core + coverage (~1 giờ)
python soc/dv/run_dv.py --only uvm --scale 0.1   # UVM nhanh (10 % số lần random)
python soc/dv/mutation/uvm_mutations.py --jobs 6 # 29 mutant
python soc/scripts/run_soc_tests.py              # firmware + testbench khối, không coverage
python soc/dv/cov/holes.py soc/build/dv_final/coverage_bydu_details.txt   # lỗ còn lại
```

Báo cáo Questa nằm trong `soc/build/dv_final/`: `coverage_bydu.txt`, `coverage_totals.txt`,
`coverage_cvg.txt` / `coverage_cvg_all.txt`, `coverage_assert.txt`, `coverage_excluded.txt`,
`coverage_unit_tbs.txt`, `summary.json`, log từng test trong `uvm/`, `legacy/`, `core/`.

## 10. Giới hạn

- Kiểm chứng ở mức RTL; chưa có gate-level / GPDK45 (máy không có công cụ Cadence).
- Fmax là của FPGA (Vivado), không phải của thư viện 45 nm.
- Core RV32I được kiểm bằng regression riêng + firmware; UVM thay core bằng 2 agent AXI, nên
  các kết hợp thời gian giữa core và fabric chỉ được phủ qua firmware.
- Các bin ở §5.4 (PC lệch hàng do reset vector) chưa phủ chiều 1→0; muốn đóng cần thêm vào
  core TB một test reset lại sau khi halt với `RESET_VECTOR = 2`.
