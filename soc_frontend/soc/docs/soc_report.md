# Báo cáo SoC RV32I — AXI4-Lite + APB

Tài liệu tổng hợp toàn bộ SoC: các IP, sơ đồ, cách hoạt động, tài nguyên, Fmax,
testbench và kết quả kiểm chứng. Đặc tả thanh ghi chi tiết nằm trong
[`soc_spec.md`](soc_spec.md), còn cách chạy nằm trong [`../README.md`](../README.md).

## 1. Tóm tắt

| Hạng mục | Giá trị |
|---|---|
| Core | RV32I, pipeline 5 tầng, in-order, Verilog-2001 |
| Interconnect | Crossbar AXI4-Lite 32 bit, 2 master × 3 slave, đọc/ghi độc lập, round-robin |
| Bus ngoại vi | APB4 (sau cầu AXI4-Lite → APB) |
| Bộ nhớ | 16 KiB = 4 × hard macro `sram_2k_macro` (1024 × 32, GPDK45) |
| Accelerator | Systolic array 4 × 4 int8 của Lab 2 (cộng dồn 20 bit) |
| Ngoại vi | Timer 64 bit, UART 8N1 (TX + RX, FIFO 4), GPIO 16 chân |
| Mục tiêu đề bài | GPDK 45 nm, ≥ 50 MHz |
| **Fmax đo được** | **≈ 91,0 MHz trên FPGA Artix-7** (Vivado, sau place & route; trước lần sửa UART trong DV là 89,5 MHz) |
| Fmax GPDK45 | Chưa có: máy này không có Genus/Innovus/Tempus hay thư viện cell 45 nm |
| Tài nguyên FPGA | 4.763 LUT, 2.782 FF, 4 BRAM36, 0 DSP |
| Kiểm chứng | 25/25 testbench PASS; regression core 392/392 PASS; cấy 38 lỗi, bắt được 38 |
| CPI đo được | 3,3 – 4,6 tuỳ chương trình |

## 2. Danh sách IP

| IP | File | Nguồn | Vai trò |
|---|---|---|---|
| `rv32i_core` | `RV32I/rtl/*.v` | Tự viết | CPU RV32I 40 lệnh, forwarding, trap chính xác, 2 cổng bộ nhớ |
| `soc_reset_sync` | `soc/rtl/soc_reset_sync.v` | Tự viết | Reset: assert bất đồng bộ, nhả đồng bộ sau 2 cạnh clock |
| `soc_core2axil` (×2) | `soc/rtl/soc_core2axil.v` | Tự viết | Cổng bộ nhớ của core → AXI4-Lite master, không thêm chu kỳ |
| `soc_axil_xbar` | `soc/rtl/soc_axil_xbar.v` | Tự viết | Crossbar AXI4-Lite NM × NS có tham số, slave DECERR nội bộ |
| `soc_axil_sram` | `soc/rtl/soc_axil_sram.v` | Tự viết | AXI4-Lite → SRAM một cổng, read-modify-write cho ghi byte |
| `soc_sram_wrap` | `soc/rtl/soc_sram_wrap.v` | Tự viết | Ghép 4 bank macro, chọn Q theo bank đọc gần nhất |
| `sram_2k_macro` | `soc/lib/*.lib`, `soc/sim/sram_2k_macro.v` | Thầy giao | Hard macro 4 KiB, CEN/WEN active-low, không có byte-mask |
| `soc_axil2apb` | `soc/rtl/soc_axil2apb.v` | Tự viết | Cầu AXI4-Lite → APB4 |
| `soc_apb_mux` | `soc/rtl/soc_apb_mux.v` | Tự viết | Decoder APB, slot 4 KiB, slot trống trả PSLVERR |
| `soc_timer` | `soc/rtl/soc_timer.v` | Tự viết | mtime/mtimecmp 64 bit, prescaler, `irq` |
| `soc_uart` + `soc_fifo` | `soc/rtl/soc_uart.v`, `soc_fifo.v` | Tự viết | UART 8N1, FIFO TX/RX 4 byte, cờ overflow/overrun/frame |
| `soc_gpio` | `soc/rtl/soc_gpio.v` | Tự viết | 16 chân, DIR/DOUT/SET/CLR/TGL, input đồng bộ 2 flop |
| `soc_axil_regif` | `soc/rtl/soc_axil_regif.v` | Tự viết | AXI4-Lite → strobe thanh ghi 1 chu kỳ |
| `soc_accel` | `soc/rtl/soc_accel.v` | Tự viết | Wrapper accelerator: thanh ghi A/B/C, nạp lệch pha, done/irq |
| `accelerator_top`, `pe` | `soc/rtl/accel/*.v` | Lab 2 (giữ nguyên) | Systolic array 4 × 4, 16 PE nhân-cộng 8 × 8 → 20 bit |

