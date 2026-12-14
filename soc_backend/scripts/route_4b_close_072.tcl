# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4B: Fix 4 max_tran + 1 Hold + 1 DRC + Filler
#                            & Final Signoff Audit (140 MHz — Floorplan 0.72)
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set raw_dir  [file join $root reports pnr_140mhz_072 04_route 01_raw]
set fin_dir  [file join $root reports pnr_140mhz_072 04_route 02_final]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $fin_dir
file mkdir $ckpt_dir

# Ghi lại path Hold lỗi duy nhất của 01_raw để trích dẫn báo cáo Lab 05
redirect [file join $raw_dir top_hold_raw.rpt] { report_timing -early -max_paths 3 }

# 1. Tối ưu nhẹ chỉ dọn 4 max_tran & 1 đường Hold (<0.5ps), giữ Setup >= 0.000
setMultiCpuUsage -localCpu 4
setOptMode -reset
setOptMode -maxDensity 0.95 -setupTargetSlack 0.000 -holdTargetSlack 0.005
optDesign -postRoute -drv
optDesign -postRoute -hold

# 2. Vá nốt lỗi Metal1 SPACING & lưu mốc trước Filler
ecoRoute -fix_drc
saveDesign [file join $ckpt_dir 04b_postroute_opt.enc]

# 3. Rải Filler lấp kín 100% chip & nối lại nguồn VDD/VSS
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# 4. Kiểm định tổng kết (02_final) phục vụ báo cáo Lab 05
verify_drc -report [file join $fin_dir verify_drc.rpt]
verifyConnectivity -type all -report [file join $fin_dir verify_conn.rpt]
verifyProcessAntenna -report [file join $fin_dir verify_antenna.rpt]
timeDesign -postRoute -drvReports -outDir [file join $fin_dir setup_drv]
timeDesign -postRoute -hold       -outDir [file join $fin_dir hold]
reportCongestion -overflow > [file join $fin_dir congestion_final.rpt]
checkPlace [file join $fin_dir check_place.rpt]

redirect [file join $fin_dir area_final.rpt]       { report_area }
redirect [file join $fin_dir power_final.rpt]      { report_power }
redirect [file join $fin_dir top_setup_paths.rpt]  { report_timing -late -max_paths 3 }
redirect [file join $fin_dir top_hold_reg2reg.rpt] { report_timing -early -path_group reg2reg -max_paths 5 }
redirect [file join $fin_dir top_hold_default.rpt] { report_timing -early -path_group default -max_paths 5 }

saveDesign [file join $ckpt_dir 04_route_140mhz.enc]
puts "=== STEP 4B (FINAL ROUTE + FILLER + AUDIT 0.72) DONE ==="
