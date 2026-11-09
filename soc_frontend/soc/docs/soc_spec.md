# Đặc tả SoC RV32I — AXI4-Lite + APB

## Kiến trúc

```
                 soc_core2axil (m0, PROT=000)                      +-- s0 soc_axil_sram --- soc_sram_wrap (SRAM)
 rv32i_core D ------------------------------+                      |
                                            +-- soc_axil_xbar -----+-- s1 soc_axil2apb --- soc_apb_mux --+-- timer
 rv32i_core I ------------------------------+    (2 master x 3 slave)                                    +-- uart
                 soc_core2axil (m1, PROT=100)                      +-- s2 soc_accel (AXI4-Lite slave)    +-- gpio
```

- Toàn bộ dùng một clock `clk`. Reset ngoài `rst_n` đi qua `soc_reset_sync`:
  assert bất đồng bộ, nhả đồng bộ sau 2 cạnh. Mọi flop khác dùng reset đồng bộ
  active-low như core.
- Bus chính là **AXI4-Lite 32 bit** (không burst, không ID). Ngoại vi tốc độ thấp
  nằm sau cầu **AXI4-Lite → APB** (APB4: PSEL, PENABLE, PWRITE, PADDR, PWDATA,
  PSTRB, PRDATA, PREADY, PSLVERR; không dùng PPROT).
- RTL là Verilog-2001, không `initial`, không latch, không clock gating. File
  chỉ dùng cho mô phỏng nằm trong `soc/sim` và `soc/tb`.

## Memory map

| Vùng | Địa chỉ | Kích thước | Slave | Cổng I | Cổng D |
|---|---|---|---|:---:|:---:|
| SRAM | `0x0000_0000` | 16 KiB (4 × `sram_2k_macro`) | `soc_axil_sram` | có | có |
| APB | `0x1000_0000` | 64 KiB | `soc_axil2apb` | — | có |
| – Timer | `0x1000_0000` | 4 KiB | `soc_timer` | | |
| – UART | `0x1000_1000` | 4 KiB | `soc_uart` | | |
| – GPIO | `0x1000_2000` | 4 KiB | `soc_gpio` | | |
| – slot 3..15 | `0x1000_3000`–`0x1000_FFFF` | | không có → SLVERR | | |
| Accelerator | `0x2000_0000` | 64 KiB | `soc_accel` | — | có |
| Còn lại | | | crossbar trả DECERR | | |

Reset vector là `0x0000_0000`. Cổng lệnh chỉ được vào SRAM, nên fetch không bao
giờ chạm thanh ghi có side effect (đọc RXDATA của UART làm mất byte). Fetch ra
ngoài SRAM nhận DECERR, core trap *instruction access fault* (cause 1).

Lỗi bus biến thành trap chính xác của core: load → cause 5, store → cause 7,
`trap_tval` là địa chỉ byte. Core dừng (`cpu_halt=1`) và chỉ reset mới chạy lại;
core không có CSR/ngắt (xem `RV32I/docs/architecture.md`).

## Interconnect AXI4-Lite

### `soc_core2axil` — cổng core → AXI4-Lite master

Truyền thẳng, không thêm chu kỳ. Hợp lệ theo AXI vì core giữ `req` và payload
cố định tới khi được nhận và không suy ra `req` từ `ready`.

- Đọc: `ARVALID = req && !we`; `req_ready = ARREADY`.
- Ghi: AW và W được đưa ra cùng lúc. Phía core chỉ coi là "nhận" khi cả hai đã
  handshake (cùng chu kỳ hoặc khác chu kỳ).
- `RREADY = BREADY = 1`: core luôn nhận response (tối đa 1 giao dịch mỗi cổng).
  SLVERR/DECERR (`resp[1]=1`) thành `rsp_error`.
- ARPROT/AWPROT: `000` cho cổng dữ liệu, `100` (instruction) cho cổng lệnh.

### `soc_axil_xbar` — crossbar NM × NS

Tham số hoá `NM`, `NS`, `S_BASE`, `S_MASK`, `S_ALLOW` (bit `m*NS+s` cho phép
master `m` vào slave `s`); SoC dùng 2 × 3.