## 3. Sơ đồ khối

```mermaid
flowchart TB
    RST[soc_reset_sync] --> CPU
    CPU["rv32i_core<br/>pipeline 5 tầng"]
    CPU -- cổng D --> AD["soc_core2axil (m0)<br/>đọc + ghi"]
    CPU -- cổng I --> AI["soc_core2axil (m1)<br/>chỉ đọc"]
    AD --> XBAR
    AI --> XBAR
    XBAR["soc_axil_xbar<br/>AXI4-Lite 2 × 3"]
    XBAR -- s0 --> SC["soc_axil_sram<br/>0x0000_0000"]
    XBAR -- s1 --> BR["soc_axil2apb<br/>0x1000_0000"]
    XBAR -- s2 --> AC["soc_accel<br/>0x2000_0000"]
    SC --> SW["soc_sram_wrap<br/>4 × sram_2k_macro"]
    AC --> SA["accelerator_top<br/>systolic 4 × 4"]
    BR --> MUX[soc_apb_mux]
    MUX --> TM["soc_timer<br/>0x1000_0000"]
    MUX --> UA["soc_uart<br/>0x1000_1000"]
    MUX --> GP["soc_gpio<br/>0x1000_2000"]
```

Chân top-level `soc_top`:

| Chân | Hướng | Ý nghĩa |
|---|---|---|
| `clk` | in | Clock duy nhất của SoC |
| `rst_n` | in | Reset active-low, bất đồng bộ |
| `uart_tx`, `uart_rx` | out / in | UART |
| `gpio_in[15:0]`, `gpio_out[15:0]`, `gpio_oe[15:0]` | in / out / out | GPIO, pad hai chiều ghép bên ngoài |
| `cpu_halt` | out | Core dừng do trap (chương trình kết thúc bằng ECALL) |

### Memory map

| Vùng | Địa chỉ | Kích thước | Cổng I | Cổng D |
|---|---|---|:---:|:---:|
| SRAM | `0x0000_0000` | 16 KiB | có | có |
| Timer | `0x1000_0000` | 4 KiB | — | có |
| UART | `0x1000_1000` | 4 KiB | — | có |
| GPIO | `0x1000_2000` | 4 KiB | — | có |
| Slot APB trống | `0x1000_3000`–`0x1000_FFFF` | | — | SLVERR |
| Accelerator | `0x2000_0000` | 64 KiB | — | có |
| Còn lại | | | DECERR | DECERR |

## 4. Cách hoạt động

### 4.1 Khởi động và kết thúc chương trình

1. `rst_n` xuống thấp: `soc_reset_sync` kéo reset nội bộ xuống ngay lập tức (bất
   đồng bộ). Khi `rst_n` lên lại, reset nội bộ được nhả sau 2 cạnh clock. Mọi
   flop còn lại dùng reset đồng bộ.
2. Core fetch lệnh từ `0x0000_0000`. `crt0.S` đặt stack ở đỉnh SRAM, đặt `gp`,
   xoá `.bss`, rồi gọi `main`.
3. `main` trả về thì `soc_exit` in `PASS` hoặc `FAIL n` qua UART, chờ UART phát
   xong, rồi chạy `ECALL`. Core trap, `cpu_halt = 1`, và chỉ reset mới chạy lại.
