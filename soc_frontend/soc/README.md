# SoC RV32I — AXI4-Lite + APB

SoC theo đề bài CE434: core RV32I (`../RV32I`), SRAM, accelerator, Timer, UART,
GPIO nối qua interconnect. Mục tiêu là Cadence GPDK 45 nm, 50 MHz. Phần này là
**RTL và kiểm tra chức năng**. Chưa chạy tổng hợp ASIC, STA hay P&R.

- Bus chính: crossbar **AXI4-Lite** 2 master (cổng lệnh, cổng dữ liệu của core)
  × 3 slave (SRAM, cầu APB, accelerator). Đọc và ghi đi trên hai đường độc lập,
  round-robin, slave nội bộ trả DECERR cho địa chỉ không ánh xạ.
- Ngoại vi tốc độ thấp nằm sau cầu **AXI4-Lite → APB4**.
- SRAM: 4 hard macro `sram_2k_macro` (1024 × 32, GPDK45) ghép thành 16 KiB
  (`SRAM_BANKS`, đổi được thành 1 hoặc 2). Macro không có byte-mask nên SB/SH
  được làm bằng read-modify-write trong `soc_axil_sram`.
- Accelerator: systolic array 4 × 4 int8 của Lab 2 (`rtl/accel/`, giữ nguyên
  file gốc) bọc bằng wrapper AXI4-Lite `soc_accel`, wrapper tự nạp A và B lệch
  pha vào mảng.

Đặc tả đầy đủ (memory map, thanh ghi, giao thức, cách tích hợp macro và
accelerator): [`docs/soc_spec.md`](docs/soc_spec.md).
Báo cáo tổng hợp (IP, sơ đồ, cách hoạt động, tài nguyên, Fmax, testbench):
[`docs/soc_report.md`](docs/soc_report.md).

## Cấu trúc

| Đường dẫn | Nội dung |
|---|---|
| `rtl/soc_top.v` | Top: reset sync, core, 2 adapter, crossbar, các slave |
| `rtl/soc_core2axil.v` | Cổng bộ nhớ của core → AXI4-Lite master (không thêm chu kỳ) |
| `rtl/soc_axil_xbar.v` | Crossbar AXI4-Lite NM × NS có tham số |
| `rtl/soc_axil_sram.v`, `rtl/soc_sram_wrap.v` | AXI4-Lite → SRAM một cổng (read-modify-write cho ghi byte); ghép bank `sram_2k_macro` |
| `rtl/soc_axil2apb.v`, `rtl/soc_apb_mux.v` | Cầu AXI4-Lite → APB, decoder slot 4 KiB |
| `rtl/soc_timer.v`, `rtl/soc_uart.v`, `rtl/soc_fifo.v`, `rtl/soc_gpio.v` | Ngoại vi APB |
| `rtl/soc_axil_regif.v`, `rtl/soc_accel.v` | Giao diện thanh ghi AXI4-Lite và wrapper của accelerator |
| `rtl/accel/accelerator_top.v`, `rtl/accel/pe.v` | Accelerator Lab 2 (systolic 4 × 4), nguyên bản |
| `lib/sram_2k_macro.lib` | Liberty của SRAM macro (thầy giao) |
| `syn/fpga/sram_2k_macro_fpga.v` | Bản thay macro bằng block RAM, chỉ cho flow Vivado |
| `rtl/files.f` | Danh sách file RTL tổng hợp được (đường dẫn tính từ `final_project/`) |
| `sim/sram_2k_macro.v` | Mô hình mô phỏng của SRAM macro (thầy giao) |
| `tb/` | Testbench và checker giao thức (xem bên dưới) |
| `sw/` | Startup, linker script, thư viện, chương trình test C, `build.py` |
| `scripts/run_soc_tests.py` | Build firmware, biên dịch, chạy toàn bộ test |
| `scripts/lint_vivado.tcl` | Kiểm tra khả năng tổng hợp bằng Vivado (FPGA, không phải luồng ASIC) |

Các file 64-bit cũ trong `../bus` và `../peripheral` **không được dùng** trong
SoC này.

## Chạy

Cần QuestaSim/ModelSim (`vlog`, `vsim`) và RISC-V GCC có multilib `rv32i/ilp32`
(`riscv-none-elf-gcc` hoặc `riscv64-unknown-elf-gcc`) trong PATH. Chạy từ
`final_project/`:

```powershell
python soc/scripts/run_soc_tests.py
```

Lệnh này build 15 firmware, biên dịch RTL + testbench, chạy `tb_axil_xbar`
(5 seed), `tb_axil_slaves` (3 seed) và 17 test SoC (khoảng 2 phút). Log nằm trong
`soc/build/sim/`, tổng hợp kết quả trong `summary.json`. Một số tuỳ chọn:

