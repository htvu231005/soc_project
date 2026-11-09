# ASIC handoff — GPDK 45nm, mục tiêu 20 ns

## Trạng thái thực tế

Chưa chạy Genus, Tempus, Yosys hoặc place-and-route trong môi trường hiện tại.
Không tìm thấy executable Genus/Tempus/Yosys hoặc bộ Liberty standard cell phù
hợp. Do đó chưa có mapped netlist GPDK, WNS/TNS, area hay power đã đo. Script ở
đây là flow template cần được kiểm tra với phiên bản Cadence cài tại phòng lab.

GPDK là bộ công nghệ; technology mapping cần thêm thư viện standard cell thực
tế tương thích với quy trình lab, ví dụ bộ GSCLIB đi kèm khi được cấp quyền.
Không dùng tên library giả và không suy ra cell area từ số dòng RTL.

## Tổng hợp

`scripts/synth_genus.tcl` đọc Verilog-2001, elaborate top, kiểm tra unresolved,
đọc SDC, chạy generic/map/optimization và xuất netlist, SDC, area/gates/timing.
Không tự tạo clock gating hoặc thêm macro SRAM.

Ví dụ trên host Linux có Cadence, thay các đường dẫn bằng library được cung cấp:

```sh
export LIBERTY_FILES='/absolute/path/to/actual_slow_corner.lib'
# Ví dụ 0.02 chỉ phù hợp khi Liberty dùng pF và interface budget là 20 fF.
export OUTPUT_LOAD=0.02
genus -no_gui -files scripts/synth_genus.tcl
```

`LIBERTY_FILES` là Tcl list, dùng braces cho từng đường dẫn có dấu cách.
SDC khai báo period 20 ns, setup uncertainty 0.2 ns, hold uncertainty 0.1 ns,
input/output max delay 4 ns, min delay 0.2 ns. Các IO delay là giả định tích hợp,
phải thay bằng budget thật khi nối memory/SoC. Xác nhận time unit của tool/library
là ns, kiểm tra capacitance unit trước khi đặt OUTPUT_LOAD.

Reset là đồng bộ và được timing như input khác; không đặt false path cho reset.
Các output trace/trap cũng được constraint. Khi top tích hợp không dùng trace,
synthesis có thể loại logic trace tương ứng.

Nếu có Yosys, `scripts/synth_yosys.ys` cung cấp structural synthesis độc lập
công nghệ và kiểm tra latch/unresolved. Kết quả này không thay thế mapping GPDK:

```sh
yosys -l build/yosys.log scripts/synth_yosys.ys
```

## STA và tiêu chí nghiệm thu

```sh
export LIBERTY_MAX='/absolute/path/to/actual_slow_corner.lib'
export LIBERTY_MIN='/absolute/path/to/actual_fast_corner.lib'
tempus -no_gui -files scripts/sta_tempus.tcl
```

Tempus template đọc mapped netlist/SDC từ `build/genus`, chạy setup/hold và xuất
violations. `SPEF_FILE` tùy chọn để đọc parasitic sau implementation. Không có
SPEF thì kết quả chỉ là pre-layout estimate. Physical signoff còn cần extracted
parasitics, clock tree, corner/OCV chính xác và kiểm tra setup/hold mọi corner.

Cần kiểm tra không có unresolved/blackbox/latch, không có path chưa constraint,
WNS setup/hold không âm, TNS bằng 0 theo constraint/corner thật. Gate-level
simulation với cell models và equivalence RTL/netlist chưa được thực hiện.

Power chỉ có ý nghĩa khi chỉ rõ library/corner, voltage, frequency, hoạt động
switching (VCD/SAIF), scope và coverage annotation. Chưa cung cấp con số power
vectorless dưới tên measured power.

## Các hướng PPA có căn cứ để đo tiếp

RF hiện dùng flip-flop có reset (31 × 32 bit); x0 là constant, không tốn storage.
Không giả định hard macro. Các đường nên xem trong timing report gồm RF/bypass
→ forwarding → ALU/branch compare, comparator/target → redirect, và memory
response → lane selection/sign extension → WB.

Có thể đo lợi ích của giảm reset payload, tối ưu operand mux, hoặc tăng buffering
fetch để cải thiện IPC. Chỉ đổi sau khi có baseline PPA và chạy lại regression;
không thêm cache/branch prediction/bus để vượt phạm vi CPU core.
