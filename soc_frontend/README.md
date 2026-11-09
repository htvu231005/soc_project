# CE434 final project — SoC lõi RISC-V RV32I

| Thư mục | Nội dung |
|---|---|
| [`RV32I/`](RV32I/README.md) | Core RV32I pipeline 5 tầng và regression riêng của core |
| [`soc/`](soc/README.md) | SoC: interconnect AXI4-Lite, APB, SRAM, Timer, UART, GPIO, slot accelerator, testbench, firmware |
| `bus/`, `peripheral/` | Bus AXI 64-bit và ngoại vi 64-bit cũ, **không dùng** trong SoC |

Chạy toàn bộ kiểm tra SoC từ thư mục này:

```powershell
python soc/scripts/run_soc_tests.py
```