- Đường đọc và đường ghi độc lập; mỗi slave có trọng tài **round-robin** riêng
  cho từng đường. Mỗi slave có tối đa 1 đọc + 1 ghi đang chạy. Giao dịch kế tiếp
  được đẩy ra ngay trong chu kỳ response trước hoàn tất, nên SRAM vẫn đạt 1 truy
  cập/chu kỳ.
- Mỗi master có tối đa 1 đọc + 1 ghi đang chạy, vì vậy thứ tự response luôn đúng
  mà không cần AXI ID.
- Khi AR/AW/W đã được đưa tới slave, grant bị **khoá** tới lúc handshake, nên
  VALID và payload ổn định đúng quy tắc AXI.
- W chỉ được nhận sau khi AW của nó được route (slave được phép chờ AWVALID
  trước khi bật WREADY). Master có thể đưa W trước AW.
- Địa chỉ ngoài mọi cửa sổ master được phép vào sẽ được bộ trả lời nội bộ đáp
  **DECERR** (ghi: nhận cả AW và W rồi trả B). Request đó không tới slave nào.

### Slave

| Khối | Hành vi | Độ trễ (từ handshake đến R/B) |
|---|---|---|
| `soc_axil_sram` | 1 truy cập SRAM/chu kỳ; AR, hoặc AW+W cùng lúc; đọc/ghi luân phiên khi tranh chấp; ghi byte/half bằng read-modify-write. Giữ dữ liệu đọc nếu RREADY thấp | 1 chu kỳ (ghi byte/half: 2) |
| `soc_axil2apb` | 1 giao dịch: SETUP, ACCESS (chờ PREADY), giữ R/B tới khi nhận; PSLVERR → SLVERR | 3 chu kỳ khi PREADY=1 |
| `soc_axil_regif` (trong `soc_accel`) | AXI4-Lite → strobe thanh ghi 1 chu kỳ (`reg_we`, `reg_re`, `reg_addr`, `reg_rdata`, `reg_err`) | 1 chu kỳ |

## Thanh ghi ngoại vi

Mọi thanh ghi rộng 32 bit, cách nhau 4 byte. Ghi có tôn trọng PSTRB/WSTRB (ghi
byte được). Offset không tồn tại trả SLVERR; ghi vào thanh ghi chỉ đọc bị bỏ qua.

### Timer — `0x1000_0000`

| Offset | Tên | Truy cập | Mô tả |
|---|---|---|---|
| 0x00 | CTRL | RW | bit0 cho phép đếm, bit1 cho phép `irq` (chưa nối vào core) |
| 0x04 | PRESCALE | RW | [15:0]: mtime tăng mỗi PRESCALE+1 chu kỳ clock |
| 0x08 / 0x0C | MTIME_LO / HI | RW | bộ đếm 64 bit, reset 0 |
| 0x10 / 0x14 | MTIMECMP_LO / HI | RW | ngưỡng so sánh, reset toàn bit 1 |
| 0x18 | STATUS | R | bit0 match = (mtime ≥ mtimecmp) |

### UART — `0x1000_1000` (8N1, FIFO TX 4 byte và RX 4 byte)

| Offset | Tên | Truy cập | Mô tả |
|---|---|---|---|
| 0x00 | TXDATA | W / R | W: [7:0] đưa vào FIFO TX (đầy thì bỏ và bật TX_OVF). R: bit31 = FIFO TX đầy |
| 0x04 | RXDATA | R | [7:0] byte cũ nhất, bit31 = FIFO RX rỗng. Đọc khi FIFO có dữ liệu sẽ lấy byte ra |
| 0x08 | STATUS | R / W1C | bit0 tx_full, 1 tx_empty, 2 tx_idle, 3 rx_valid, 4 rx_full, 5 rx_overrun, 6 rx_frame_err, 7 tx_overflow. Bit 5..7 sticky, ghi 1 để xoá |
| 0x0C | DIV | RW | [15:0] số chu kỳ clock mỗi bit (≥ 4). Reset `UART_DIV` = 434 (115200 baud @ 50 MHz) |