4. Khi mô phỏng, firmware được nạp thẳng vào các macro bằng `+SRAM_INIT`.

### 4.2 Một lần fetch lệnh

```
chu kỳ N    core: imem_req, addr  →  core2axil (m1): ARVALID
            xbar: decode → SRAM, round-robin với cổng D → ARREADY (cùng chu kỳ)
            soc_axil_sram: CEN=0, đọc macro
chu kỳ N+1  macro: Q sau 1,2 ns  →  RVALID, RDATA  →  core nhận lệnh
```

Độ trễ bộ nhớ là 1 chu kỳ. Khối fetch của core chỉ cho 1 lệnh đang chờ tại một
thời điểm, nên trung bình khoảng 3 chu kỳ mới có một lệnh. Đây là nguyên nhân
chính khiến CPI ≈ 3,4.

### 4.3 Load/store

- **Load / ghi nguyên word**: giống fetch, 1 chu kỳ.
- **SB/SH** (ghi không đủ 4 byte): macro không có byte-mask, nên
  `soc_axil_sram` làm read-modify-write:
  - chu kỳ nhận: đọc word cũ;
  - chu kỳ sau: ghi `(Q & ~mask) | (wdata & mask)`;
  - B trả về sau chu kỳ ghi.
- **Ngoại vi**: AXI4-Lite → APB: SETUP, ACCESS (chờ PREADY), giữ R/B. Mất 3 chu kỳ
  với ngoại vi không có wait state.
- **Lỗi**: địa chỉ không ánh xạ → DECERR (crossbar trả). Slot APB trống hoặc
  offset thanh ghi sai → SLVERR. Core trap load/store access fault (cause 5/7),
  `trap_tval` = địa chỉ.

### 4.4 Crossbar AXI4-Lite

- Mỗi slave có hai đường độc lập (đọc, ghi), mỗi đường có trọng tài
  round-robin riêng. Khi giao dịch trước đang hoàn tất response thì giao dịch
  mới vẫn được đẩy vào slave ngay trong chu kỳ đó, nên SRAM đạt 1 truy cập mỗi
  chu kỳ.
- Khi AR/AW/W đã được đưa tới slave, grant bị khoá tới lúc handshake, nên VALID
  và payload luôn ổn định đúng quy tắc AXI.
- Mỗi master có tối đa 1 đọc + 1 ghi đang chạy, nên thứ tự response luôn đúng
  mà không cần AXI ID.
- Cổng lệnh chỉ được vào SRAM (`S_ALLOW`), nên fetch không bao giờ chạm thanh ghi
  có side effect.

### 4.5 Accelerator (systolic array 4 × 4)

1. CPU ghi A vào `0x10–0x1C` và B vào `0x20–0x2C` (mỗi word là 4 phần tử int8).
2. CPU ghi `CTRL = 1` (C = A × B) hoặc `CTRL = 3` (C += A × B).
3. Wrapper kéo `start` (kèm `clear` nếu không cộng dồn). Mảng bận 10 chu kỳ. Ở
   chu kỳ t, wrapper đưa A[i][t−i] vào hàng i và B[t−j][j] vào cột j (ngoài
   khoảng 0..3 thì đưa 0). Nhờ vậy PE(i,j) nhận đúng cặp A[i][k], B[k][j] tại
   t = i + j + k.
4. `done` lên, `STATUS.done` (sticky) và `irq` bật. CPU đọc C[i][j] ở
   `0x40 + (4i + j)·4`: wrapper chọn hàng `row_sel` theo địa chỉ đang đọc, rồi
   mở rộng dấu từ 20 lên 32 bit.

Thời gian một phép nhân 4 × 4 trên phần cứng: 10 chu kỳ tính. Phần nạp A/B
(8 lần ghi) và đọc C (16 lần đọc) qua bus mất thêm vài trăm chu kỳ. Phần mềm
RV32I (không có lệnh nhân) mất hàng nghìn chu kỳ cho cùng phép tính.

### 4.6 Ngoại vi

- **Timer**: mtime tăng mỗi `PRESCALE+1` chu kỳ. `STATUS.match = mtime ≥ mtimecmp`;
  `irq = CTRL.irq_en && match`.
