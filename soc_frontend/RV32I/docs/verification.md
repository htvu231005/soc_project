# Kết quả kiểm chứng

Ngày chạy: 2026-10-16. Simulator thực tế: **ModelSim ALTERA Starter Edition
10.1d**, biên dịch file `.v` theo Verilog, không dùng `-sv`.

## Kết quả đã chạy

**392/392 lần mô phỏng pass**: 49 chương trình × 4 chế độ bộ nhớ × 2 seed
timing (1 và 17). Đã so đúng **29.952 lệnh retire**, **5.408 transaction DMEM**,
trap chính xác, toàn bộ 31 thanh ghi vật lý và 4096 byte RAM cuối mỗi lần chạy.

Các bằng chứng trong workspace:

- [`build/regression/summary.json`](../build/regression/summary.json): 336 lần
  trên 42 chương trình ban đầu; log và trace từng lần nằm cùng thư mục.
- [`build/edge_regression/summary.json`](../build/edge_regression/summary.json):
  56 lần trên 7 chương trình bổ sung và reset suite PASS.
- [`build/edge_regression/reset.log`](../build/edge_regression/reset.log):
  reset request IMEM chưa nhận, IMEM đang outstanding, request DMEM chưa nhận,
  DMEM đang outstanding, và khởi động lại sau trap; kiểm tra reset đồng bộ.
- `python scripts/check_rtl.py`: tất cả 5 module RTL pass source-policy check.
- Python scripts được kiểm tra bằng `py_compile`.

Lệnh tái hiện tổng hợp của hai nhóm trên bằng phiên bản hiện tại:

```powershell
python scripts/run_tests.py --seeds 1,17
```

Runner hiện tại chứa đủ 49 chương trình và chạy reset suite ở cuối. Những lần
smoke run trước đó không cộng vào con số 392.

## Phương pháp và phạm vi

Mô hình Python thực thi ISA tuần tự, không mô hình hóa pipeline/hazard. Chương
trình được encode độc lập với decoder RTL. So sánh trace phát hiện mất/trùng
lệnh, sai PC, sai rd/value, thứ tự transaction sai hoặc request bị lặp. So sánh
bộ nhớ cuối phát hiện ghi sai lane hoặc wrong-path store. So sánh RF cuối kiểm
tra retirement trace không che giấu writeback thực tế sai.

ModelSim testbench kiểm tra payload giữ ổn định khi ready thấp, không request
mới trong khi transaction trước đang outstanding, word address alignment,
load không mang write strobes, không retire trẻ sau trap, trap sticky và
outstanding fetch được drain sau trap. Testbench có watchdog để thất bại thay
vì treo; watchdog không nằm trong RTL.

| Mode | Timing bộ nhớ |
|---:|---|
| 0 | Request nhận và response cùng chu kỳ |
| 1 | Response ở chu kỳ kế tiếp |
| 2 | Ready ngẫu nhiên độc lập, response sau 1–16 chu kỳ |
| 3 | Fetch response một chu kỳ, DMEM response sau 41 chu kỳ, data ready ngẫu nhiên |

Nhóm directed và random bao phủ tất cả 40 mnemonic yêu cầu. Sáu branch đều có
ít nhất một lần taken và not-taken. Các bài bổ sung kiểm tra FENCE ngay sau
store, load vào x0 vẫn phát access/fault, offset âm, load→JALR và mask bit 0,
branch liên tiếp, writer mới nhất ưu tiên khi forward.

Các bài lỗi kiểm tra ECALL, EBREAK, 14 encoding illegal, các dạng halfword/word
misalignment, JAL/JALR/branch misalignment, branch không taken có target
misaligned, IMEM/DMEM access fault, lỗi IMEM wrong-path bị bỏ, lỗi memory cũ
ưu tiên hơn jump trẻ, RESET_VECTOR khác 0 và RESET_VECTOR misaligned.

## Coverage động quan sát từ RTL

Đây là số chu kỳ điều kiện được quan sát, không phải phần trăm code coverage.

| Điều kiện | Tổng số |
|---|---:|
| EX/MEM forwarding candidate | 79 |
| MEM/WB forwarding candidate | 2.603 |
| Load-use hazard | 28.407 |
| Redirect | 1.376 |
| IMEM request backpressure | 2.537 |
| DMEM request backpressure | 2.609 |
| Killed fetch response được drain | 1.036 |
| IF/ID, ID/EX, EX/MEM cùng valid | 53.800 |
| WB forwarding candidate trong lúc EX bị giữ | 0 |

Nhánh giữ lại operand đã forward khi EX stall chưa được kích hoạt trong tập
test này. Logic có trong RTL nhưng chưa có bằng chứng dynamic coverage cho
nhánh đó; không tuyên bố coverage 100% hoặc đã formal-prove unreachable.

Trong summary của nhóm chạy đầu, nhãn mnemonic `sltui` là lỗi đặt tên thống kê
cho **SLTIU**; đã sửa nhãn trong model hiện tại. Encoding và phép tính so sánh
unsigned của bài kiểm tra không thay đổi. Trace RTL và kết quả đối chiếu vẫn
giữ nguyên; không sửa log của lần chạy trước.

## Các kiểm chứng chưa thực hiện

Chưa chạy RISC-V architectural certification suite/RISCOF, Spike/Sail
differential testing, formal proof, toggle/branch coverage closure, synthesis
ASIC, equivalence, gate-level simulation, STA hoặc PPA trên GPDK. Mô hình
Python do cùng dự án xây dựng nên vẫn có rủi ro lỗi chung với RTL. Kết quả
hiện tại là regression chức năng có kiểm tra giao thức, không phải chứng nhận
ISA hay signoff silicon.

Không có giới hạn latency trong core; các bài test chỉ dùng latency hữu hạn
nêu trên. Reset được kiểm tra theo hợp đồng responder hủy epoch cũ. Trường
hợp responder vi phạm protocol không nằm trong bảo đảm chức năng của core.
