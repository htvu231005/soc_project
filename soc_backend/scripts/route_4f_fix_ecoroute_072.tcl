# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4F: Chạy ecoRoute nối lại các pin lệch sau 4E
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set out_dir  [file join $root reports pnr_140mhz_072 04_route 06_final_clean]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $out_dir

setMultiCpuUsage -localCpu 4
deleteFiller -prefix FILLER

# 1. Nối lại toàn bộ chân pin bị dịch chuyển sau ecoChangeCell + xóa dây thừa
ecoRoute
ecoRoute -fix_drc

# 2. Rải lại Filler & nối nguồn VDD/VSS
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# 3. Kiểm định tổng kết lại toàn bộ (06_final_clean)
verify_drc -report [file join $out_dir verify_drc.rpt]
verifyConnectivity -type all -report [file join $out_dir verify_conn.rpt]
verifyProcessAntenna -report [file join $out_dir verify_antenna.rpt]
timeDesign -postRoute -drvReports -outDir [file join $out_dir setup_drv]
timeDesign -postRoute -hold       -outDir [file join $out_dir hold]
reportCongestion -overflow > [file join $out_dir congestion_final.rpt]
checkPlace [file join $out_dir check_place.rpt]

redirect [file join $out_dir area_final.rpt]       { report_area }
redirect [file join $out_dir power_final.rpt]      { report_power }
redirect [file join $out_dir top_setup_paths.rpt]  { report_timing -late -max_paths 3 }
redirect [file join $out_dir top_hold_reg2reg.rpt] { report_timing -early -path_group reg2reg -max_paths 5 }
redirect [file join $out_dir top_hold_default.rpt] { report_timing -early -path_group default -max_paths 5 }

saveDesign [file join $ckpt_dir 04f_route_final_clean_140mhz.enc]
puts "=== STEP 4F (ECOROUTE CLEAN 0.72) DONE ==="