Sai lệch baud mà bộ thu chịu được (stop bit là mẫu cuối): DIV = 4: −5.0 % / +2.7 %;
DIV = 5: −4.0 % / +4.4 %; DIV ≥ 6: ít nhất ±3.7 %. Như vậy ±3 % được đảm bảo khi DIV ≥ 5,
còn DIV = 4 chỉ được ±2.7 %. Chỉ có 4 mẫu mỗi bit và 1 chu kỳ bất định khi bắt cạnh start,
nên không offset nguyên nào đạt ±3 % ở DIV = 4 (phân tích trong `soc_uart.v` và
`docs/dv_report.md`).

### GPIO — `0x1000_2000` (`GPIO_W` = 16 chân)

| Offset | Tên | Truy cập | Mô tả |
|---|---|---|---|
| 0x00 | DIN | R | mức chân vào sau bộ đồng bộ 2 flop |
| 0x04 | DOUT | RW | thanh ghi ra |
| 0x08 | DIR | RW | 1 = SoC lái chân (`gpio_oe`) |
| 0x0C / 0x10 / 0x14 | SET / CLR / TGL | W | DOUT \|= v, DOUT &= ~v, DOUT ^= v; đọc ra 0 |

Ở top, mỗi chân có `gpio_in`, `gpio_out`, `gpio_oe` riêng; pad hai chiều được
ghép bên ngoài.

### Accelerator — `0x2000_0000` (systolic array 4×4 int8 của Lab 2)

| Offset | Tên | Truy cập | Mô tả |
|---|---|---|---|
| 0x00 | ID | R | `0xACC0_0002` |
| 0x04 | CTRL | W | bit0 start, bit1 accumulate (giữ C, cộng thêm A×B); bỏ qua khi đang bận; đọc ra 0 |
| 0x08 | STATUS | R / W1C | bit0 busy, bit1 done (sticky; ghi 1 hoặc start sẽ xoá) |
| 0x10–0x1C | A_ROW0..3 | RW | byte j = A[i][j] (có dấu) |
| 0x20–0x2C | B_ROW0..3 | RW | byte j = B[k][j] (có dấu) |
| 0x40–0x7C | C[i][j] | R | tại 0x40 + (4i + j)·4, mở rộng dấu từ 20 bit |

Một phép nhân chạy 10 chu kỳ `busy` sau khi start. Wrapper tự nạp lệch pha: ở chu
kỳ t, hàng i nhận A[i][t−i], cột j nhận B[t−j][j], ngoài khoảng 0..3 thì là 0.
Bộ cộng dồn 20 bit sẽ tràn (wrap) nếu cộng dồn quá ±524.287. Không ghi A/B
khi đang bận. `irq` = done.

## SRAM hard macro

- `soc_sram_wrap` ghép `SRAM_BANKS` macro `sram_2k_macro` (1024 × 32, 4 KiB,
  `CEN`/`WEN` active-low, chỉ ghi nguyên word). Bank được chọn bằng
  `addr[AW-1:10]`, và Q được chọn theo bank đọc gần nhất. Mặc định 4 bank =
  16 KiB. Nếu đổi số bank thì sửa cả `SRAM_SIZE` trong `sw/common/soc.h` và
  `LENGTH` trong `sw/common/link.ld`.
- Macro không có byte-mask, nên `soc_axil_sram` làm read-modify-write cho mọi
  lần ghi có WSTRB khác `1111`: đọc ở chu kỳ nhận, ghi word đã trộn ở chu kỳ sau.
  Ghi nguyên word và đọc vẫn mất 1 chu kỳ.
- Khi mô phỏng, firmware được nạp bằng `+SRAM_INIT` vào các macro. Phần nạp nằm
  trong `translate_off`, nên công cụ tổng hợp bỏ qua.
- Tổng hợp ASIC: dùng `lib/sram_2k_macro.lib`, để macro là hard macro (không
  đọc `sim/sram_2k_macro.v`). Flow Vivado dùng `syn/fpga/sram_2k_macro_fpga.v`.

## Giới hạn hiện tại

- CPI đo được khoảng 3,4–4,6. Nguyên nhân là frontend của core chỉ cho 1 fetch
  đang chờ và có bubble (khoảng 1 lệnh mỗi 3 chu kỳ khi bộ nhớ trả sau 1 chu
  kỳ), không phải do bus.
- Core không có ngắt/CSR. Timer và UART chỉ dùng kiểu polling.
- SRAM một cổng dùng chung cho lệnh và dữ liệu.
- UART không có parity và không có flow control.
