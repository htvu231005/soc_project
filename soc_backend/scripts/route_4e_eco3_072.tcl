# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 4E: ECO đúng 3 cell dọn sạch 100% max_tran (0.72)
# - Chạy thẳng trên phiên innovus đang mở 04d_route_clean_margin_140mhz.enc
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set out_dir  [file join $root reports pnr_140mhz_072 04_route 05_final_eco3]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $out_dir

# Tự kiểm tra tên cell nâng cấp hợp lệ trong thư viện gsclib045
puts "LIB MXI2*   : [dbGet -e head.libCells.name MXI2*]"
puts "LIB DFFHQX* : [dbGet -e head.libCells.name DFFHQX*]"
puts "LIB AOI22X* : [dbGet -e head.libCells.name AOI22X*]"

set c_mxi MXI2X2
if {[llength [dbGet -e head.libCells.name $c_mxi]] == 0} { set c_mxi MXI2X4 }
if {[llength [dbGet -e head.libCells.name $c_mxi]] == 0} { set c_mxi MXI2X1 }
set c_dff DFFHQX2
if {[llength [dbGet -e head.libCells.name $c_dff]] == 0} { set c_dff DFFHQX4 }
set c_aoi AOI22X1

puts "ECO PLAN: g8219->$c_mxi | pwdata_reg[0]->$c_dff | g62498->$c_aoi"

setMultiCpuUsage -localCpu 4
deleteFiller -prefix FILLER

setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoChangeCell -inst u_fabric/u_uart/g8219            -cell $c_mxi
ecoChangeCell -inst {u_fabric/u_apb/pwdata_reg[0]}   -cell $c_dff
ecoChangeCell -inst u_cpu/g62498                     -cell $c_aoi
setEcoMode -batchMode false

ecoRoute -fix_drc
addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
ecoRoute -fix_drc

# Kiểm định đầy đủ bộ 05_final_eco3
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

saveDesign [file join $ckpt_dir 04e_route_final_140mhz.enc]
puts "=== STEP 4E (FINAL ECO3 0.72) DONE ==="
