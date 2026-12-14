# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 3: CTS & Post-CTS Opt (140 MHz — Floorplan 0.72)
# - Để GigaOpt mặc định tự resize khi sửa DRV & Hold (KHÔNG tắt resizing,
#   KHÔNG ép tay DLY*X1, KHÔNG mở khóa clock/ICG).
# - Lưu riêng vào pnr_140mhz_072/ để giữ nguyên dữ liệu bản 0.77 cũ.
# ==============================================================================
set root     /home/s23521798/soc_project/soc_backend
set rpt_dir  [file join $root reports pnr_140mhz_072 03_cts]
set ckpt_dir [file join $root outputs pnr_140mhz_072 checkpoints]
file mkdir $rpt_dir
file mkdir $ckpt_dir

# Nếu mở phiên Innovus mới tinh, bỏ dấu # ở dòng dưới:
# restoreDesign [file join $ckpt_dir 02_placement_140mhz.enc.dat] soc_top

# 1. Cấu hình công nghệ 45nm, 4 CPU, thư viện Clock đối xứng, OCV+CPPR, NDR CLK_2W2S
setDesignMode -process 45
setMultiCpuUsage -localCpu 4

set_ccopt_property buffer_cells   {CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFX12 CLKBUFX16}
set_ccopt_property inverter_cells {CLKINVX3 CLKINVX4 CLKINVX8 CLKINVX12 CLKINVX16}
set_ccopt_property target_skew      0.060
set_ccopt_property target_max_trans 0.150
setAnalysisMode -analysisType onChipVariation -cppr both

if {[llength [get_db route_rules -if {.name == CLK_2W2S}]] == 0} {
    add_ndr -name CLK_2W2S \
        -width_multiplier   {Metal3 2 Metal4 2 Metal5 2 Metal6 2} \
        -spacing_multiplier {Metal3 2 Metal4 2 Metal5 2 Metal6 2}
    create_route_type -name clk_trunk_rule -non_default_rule CLK_2W2S \
        -top_preferred_layer Metal6 -bottom_preferred_layer Metal3
}
set_ccopt_property route_type clk_trunk_rule -net_type trunk

# 2. Sinh spec & dựng cây xung nhịp (CCOpt)
set spec_file [file join $rpt_dir ccopt_140mhz.spec]
create_ccopt_clock_tree_spec -file $spec_file
source $spec_file
ccopt_design
saveDesign [file join $ckpt_dir 03a_ccopt_raw.enc]

# 3. Post-CTS Opt: bơm Setup + dọn DRV trước, sau đó sửa Hold với margin +10ps
setOptMode -reset
setOptMode -maxDensity 0.95 -setupTargetSlack 0.150 -holdTargetSlack 0.000 -fixDrc true
optDesign -postCTS -drv
optDesign -postCTS -incr

setOptMode -maxDensity 0.95 -setupTargetSlack 0.050 -holdTargetSlack 0.010 -fixDrc true
optDesign -postCTS -drv
optDesign -postCTS -hold

# 4. Nối lại PG pin toàn cục & xuất đầy đủ báo cáo kiểm định cuối CTS
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *

timeDesign -postCTS -drvReports -outDir [file join $rpt_dir postcts_setup_drv]
timeDesign -postCTS -hold       -outDir [file join $rpt_dir postcts_hold]
checkPlace [file join $rpt_dir check_place.rpt]
reportCongestion -overflow > [file join $rpt_dir congestion_postcts.rpt]
verifyConnectivity -type special -net {VDD VSS} -report [file join $rpt_dir verify_connectivity_special.rpt]

redirect [file join $rpt_dir ccopt_skew_groups.rpt] { report_ccopt_skew_groups }
redirect [file join $rpt_dir ccopt_clock_trees.rpt] { report_ccopt_clock_trees }
redirect [file join $rpt_dir top_setup_paths.rpt]   { report_timing -late -max_paths 3 }
redirect [file join $rpt_dir top_hold_reg2reg.rpt]  { report_timing -early -path_group reg2reg -max_paths 5 }
redirect [file join $rpt_dir top_hold_default.rpt]  { report_timing -early -path_group default -max_paths 5 }
redirect [file join $rpt_dir power_postcts.rpt]     { report_power }

set fp [open [file join $rpt_dir cell_stats_cts.rpt] w]
puts $fp "Total insts : [llength [dbGet top.insts]]"
puts $fp "Fixed insts : [llength [dbGet -e top.insts.pStatus fixed]]"
puts $fp "CLK* cells  : [llength [dbGet -e top.insts.cell.name CLK*]]"
puts $fp "DLY* cells  : [llength [dbGet -e top.insts.cell.name DLY*]]"
puts $fp "CTS_BUFS    : [llength [dbGet -e top.insts.name *CTS_*]]"
puts $fp "ICG cells   : [llength [dbGet -e top.insts.name *RC_CGIC_INST*]]"
close $fp

saveDesign [file join $ckpt_dir 03_cts_140mhz.enc]
puts "=== STEP 3 (CTS 0.72) DONE ==="