```powershell
python soc/scripts/run_soc_tests.py --tests uart_test,algo_test --xbar-seeds "" --slave-seeds ""
python soc/scripts/run_soc_tests.py --bin C:\questasim64_10.7c\win64
python soc/scripts/run_soc_tests.py --sim xrun        # Cadence Xcelium, chưa chạy thử ở đây
python soc/sw/build.py hello                          # chỉ build firmware
```

Kiểm tra tổng hợp và implementation bằng Vivado (FPGA, không phải luồng ASIC):

```powershell
vivado -mode batch -source soc/scripts/lint_vivado.tcl
vivado -mode batch -source soc/scripts/impl_vivado.tcl -tclargs 10
```

## Kiểm chứng

**Kiểm chứng UVM 1.2 + coverage:** xem [`docs/dv_report.md`](docs/dv_report.md) — khoảng 104.000
lần random, reference model chu kỳ-chính-xác, SVA, functional coverage 100 %, total coverage
theo design unit > 99 %, 29/29 mutant bị bắt. Chạy: `python soc/dv/run_dv.py --jobs 8`.

| Testbench | Nội dung | Kết quả |
|---|---|---|
| `tb_axil_xbar` | Crossbar 3×3 ngẫu nhiên: đọc/ghi song song mỗi master, W trước AW, giao dịch kế tiếp đưa ra sớm, backpressure trên mọi kênh, độ trễ slave 1–4, DECERR/SLVERR, pha bão hoà kiểm tra starvation. Scoreboard + `axil_checker` trên cả 6 cổng | 5 seed × 18.000 giao dịch: PASS. Cấy 10 lỗi vào RTL: bắt được 10/10 |
| `tb_axil_slaves` | SRAM ctrl, cầu APB (APB slave có wait state ngẫu nhiên), accelerator dưới backpressure RREADY/BREADY ngẫu nhiên | 3 seed × 3 slave × 4.000 giao dịch: PASS. Cấy 7 lỗi: bắt được 7/7 |
| `tb_soc` | Chạy firmware thật trên toàn SoC; `axil_checker` trên 5 link nội bộ; kiểm tra cause/tval của trap; lái `uart_rx` từ ngoài; đưa irq ra GPIO; chèn reset bất đồng bộ | 22/22 PASS (bảng dưới). Cấy 15 lỗi ở cấp SoC: 14 bị test SoC bắt, cái còn lại (giữ dữ liệu khi RREADY thấp) không thể xảy ra trong SoC vì core luôn để RREADY=1, và được `tb_axil_slaves` bắt |

| Test SoC | Kiểm tra | Chu kỳ | Lệnh | CPI |
|---|---|---:|---:|---:|
| `hello` | boot, stack, .bss, UART TX, chia trong libgcc | 22.136 | 5.299 | 4,18 |
| `sram_test` | byte/half/word, LB/LH/LBU/LHU mọi lane, march 2 KiB | 98.724 | 28.433 | 3,47 |
| `gpio_test` | DIR/DOUT/SET/CLR/TGL, ghi byte, đồng bộ input, bit 1 / bit 0 chạy qua cả 16 chân | 9.419 | 2.132 | 4,42 |
| `timer_test` | reset, prescaler /10, dừng, carry 64 bit, compare | 16.832 | 4.011 | 4,20 |
| `uart_test` | loopback 256 giá trị byte, thứ tự FIFO, TX overflow, RX overrun, W1C, đổi DIV | 65.657 | 17.035 | 3,85 |
| `accel_test` | ID, đọc/ghi A/B, ghi byte, C sau reset, I×B, A×I, giá trị biên ±128, 24 phép nhân ma trận ngẫu nhiên so với phần mềm, chế độ cộng dồn và tràn 20 bit, done/W1C | 1.297.287 | 362.905 | 3,58 |
| `algo_test` | sort, CRC-32, đệ quy, nhân/chia libgcc | 127.604 | 37.292 | 3,42 |
| `err_load_unmapped` | DECERR → trap cause 5, tval `0x30000000` | 6.410 | 1.398 | — |
| `err_store_apb` | slot APB trống → PSLVERR → SLVERR → cause 7 | 6.582 | 1.435 | — |
| `err_accel_reg` | offset accelerator không tồn tại → SLVERR → cause 5 | 6.413 | 1.399 | — |
| `err_fetch` | nhảy vào vùng APB → DECERR ở cổng lệnh → cause 1 | 7.542 | 1.637 | — |
| `err_store_unmapped` | store vào địa chỉ trống → DECERR → cause 7, tval `0x30000004` | 6.581 | 1.435 | — |
| `uart_rx_test` | testbench gửi 32 khung vào `uart_rx` (liên tục, baud −3 %, +3 %), một khung có stop bit thấp 3 bit (phải bị bỏ, bật frame error, không sinh byte rác), rồi 0x5A | 19.327 | 4.665 | 4,14 |
| `irq_test` | mức `irq` của timer (enable, match, đổi compare) và accelerator (done, W1C, lần chạy mới), đọc qua `gpio_in[15:14]` | 9.004 | 2.163 | 4,16 |
| `long_test` | 20 vòng: 4 KiB dữ liệu ngẫu nhiên, đọc lại word/half, 2 cách tính CRC, sort, nhân ma trận trên accelerator, timer, GPIO | 4.608.839 | 1.368.822 | 3,37 |
| `reset_algo` | `algo_test` bị reset 4 lần khi đang chạy (xung 6 ns < 1 chu kỳ và xung 3 chu kỳ), mỗi lần phải nhả reset nội bộ và fetch lại từ 0, sau đó chạy xong | 163.610 | 46.404 | — |
| `reset_uart` | `uart_test` (loopback, nhiều giao dịch APB) bị reset 3 lần khi đang chạy | 86.660 | 21.517 | — |
| `high_code` | ghi một vòng lặp vào SRAM ở 0x1400 / 0x2800 / 0x3000 rồi chạy nó (PC bit 12/13); reboot 1 lần | 3.216 | 870 | — |
| `err_fetch_high` | nhảy tới 0xFFFF_FFFC → cause 1, tval = 0xFFFF_FFFC; reboot sau trap | 15.084 | 3.274 | — |
| `err_load_misaligned` | `lw` tại 0xFFFF_FFFF → cause 4 (trước khi ra bus); reboot sau trap | 14.750 | 3.204 | — |
| `err_store_misaligned` | `sh` tại 0xFFFF_FFFD → cause 6; reboot sau trap | 15.084 | 3.276 | — |
| `trap_sweep` | 13 lần boot, mỗi lần một trap (11 encoding illegal, đích JAL lệch, EBREAK); testbench kiểm cause/tval từng lần | 3.102 | 829 | — |

