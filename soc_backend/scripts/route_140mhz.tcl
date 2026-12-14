# ==============================================================================
# CHẠY THỬ BƯỚC 4: NANOROUTE + POST-ROUTE OPT (SI ON) + FILLER + VERIFY
# ==============================================================================
set tmp_dir /tmp/route140_trial_[pid]
file mkdir $tmp_dir

setMultiCpuUsage -localCpu 4
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *

setAnalysisMode -analysisType onChipVariation -cppr both
setNanoRouteMode -quiet -routeWithTimingDriven true
setNanoRouteMode -quiet -routeWithSiDriven true
setNanoRouteMode -quiet -routeSiEffort high
setNanoRouteMode -quiet -drouteFixAntenna true
setNanoRouteMode -quiet -drouteEndIteration 15

# 1. Đi dây tín hiệu chi tiết (Detailed Routing)
routeDesign

# 2. Tối ưu sau Route (có Crosstalk SI On), giữ maxDensity 0.99 cho bản 0.77
setOptMode -maxDensity 0.99 -setupTargetSlack 0.000 -holdTargetSlack 0.000
optDesign -postRoute
optDesign -postRoute -hold
optDesign -postRoute -drv
optDesign -postRoute -hold

# 3. Vá tự động các lỗi DRC spacing phát sinh (như Metal1 MetSpc)
ecoRoute -fix_drc

# 4. Rải Filler lấp kín 100% chip & nối nguồn lại
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# 5. Kiểm định tổng kết ra màn hình (DRC, Connectivity, Antenna, Setup/Hold, Area, Power)
puts "=================================================================="
puts "KET QUA CHAY THU ROUTE 140 MHz (BAN 0.77)"
puts "=================================================================="
verify_drc
verifyConnectivity -type all
verifyProcessAntenna -report [file join $tmp_dir antenna.rpt]
timeDesign -postRoute -drvReports -outDir [file join $tmp_dir postroute_setup]
timeDesign -postRoute -hold       -outDir [file join $tmp_dir postroute_hold]
report_area
report_power
