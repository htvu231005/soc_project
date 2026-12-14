# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4A: NanoRoute Raw + Audit (140 MHz — 0.72)
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set raw_dir  [file join $root reports pnr_140mhz_072 04_route 01_raw]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $raw_dir
file mkdir $ckpt_dir

# Đã restoreDesign 03_cts_140mhz.enc.dat rồi thì để comment dòng dưới:
# restoreDesign [file join $ckpt_dir 03_cts_140mhz.enc.dat] soc_top

setDesignMode -process 45
setMultiCpuUsage -localCpu 4
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *

# Đảm bảo giữ nguyên vị trí 4 SRAM + 10 CTS_BUFS + 84 ICG trước khi đi dây
foreach pat {*CTS_* *RC_CGIC_INST*} {
    set ptrs [dbGet -e -p top.insts.name $pat]
    if {[llength $ptrs] > 0} { dbSet $ptrs.pStatus fixed }
}
puts "LOCKED: CTS_BUFS=[llength [dbGet -e top.insts.name *CTS_*]], ICG=[llength [dbGet -e top.insts.name *RC_CGIC_INST*]], FIXED=[llength [dbGet -e top.insts.pStatus fixed]]"

# Cấu hình NanoRoute: Timing-Driven + SI-Driven (High) + tự sửa Antenna
setAnalysisMode -analysisType onChipVariation -cppr both
setNanoRouteMode -quiet -routeWithTimingDriven true
setNanoRouteMode -quiet -routeWithSiDriven true
setNanoRouteMode -quiet -routeSiEffort high
setNanoRouteMode -quiet -drouteFixAntenna true
setNanoRouteMode -quiet -drouteEndIteration 15

# Chạy đi dây toàn cục + chi tiết
routeDesign
saveDesign [file join $ckpt_dir 04a_routed_raw.enc]

# Xuất bộ report kiểm định thô (01_raw) phục vụ Clean Layout Audit (Lab 05)
reportCongestion -overflow > [file join $raw_dir congestion_raw.rpt]
verify_drc -report [file join $raw_dir verify_drc_raw.rpt]
verifyConnectivity -type all -report [file join $raw_dir verify_conn_raw.rpt]
verifyProcessAntenna -report [file join $raw_dir verify_antenna_raw.rpt]
timeDesign -postRoute -drvReports -outDir [file join $raw_dir setup_drv]
timeDesign -postRoute -hold       -outDir [file join $raw_dir hold]

puts "=== STEP 4A (NANOROUTE RAW 0.72) DONE ==="