Chu kỳ / số lệnh của các test có reboot là tổng qua mọi lần boot (testbench
`+REBOOT_AFTER_HALT=N` reset SoC sau mỗi lần halt và chạy lại chương trình).

Regression riêng của core (`RV32I/scripts/run_tests.py --seeds 1,17`) cũng
được chạy lại trên QuestaSim 10.7c: 392/392 PASS kèm reset suite (log trong
`RV32I/build/regression_questa/`).

Firmware chỉ chứa lệnh RV32I (không có M, C, CSR, FENCE.I), đã kiểm tra trên
disassembly. Mọi test chạy trên mô hình `sram_2k_macro` của thầy (Q có độ trễ
1,2 ns). Testbench slave chạy SRAM controller với macro thật và WSTRB ngẫu nhiên,
nên đường read-modify-write được test dưới backpressure. Cấy 6 lỗi vào phần SRAM
và wrapper accelerator mới (trộn byte, bỏ read-modify-write, chọn sai bank, nạp
sai pha, bỏ chế độ cộng dồn, không xoá được done): bắt được cả 6.

**Vivado implementation (xc7a100t-1, out-of-context, place & route xong,
SRAM macro thay bằng 4 block RAM):** clock mục tiêu 10 ns, WNS −0,995 ns,
WHS +0,028 ns → **Fmax ≈ 91,0 MHz trên FPGA**. Đường găng nằm trong core
(`mem_valid` → flush thanh ghi lệnh của fetch, 12 tầng logic, 78 % là trễ
dây). 0 latch, 0 combinational loop. Tài nguyên: 4.754 LUT, 2.777 FF, 4 BRAM36
(core 2.299 LUT; accelerator 1.483 LUT, 820 FF; crossbar 318 LUT). Đây **không
phải** Fmax GPDK45: máy này không có Genus/Innovus hay thư viện cell 45 nm.
Riêng SRAM macro theo `.lib` có clk→Q 1,2 ns và setup ≤ 0,4 ns, nên không giới
hạn tần số ở 50 MHz.

Test `uart_rx_test` đã tìm ra một lỗi thật và lỗi đó đã được sửa: bộ thu UART bắt đầu khung
khi line ở mức thấp thay vì ở cạnh xuống. Vì vậy sau một khung có stop bit sai (hoặc break) nó
tạo ra byte rác. Giờ nó chỉ bắt đầu ở cạnh xuống.

Testbench SoC chưa kiểm tra baud lệch quá ±3 %.

## Chưa làm

- SDC cho `soc_top`, tổng hợp Genus, kiểm tra tương đương, mô phỏng mức cổng
  (`tb_soc` có `GATE_SIM` để chỉ kiểm tra qua chân), STA, P&R, sign-off.
- Cải thiện PPA (điểm cộng): frontend fetch của core là nút cổ chai CPI; ngắt
  cho timer/UART.