- **UART**: TX dịch 10 bit/khung. RX đồng bộ 2 flop, bắt đầu ở **cạnh xuống**,
  lấy mẫu giữa bit, stop bit sai thì bỏ khung và bật `rx_frame_err`.
- **GPIO**: `gpio_oe = DIR`, input qua 2 flop đồng bộ.

## 5. Fmax và tài nguyên

### 5.1 Vivado implementation (FPGA)

`vivado -mode batch -source soc/scripts/impl_vivado.tcl -tclargs 10` chạy tổng
hợp, opt, place, phys_opt và route trên **xc7a100tcsg324-1**, out-of-context.
SRAM macro được thay bằng `syn/fpga/sram_2k_macro_fpga.v`, Vivado ánh xạ nó vào
block RAM.

| Thông số | Giá trị |
|---|---|
| Clock mục tiêu | 10,000 ns |
| WNS (setup) | −0,995 ns |
| WHS (hold) | +0,028 ns |
| **Fmax = 1 / (T − WNS)** | **≈ 91,0 MHz** |
| Ở 20 ns (50 MHz, mục tiêu đề bài) | Đạt, dư khoảng 8 ns |
| Combinational loop / latch | 0 / 0 |

Đường găng nằm trong core: `u_cpu/ex_rs1_reg[4]` → `u_cpu/fetch/pc_reg[21]`, 15 tầng logic
(4 CARRY4 + 11 LUT), 10,85 ns, 76 % là trễ dây: chuỗi forwarding → so sánh nhánh → tính đích
nhảy → PC của fetch. Lần chạy trước (89,5 MHz) đường găng là `mem_valid` → flush của thanh ghi
lệnh fetch; cả hai đều là chuỗi quyết định redirect ở EX/MEM, nên chênh lệch 1,5 MHz là dao
động của place & route sau thay đổi nhỏ ở `soc_uart.v`. Nếu muốn tăng Fmax thì tối ưu chuỗi
redirect này trước (ví dụ đăng ký lại tín hiệu redirect/flush). Accelerator và crossbar không nằm trên đường găng.

### 5.2 Tài nguyên theo khối (FPGA)

| Khối | LUT | FF | BRAM36 |
|---|---:|---:|---:|
| **soc_top** | **4.763** | **2.782** | **4** |
| `u_cpu` (core) | 2.317 | 1.417 | 0 |
| `u_accel` (wrapper + systolic) | 1.478 | 825 | 0 |
| – `u_array` (systolic 4 × 4) | 1.412 | 521 | 0 |
| `u_xbar` (crossbar AXI4-Lite) | 317 | 41 | 0 |
| `u_apb` (cầu AXI → APB) | 244 | 89 | 0 |
| `u_uart` | 160 | 93 | 0 |
| `u_timer` | 104 | 162 | 0 |
| `u_sram_ctrl` | 94 | 85 | 0 |
| `u_gpio` | 13 | 64 | 0 |
| 4 × SRAM (block RAM) | — | — | 4 |

16 bộ nhân 8 × 8 của systolic array được ánh xạ vào LUT (0 DSP).

### 5.3 Về GPDK45

- Máy hiện tại không có Genus/Innovus/Tempus hay thư viện cell GPDK45, nên
  **chưa có Fmax, diện tích và công suất ASIC**. Cell 45 nm nhanh hơn LUT FPGA
  nhiều, nên mục tiêu 50 MHz gần như chắc chắn đạt. Con số thật phải chờ STA
  trên máy lab.
- Theo `sram_2k_macro.lib`: diện tích 8.000 mỗi macro (4 macro = 32.000),
  clk→Q 1,2 ns, setup ≤ 0,40 ns, hold 0,20 ns, chu kỳ tối thiểu 1 ns. Macro
  không giới hạn tần số ở 50–100 MHz.

## 6. Testbench và kiểm chứng

Kiểm chứng UVM 1.2 đầy đủ (random ~104.000 lần, coverage, exclusion, mutation, các lỗi đã tìm
và sửa) nằm trong [`dv_report.md`](dv_report.md). Phần dưới đây là các testbench Verilog có từ trước.

