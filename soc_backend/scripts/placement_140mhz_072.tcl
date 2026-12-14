# ==============================================================================
# BƯỚC 2: PLACEMENT & PRE-CTS OPTIMIZATION (140 MHz — Floorplan 0.72)
# - Lưu riêng vào pnr_140mhz_072/ để giữ nguyên dữ liệu bản 0.77 cũ.
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set rpt_dir  [file join $root reports pnr_140mhz_072 02_placement]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $rpt_dir
file mkdir $ckpt_dir

# 1. Thiết lập chế độ 45nm, chạy 4 CPU và cấm dùng CLKBUFX2 (yếu/dễ lỗi)
setDesignMode -process 45
setMultiCpuUsage -localCpu 4
setDontUse CLKBUFX2 true

# 2. Cấu hình đặt cell nỗ lực cao cho cả Congestion lẫn Timing, giữ nguyên 53 chân IO
setPlaceMode -place_design_floorplan_mode false
setPlaceMode -place_global_cong_effort high
setPlaceMode -place_global_timing_effort high
setPlaceMode -place_global_place_io_pins false

# 3. Chạy đặt Standard Cell + tối ưu sơ bộ lần đầu
place_opt_design

# 4. Ép thêm biên Setup 300ps trước CTS để chừa chỗ cho skew và hold fixing về sau
setOptMode -setupTargetSlack 0.300
optDesign -preCTS -incr
setOptMode -setupTargetSlack 0.000

# 5. Chèn TIEHI / TIELO nối các chân hằng số 1/0 cho an toàn mạch
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *
setTieHiLoMode -cell {TIEHI TIELO}
addTieHiLo

# 6. Kiểm tra & xuất báo cáo Placement (Vị trí cell, Nghẽn dây, Timing Pre-CTS)
checkPlace [file join $rpt_dir check_place.rpt]
reportCongestion -overflow > [file join $rpt_dir congestion_place.rpt]
reportCongestion -hotSpot  > [file join $rpt_dir congestion_hotspot.rpt]
timeDesign -preCTS -drvReports -outDir [file join $rpt_dir prects_timing]

# 7. Lưu checkpoint sau Placement
saveDesign [file join $ckpt_dir 02_placement_140mhz.enc]
