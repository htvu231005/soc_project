# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4D: Dọn 14 max_tran + Giữ Hold khỏe X4+ (0.72)
# - Chạy thẳng trên phiên innovus đang mở 04c_route_margin_140mhz.enc (+92ps/+10ps)
# - Cấm resizing khi sửa Hold, chỉ dùng DLY*X4 / BUFX4-8 để không tái phát max_tran
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set mar_dir  [file join $root reports pnr_140mhz_072 04_route 03_signoff_margin]
set out_dir  [file join $root reports pnr_140mhz_072 04_route 04_clean_margin]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $out_dir

# Lưu lại danh sách 14 lỗi max_tran trước khi sửa để đối chiếu báo cáo
catch { exec sh -c "zcat $mar_dir/setup_drv/*tran.gz > $out_dir/tran_before_4d.rpt" }

setMultiCpuUsage -localCpu 4
deleteFiller -prefix FILLER

# 1. Dọn sạch 14 net max_tran bằng upsizing/buffering (không giảm Setup)
setOptMode -reset
setOptMode -maxDensity 0.95 -setupTargetSlack 0.060 -holdTargetSlack 0.000 -fixDrc true -drcMargin 0.030
optDesign -postRoute -drv

# 2. Đẩy Hold bằng cell khỏe X4+ (KHÔNG cho phép downsize cell logic!)
setOptMode -maxDensity 0.95 -setupTargetSlack 0.060 -holdTargetSlack 0.025 \
    -fixDrc true -drcMargin 0.030 \
    -fixHoldAllowResizing false -fixHoldAllowSetupTnsDegrade false \
    -holdFixingCells {DLY1X4 DLY2X4 DLY3X4 DLY4X4 BUFX4 BUFX6 BUFX8}
optDesign -postRoute -hold -incr

# 3. Vá DRC & rải lại Filler + nối nguồn
ecoRoute -fix_drc
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# 4. Kiểm định tổng kết (04_clean_margin)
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

saveDesign [file join $ckpt_dir 04d_route_clean_margin_140mhz.enc]
puts "=== STEP 4D (CLEAN SIGNOFF MARGIN 0.72) DONE ==="
