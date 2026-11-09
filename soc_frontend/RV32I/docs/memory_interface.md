# Hợp đồng memory interface

Cả hai cổng cùng clock với core. Không có bus protocol hay CDC bên trong CPU.
Các vector địa chỉ và dữ liệu rộng 32-bit; strobe DMEM rộng 4-bit.

| Cổng | Output core | Input core |
|---|---|---|
| Instruction | `imem_req`, `imem_addr` | `imem_req_ready`, `imem_rsp_valid`, `imem_rsp_data`, `imem_rsp_error` |
| Data | `dmem_req`, `dmem_we`, `dmem_addr`, `dmem_wdata`, `dmem_wstrb` | `dmem_req_ready`, `dmem_rsp_valid`, `dmem_rsp_data`, `dmem_rsp_error` |

## Request và response

1. Một request được nhận tại cạnh lên khi `req && req_ready`.
2. Khi `req=1 && req_ready=0`, core giữ req và toàn bộ payload không đổi.
3. Mỗi request được nhận phải có đúng một response, kể cả **store**. Memory
   phát `rsp_valid` trong đúng một chu kỳ; data/error có nghĩa ở cạnh lấy mẫu.
4. Không có `rsp_ready`: core dành chỗ trước khi phát request và luôn nhận được
   response của transaction đang chờ. Mỗi cổng tối đa một outstanding.
5. Latency không bị giới hạn bởi RTL. Response cùng chu kỳ nhận request cũng
   được hỗ trợ; response sau nhiều chu kỳ không cần giữ request cao.
6. Không được phát response tự phát, lặp response, hoặc trả response của epoch
   reset trước. Core bỏ qua response không khớp trạng thái; đó không phải cơ chế
   phục hồi cho responder vi phạm giao thức.
7. Hai cổng độc lập: một outstanding instruction và một outstanding data có
   thể tồn tại cùng lúc. Không có ID/tag transaction vì mỗi cổng chỉ một entry.

Ví dụ cạnh clock:

| Cạnh | req | ready | rsp_valid | Diễn giải |
|---:|---:|---:|---:|---|
| N | 1 | 0 | 0 | Giữ request và địa chỉ |
| N+1 | 1 | 1 | 0 | Nhận đúng một request |
| N+2 | 0 | bất kỳ | 0 | Đang chờ |
| N+3 | 0 | bất kỳ | 1 | Hoàn tất transaction |

## Địa chỉ, byte lane và lỗi

IMEM đọc instruction 32-bit tại địa chỉ byte chia hết cho 4. Instruction fetch
không được ánh xạ tới vùng có read side effect vì core có thể fetch speculative.

DMEM luôn xuất **địa chỉ byte của word 32-bit đã align**: `effective_addr & ~3`.
Với load, memory trả đầy đủ word little-endian. Core dùng hai bit thấp của
effective address để chọn lane, sign/zero extend. `dmem_wstrb=0` cho load.

Với store, dữ liệu dịch trái `8 * lane`, strobe chọn đúng byte:

| Lệnh | Effective low bits | wstrb | Dữ liệu byte có hiệu lực |
|---|---:|---|---|
| SB | 0/1/2/3 | 0001/0010/0100/1000 | rs2[7:0] vào lane tương ứng |
| SH | 0/2 | 0011/1100 | rs2[15:0] vào cặp lane tương ứng |
| SW | 0 | 1111 | rs2[31:0] |

Các byte ngoài strobe không có nghĩa. Adapter không được ghi các byte này.
LH/LHU/SH yêu cầu alignment 2; LW/SW yêu cầu alignment 4. Access sai alignment
trap trước khi xuất bất kỳ request DMEM nào; byte access luôn aligned.

`rsp_error=1` được xét chỉ khi `rsp_valid=1`, biến thành access-fault trap.
Response lỗi load không được ghi RF. **Responder phải bảo đảm store trả lỗi
không làm thay đổi bộ nhớ**, nếu muốn precise fault có nghĩa ở cấp hệ thống.
CPU không thể hoàn tác side effect ngoài core đã xảy ra trước response lỗi.

## Flush, trap và reset

Redirect không rút lại request IMEM đã trình bày, kể cả request chưa được nhận.
Core giữ request đến handshake, nhận response, bỏ response đã bị kill rồi fetch
target mới. Fault trên wrong-path response cũng bị bỏ. Một transaction chậm có
thể trì hoãn fetch target; không có timeout phần cứng.

Sau trap, core dừng cấp request mới và ngừng retire lệnh trẻ. Request IMEM cũ
đã trình bày có thể vẫn cần handshake/response để drain; bộ nhớ phải tiếp tục
phục vụ request đó ngay cả khi `trap_valid=1`.

Reset active-low chỉ có hiệu lực tại cạnh lên. Giữ reset ít nhất một cạnh lên.
**Reset phải đồng thời reset/cancel trạng thái transaction của các responder**;
không đưa response trước reset về core sau reset. Nếu SoC không reset bộ nhớ,
adapter phải drain và chặn epoch cũ trước khi nhả reset core. Không có transaction
ID để tự phân biệt response cũ/mới. Nội dung SRAM thật không cần xóa vì hợp đồng
này chỉ yêu cầu hủy giao dịch; testbench xóa mô hình RAM để kiểm chứng restart.