### 6.1 Testbench

| Testbench | File | Kiểm tra gì |
|---|---|---|
| `tb_axil_xbar` | `soc/tb/tb_axil_xbar.v` | Crossbar 3 × 3 ngẫu nhiên: đọc/ghi song song, W trước AW, giao dịch kế tiếp đưa ra sớm, backpressure mọi kênh, độ trễ slave 1–4, DECERR/SLVERR, pha bão hoà đo starvation; scoreboard + so sánh bộ nhớ cuối |
| `tb_axil_slaves` | `soc/tb/tb_axil_slaves.v` | SRAM controller + macro thật (WSTRB ngẫu nhiên → read-modify-write), cầu APB + APB slave có wait state, wrapper accelerator; RREADY/BREADY ngẫu nhiên |
| `tb_soc` | `soc/tb/tb_soc.v` | Toàn SoC chạy firmware C thật; giám sát UART, GPIO loopback, lái `uart_rx` từ ngoài, đưa `irq` ra GPIO, chèn reset bất đồng bộ, kiểm tra cause/tval của trap |
| `axil_checker` | `soc/tb/axil_checker.v` | Checker giao thức AXI4-Lite gắn trên mọi link: VALID/payload ổn định, R/B không đến sớm, X, số giao dịch tối đa |
| `apb_mem_model` | `soc/tb/apb_mem_model.v` | APB slave có kiểm tra SETUP→ACCESS, payload ổn định khi chờ, PSTRB = 0 khi đọc |

### 6.2 Kết quả (QuestaSim 10.7c)

| Test | Nội dung | Chu kỳ | CPI | Kết quả |
|---|---|---:|---:|:---:|
| `tb_axil_xbar` × 5 seed | 18.000 giao dịch mỗi seed | ~24.000 | — | PASS |
| `tb_axil_slaves` × 3 seed | ~4.000 giao dịch mỗi slave | ~28.000 | — | PASS |
| `hello` | boot, UART TX, libgcc | 22.136 | 4,18 | PASS |
| `sram_test` | byte/half/word, LB/LH mọi lane, march 2 KiB | 98.724 | 3,47 | PASS |
| `gpio_test` | DIR/DOUT/SET/CLR/TGL, ghi byte, input, bit 1/0 chạy qua 16 chân | 9.419 | 4,42 | PASS |
| `timer_test` | prescaler, dừng, carry 64 bit, compare | 16.832 | 4,20 | PASS |
| `uart_test` | loopback 256 byte, FIFO, overflow, overrun, đổi DIV | 65.657 | 3,85 | PASS |
| `uart_rx_test` | khung từ ngoài, baud ±3 %, frame error | 19.327 | 4,14 | PASS |
| `accel_test` | I×B, A×I, ±128, 24 ma trận ngẫu nhiên, cộng dồn, tràn 20 bit | 1.297.287 | 3,58 | PASS |
| `algo_test` | sort, CRC-32, đệ quy, nhân/chia | 127.604 | 3,42 | PASS |
| `irq_test` | irq timer và accelerator | 9.004 | 4,16 | PASS |
| `long_test` | 20 vòng bộ nhớ/CRC/sort/accelerator/timer/GPIO | 4.608.839 | 3,37 | PASS |
| `err_load_unmapped` | DECERR → cause 5 | 6.410 | — | PASS |
| `err_store_unmapped` | DECERR → cause 7 | 6.581 | — | PASS |
| `err_store_apb` | PSLVERR → cause 7 | 6.582 | — | PASS |
| `err_accel_reg` | SLVERR → cause 5 | 6.413 | — | PASS |
| `err_fetch` | fetch ngoài SRAM → cause 1 | 7.542 | — | PASS |
| `reset_algo` | 4 lần reset khi đang chạy (có xung 6 ns) | 163.610 | — | PASS |
| `reset_uart` | 3 lần reset khi đang có giao dịch APB | 86.660 | — | PASS |
| `high_code` | chạy code ở 0x1400/0x2800/0x3000, reboot | 3.216 | — | PASS |
| `err_fetch_high` | fetch 0xFFFF_FFFC → cause 1, reboot | 15.084 | — | PASS |
| `err_load_misaligned` | `lw` 0xFFFF_FFFF → cause 4, reboot | 14.750 | — | PASS |
| `err_store_misaligned` | `sh` 0xFFFF_FFFD → cause 6, reboot | 15.084 | — | PASS |
| `trap_sweep` | 13 boot × 1 trap, kiểm cause/tval từng lần | 3.102 | — | PASS |
| **Tổng** | | | | **30/30** |

