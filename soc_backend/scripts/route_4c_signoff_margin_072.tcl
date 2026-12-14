# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4C: Nâng biên Setup & Hold chuẩn Signoff (0.72)
# - Nạp từ 04b_postroute_opt.enc (trước Filler), lưu riêng sang 03_signoff_margin/
#   và 04c_route_margin_140mhz.enc để giữ nguyên mốc 02_final đã push.
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set mar_dir  [file join $root reports pnr_140mhz_072 04_route 03_signoff_margin]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $mar_dir

restoreDesign [file join $ckpt_dir 04b_postroute_opt.enc.dat] soc_top

setDesignMode -process 45
setMultiCpuUsage -localCpu 4
setAnalysisMode -analysisType onChipVariation -cppr both
setNanoRouteMode -quiet -routeWithTimingDriven true
setNanoRouteMode -quiet -routeWithSiDriven true
setNanoRouteMode -quiet -routeSiEffort high
setNanoRouteMode -quiet -drouteFixAntenna true

# 1. Nới biên Setup nhẹ (+56ps -> ~+80-90ps) trước khi đẩy Hold
setOptMode -reset
setOptMode -maxDensity 0.95 -setupTargetSlack 0.090 -holdTargetSlack 0.000 -fixDrc true
optDesign -postRoute -incr

# 2. Đẩy Hold lên biên an toàn Signoff (+6ps -> ~+25-30ps), giữ Setup >= +60ps
setOptMode -maxDensity 0.95 -setupTargetSlack 0.060 -holdTargetSlack 0.030 -fixDrc true
optDesign -postRoute -hold -incr

# 3. Vá DRC & rải Filler + nối lại nguồn VDD/VSS
ecoRoute -fix_drc
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# 4. Kiểm định đầy đủ bộ 03_signoff_margin
verify_drc -report [file join $mar_dir verify_drc.rpt]
verifyConnectivity -type all -report [file join $mar_dir verify_conn.rpt]
verifyProcessAntenna -report [file join $mar_dir verify_antenna.rpt]
timeDesign -postRoute -drvReports -outDir [file join $mar_dir setup_drv]
timeDesign -postRoute -hold       -outDir [file join $mar_dir hold]
reportCongestion -overflow > [file join $mar_dir congestion_margin.rpt]
checkPlace [file join $mar_dir check_place.rpt]

redirect [file join $mar_dir area_margin.rpt]      { report_area }
redirect [file join $mar_dir power_margin.rpt]     { report_power }
redirect [file join $mar_dir top_setup_paths.rpt]  { report_timing -late -max_paths 3 }
redirect [file join $mar_dir top_hold_reg2reg.rpt] { report_timing -early -path_group reg2reg -max_paths 5 }
redirect [file join $mar_dir top_hold_default.rpt] { report_timing -early -path_group default -max_paths 5 }

saveDesign [file join $ckpt_dir 04c_route_margin_140mhz.enc]
puts "=== STEP 4C (SIGNOFF MARGIN 0.72) DONE ==="
