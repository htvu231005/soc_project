# Kiến trúc và các quyết định thiết kế

## Luồng dữ liệu

```mermaid
flowchart LR
    IM[Instruction memory] <--> IF[IF: PC / request / response]
    IF --> IFID[IF/ID valid buffer]
    IFID --> ID[ID: decode / RF / immediate]
    ID --> IDEX[ID/EX valid]
    IDEX --> EX[EX: forwarding / ALU / branch]
    EX --> EXMEM[EX/MEM valid]
    EXMEM --> MEM[MEM: LSU / response / trap]
    MEM <--> DM[Data memory]
    MEM --> MEMWB[MEM/WB valid]
    MEMWB --> WB[WB: RF write / retirement]
    EXMEM -. forwarding .-> EX
    MEMWB -. forwarding .-> EX
    WB -. bypass .-> ID
    EX -. redirect .-> IF
```

Các stage tiến độc lập bằng valid/ready nội bộ. Không dùng global clock gate.
IF/ID nằm trong module fetch; ba pipeline register còn lại nằm trong core.
Đây là pipeline 5 tầng thật, nhưng fetch một outstanding và buffer một entry
có bubble: không cam kết IPC=1. Với response cùng chu kỳ, frontend thường cấp
một lệnh mỗi hai chu kỳ; response một chu kỳ thường cấp một lệnh mỗi ba chu kỳ.
MEM wait state làm tăng CPI. Clock 50 MHz không đồng nghĩa 50 MIPS.

## Dữ liệu trong pipeline

| Register | Dữ liệu/control chính | Hold / flush |
|---|---|---|
| IF/ID | valid, pc, instr, access_fault, misaligned | Giữ khi ID bận; redirect/trap xóa valid |
| ID/EX | pc/instr, rs1/rs2/rd, giá trị toán hạng, imm, ALU/control, exception | Giữ khi MEM bận hoặc load-use; cập nhật toán hạng đã forward để không mất nguồn WB; redirect/trap xóa valid |
| EX/MEM | pc/instr, kết quả/địa chỉ, store data, rd/we, loại memory/funct3, exception | Giữ đến response nếu memory; `mem_sent` chặn request lặp; trap xóa valid |
| MEM/WB | pc/instr, kết quả cuối, rd/we, valid | WB luôn tiêu thụ trong một chu kỳ; valid mới chỉ nhận lệnh MEM hoàn tất không lỗi |

Thứ tự ưu tiên là reset, flush liên quan, advance, hold. Redirect chỉ flush
các lệnh trẻ trong IF/ID và ID/EX, không flush branch/jump đã vào EX/MEM hoặc
các lệnh cũ hơn. Trap ở MEM chặn EX tiến và chặn ID, hủy các lệnh trẻ. Một lệnh
cũ hơn đang ở WB vẫn được ghi/retire ngay cạnh phát trap.

Reset đồng bộ xóa valid, trạng thái transaction, trap, PC và register file.
Dữ liệu payload không cần xóa khi flush: valid đã chặn toàn bộ side effect.

## Hazard và forwarding

- WB→ID bypass xử lý đọc/ghi cùng thanh ghi ở cùng cạnh clock, độc lập công nghệ RF.
- EX/MEM→EX ưu tiên cao hơn MEM/WB→EX vì là writer mới hơn. Chỉ forward
  kết quả EX hợp lệ, không forward địa chỉ của load, không forward từ rd=x0.
- MEM/WB→EX có thể cấp ALU, branch compare, JALR base và store data.
- Khi EX phụ thuộc load ở MEM, EX giữ và không redirect. Ngay cả khi response
  load đến, chờ kết quả đăng ký tại WB rồi forward ở chu kỳ sau.
- Store base và store data đều dùng toán hạng đã forward. `use_rs1/use_rs2`
  tránh hazard giả từ các bit instruction không phải thanh ghi nguồn.
- Trong thời gian EX bị giữ, giá trị forward được lưu lại vào operand registers.
  Cơ chế này bảo vệ khi nguồn WB hết valid trước khi EX được phép tiến.

MEM stall giữ EX/MEM và ID/EX; IF chỉ có thể điền buffer đã dành chỗ. WB không
bị đóng băng theo MEM nên không ghi trùng. IMEM stall không chặn việc drain
các lệnh đã nằm trong pipeline.

Branch được quyết định tại EX. Điều kiện signed dùng `$signed`, unsigned dùng
so sánh unsigned. Branch không taken giữ luồng tuần tự; taken/JAL/JALR flush
frontend. JALR xóa bit 0 trước khi kiểm tra alignment 4 byte. Branch không taken
không trap chỉ vì target giả định bị misaligned.

## ISA và trap

LUI lấy U-immediate, AUIPC cộng PC của chính lệnh, JAL/JALR write back PC+4.
Shift dùng 5 bit thấp của shift amount. Decode kiểm tra opcode/funct3/funct7;
M-extension, Zicsr, FENCE.I, MRET, compressed và encoding không hỗ trợ đều illegal.
FENCE với funct3=0 chấp nhận và bỏ qua các trường reserved theo chính sách RV32I:
thực thi ordering mạnh, chờ các access cũ hơn hoàn tất trước access trẻ hơn.
Không có store buffer, chỉ một transaction DMEM, nên thứ tự MEM bảo đảm điều đó.

Exception đi cùng lệnh tới MEM và chỉ trở thành trap khi mọi lệnh cũ hơn đã hoàn
tất. Không ghi rd của lệnh lỗi; không phát request misaligned. Ưu tiên lỗi của
lệnh cũ hơn so với branch hoặc exception của lệnh trẻ.

| Cause | Nghĩa | `trap_tval` |
|---:|---|---|
| 0 | Instruction address misaligned | Target sau mask JALR, hoặc RESET_VECTOR lỗi |
| 1 | Instruction access fault | PC fetch lỗi |
| 2 | Illegal instruction | Toàn bộ instruction 32-bit |
| 3 | EBREAK | PC của EBREAK |
| 4 | Load address misaligned | Effective byte address |
| 5 | Load access fault | Effective byte address |
| 6 | Store address misaligned | Effective byte address |
| 7 | Store access fault | Effective byte address |
| 11 | ECALL theo quy ước execution environment | 0 |

`trap_pc` luôn là PC của lệnh lỗi, không phải target của jump. Cause 11 là quy
ước tương thích số hiệu machine ECALL; core không triển khai machine mode/CSR.
`trap_valid` là sticky, không phải pulse, và chỉ reset mới khởi động lại.

Các output `retire_*` là trace đăng ký. Chỉ đọc chúng khi `retire_valid=1`.
Lệnh không ghi RF có `retire_we=0`, `retire_rd=0`, `retire_wdata=0`.
Lệnh trap không retire. Trong chu kỳ đầu `trap_valid=1`, trace vẫn có thể chứa
một lệnh WB cũ hơn hoàn tất cùng cạnh clock. Trace không phải giao diện RVFI.