Regression riêng của core: **392/392 PASS** (49 chương trình × 4 chế độ bộ nhớ
× 2 seed, kèm reset suite).

### 6.3 Kiểm tra độ mạnh của testbench (cấy lỗi)

Mỗi lỗi được cấy vào một bản sao RTL riêng, rồi chạy testbench tương ứng. Nếu
testbench vẫn PASS thì nghĩa là nó yếu.

| Nhóm | Số lỗi cấy | Bị bắt | Ví dụ |
|---|---:|---:|---|
| Crossbar | 10 | 10 | bỏ khoá grant, bỏ giới hạn 1 giao dịch, sai mã DECERR, fixed-priority (starvation), route B sai master |
| Slave AXI | 7 | 7 | không giữ R khi RREADY thấp, nhận AW thiếu W, bỏ qua PREADY, bỏ lỗi ghi |
| Ngoại vi / SoC | 15 | 15 | UART đảo bit, mất cờ overflow, GPIO SET sai, prescaler lệch 1, PSLVERR bị nuốt, cổng I vào được APB, reset không bất đồng bộ. 14 lỗi bị `tb_soc` bắt; lỗi "không giữ R khi RREADY thấp" không thể xảy ra trong SoC (core luôn để RREADY = 1) và bị `tb_axil_slaves` bắt |
| SRAM macro + accelerator | 6 | 6 | trộn byte ngược, bỏ read-modify-write, chọn sai bank, nạp sai pha, bỏ cộng dồn, không xoá được done |
| **Tổng** | **38** | **38** | |

Lỗi thật đã tìm ra và sửa: bộ thu UART bắt đầu khung khi line ở mức thấp thay vì
ở cạnh xuống, nên sinh byte rác sau frame error hoặc break.

### 6.4 Lint

- QuestaSim `vlog -lint`: 0 lỗi, 0 cảnh báo.
- Vivado: 0 latch, 0 loop, 0 multi-driver; chỉ có cảnh báo port không dùng (PROT,
  bit địa chỉ cao, bit cao GPIO).
- Firmware chỉ chứa lệnh RV32I (đã kiểm tra trên disassembly).

## 7. Cách chạy

```powershell
python soc/scripts/run_soc_tests.py                                   # toàn bộ testbench (~2 phút)
vivado -mode batch -source soc/scripts/lint_vivado.tcl                # lint tổng hợp
vivado -mode batch -source soc/scripts/impl_vivado.tcl -tclargs 10    # implementation, Fmax
```

## 8. Giới hạn và hướng phát triển

- **Chưa làm ASIC**: SDC, Genus, kiểm tra tương đương, mô phỏng mức cổng
  (`tb_soc` có `GATE_SIM`), Innovus P&R, STA/DRC/LVS sign-off.
- **CPI ≈ 3,4**: khối fetch của core chỉ cho 1 lệnh đang chờ. Đây là hướng
  tăng performance tốt nhất (điểm cộng PPA).
- **Fmax**: đường găng là chuỗi flush của core, có thể đăng ký lại để tăng tần số.
- **Ngắt**: core chưa có ngắt/CSR. `irq` của timer và accelerator đã có sẵn nhưng
  chưa nối vào core.
- **Accelerator**: chỉ chạy được khối 4 × 4. Ma trận lớn hơn phải chia khối bằng
  phần mềm; chưa có DMA.
- **UART**: chưa kiểm tra với baud lệch quá ±3 %.
