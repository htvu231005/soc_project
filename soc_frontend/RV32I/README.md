# RV32I core — pipeline 5 tầng

Core Verilog-2001 độc lập, in-order, single-issue, datapath/address 32-bit,
32 thanh ghi, reset đồng bộ active-low. Chỉ gồm CPU và môi trường kiểm chứng;
không có bus SoC, ngoại vi, cache, SRAM macro hay FPGA primitive.

Workspace ban đầu trống. Thiết kế mới hỗ trợ 40 lệnh RV32I cơ bản được yêu cầu,
hai cổng bộ nhớ request/response độc lập, forwarding, backpressure và precise trap.
Mục tiêu clock là **50 MHz / 20 ns**; đây là constraint, chưa phải timing đã đo.

## Sử dụng

Top module: [`rtl/rv32i_core.v`](rtl/rv32i_core.v).
Biên dịch các file trong [`rtl/files.f`](rtl/files.f), thêm `rtl` vào include path.
Tham số `RESET_VECTOR` mặc định `32'h00000000`.

```powershell
python scripts/check_rtl.py
python scripts/run_tests.py --seeds 1,17
```

Runner tự chọn Icarus nếu có trong PATH, nếu không dùng ModelSim. Trên máy hiện
tại đã tìm thấy ModelSim 10.1d tại `D:\intelFPGA-ModelSim\modelsim_ase\win32aloem`.
Có thể đổi bằng `MODELSIM_BIN` hoặc `--modelsim-bin`. Ví dụ trên Linux:

```sh
python3 scripts/run_tests.py --sim iverilog --seeds 1,17
```

Không cần assembler hoặc thư viện Python bên ngoài. Runner tạo chương trình bằng
encoder, chạy RTL thật, so từng lệnh retire và từng transaction với mô hình ISA
tuần tự, rồi so toàn bộ thanh ghi và 4096 byte data memory. Chạy bằng Icarus chưa
được kiểm tra trong môi trường hiện tại; kết quả thực tế dùng ModelSim.

```powershell
python scripts/run_tests.py --case directed --modes 0,2,3 --output build/quick
```

`build/<output>/` chứa log compile, log mô phỏng, trace và `summary.json`.
Script dùng thư mục tạm ASCII vì ModelSim cũ không xử lý được đường dẫn Unicode.

## Tài liệu và file

| File | Nội dung |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | Pipeline, forwarding, stall, flush, trap |
| [`docs/memory_interface.md`](docs/memory_interface.md) | Hợp đồng bộ nhớ và reset bắt buộc khi tích hợp |
| [`docs/verification.md`](docs/verification.md) | Kết quả thực tế và giới hạn kiểm chứng |
| [`docs/asic_flow.md`](docs/asic_flow.md) | Genus/Tempus, GPDK 45nm và constraint 20 ns |
| `rtl/rv32i_fetch.v` | PC, request slot, outstanding state, IF/ID buffer |
| `rtl/rv32i_decode.v` | Decode chặt encoding, immediate, instruction exception |
| `rtl/rv32i_alu.v`, `rtl/rv32i_regfile.v` | ALU và register file có WB→ID bypass |
| `rtl/rv32i_core.v` | ID/EX, EX/MEM, MEM/WB, hazard, forwarding, LSU, retirement |
| `tb/tb_core.v`, `tb/tb_reset.v` | Bộ nhớ kiểm chứng có wait state và kiểm tra reset |
| `scripts/reference.py`, `scripts/programs.py` | Mô hình ISA và chương trình kiểm chứng |

Trap dùng giao diện execution environment riêng: `trap_valid` giữ đến reset,
`trap_cause`, `trap_pc`, `trap_tval` lưu nguyên nhân. Không có CSR, MRET hay
privileged architecture. Hệ thống tích hợp phải chấp nhận chính sách dừng core
này hoặc bổ sung cơ chế trap/resume trong một phạm vi công việc tiếp theo.

RTL không dùng `initial`, delay, SystemVerilog hay clock gating tổ hợp.
`initial` và delay chỉ có trong testbench không tổng hợp.

Nguồn ISA chính: [RISC-V RV32I specification](https://docs.riscv.org/reference/isa/unpriv/rv32).
