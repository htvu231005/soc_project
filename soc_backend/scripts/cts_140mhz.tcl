# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 3: Clock Tree Synthesis (CTS) & Post-CTS Opt (140 MHz)
# - Chạy tiếp ngay sau bước Placement (đang mở sẵn trong Innovus) hoặc sau khi
#   nạp checkpoint 02_placement_140mhz.enc.
# - Sử dụng: 4 CPU, NDR CLK_2W2S (M3-M6), target skew 60ps, OCV + CPPR.
# - Thứ tự tối ưu chuẩn VLSI Expert: DRV -> Hold -> Hold incr -> Setup incr.
# ==============================================================================

set root     /home/s23521798/soc_project/soc_backend
set rpt_dir  [file join $root reports pnr_140mhz 03_cts]
set ckpt_dir [file join $root outputs pnr_140mhz checkpoints]
file mkdir $rpt_dir
file mkdir $ckpt_dir

puts "=================================================================="
puts "BUOC 3: CTS (CLK_2W2S, SKEW 60ps, OCV+CPPR) & POST-CTS OPT (140 MHz)"
puts "=================================================================="

# 1. Cấu hình công nghệ 45nm & đa luồng 4 CPU
setDesignMode -process 45
setMultiCpuUsage -localCpu 4

# 2. Khai báo danh sách cell đồng hồ sạch (bỏ CLKBUFX2 yếu) và mục tiêu skew/slew
set_ccopt_property buffer_cells   {CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFX12 CLKBUFX16}
set_ccopt_property inverter_cells {CLKINVX3 CLKINVX4 CLKINVX8 CLKINVX12 CLKINVX16}
set_ccopt_property target_skew      0.060
set_ccopt_property target_max_trans 0.150

# 3. Bật chế độ phân tích On-Chip Variation (OCV) và khử bi quan chung nhánh (CPPR)
setAnalysisMode -analysisType onChipVariation -cppr both

# 4. Tạo luật đi dây đôi (Double Width, Double Spacing) cho nhánh chính Clock (M3-M6)
if {[llength [get_db route_rules -if {.name == CLK_2W2S}]] == 0} {
    add_ndr -name CLK_2W2S \
        -width_multiplier   {Metal3 2 Metal4 2 Metal5 2 Metal6 2} \
        -spacing_multiplier {Metal3 2 Metal4 2 Metal5 2 Metal6 2}
    create_route_type -name clk_trunk_rule -non_default_rule CLK_2W2S \
        -top_preferred_layer Metal6 -bottom_preferred_layer Metal3
}
set_ccopt_property route_type clk_trunk_rule -net_type trunk

# 5. Sinh file đặc tả cây xung nhịp (CCOpt Spec) và chạy tổng hợp cây clock
set spec_file [file join $rpt_dir ccopt_140mhz.spec]
create_ccopt_clock_tree_spec -file $spec_file
source $spec_file
ccopt_design

# Xuất báo cáo chất lượng cây clock (Skew, Insertion Delay, số buffer/inverter)
report_ccopt_skew_groups -summary > [file join $rpt_dir ccopt_skew_groups.rpt]
report_ccopt_clock_trees -summary > [file join $rpt_dir ccopt_clock_trees.rpt]

# 6. Tối ưu hậu CTS theo thứ tự chuẩn: Dọn DRV trước -> Sửa Hold -> Kéo Setup
setOptMode -maxDensity 0.99 -setupTargetSlack 0.150 -holdTargetSlack 0.020
optDesign -postCTS -drv
optDesign -postCTS -hold
optDesign -postCTS -hold -incr
optDesign -postCTS -incr
setOptMode -setupTargetSlack 0.000 -holdTargetSlack 0.000

# 7. Kiểm tra mật độ, tắc nghẽn và Timing Post-CTS (cả Setup lẫn Hold)
checkPlace [file join $rpt_dir check_place_postcts.rpt]
reportCongestion -overflow > [file join $rpt_dir congestion_postcts.rpt]
timeDesign -postCTS -drvReports -outDir [file join $rpt_dir postcts_setup]
timeDesign -postCTS -hold       -outDir [file join $rpt_dir postcts_hold]

# 8. Lưu checkpoint sau CTS
saveDesign [file join $ckpt_dir 03_cts_140mhz.enc]

puts "=================================================================="
puts "HOAN THANH BUOC 3 (CTS). Report luu tai: $rpt_dir"
puts "=================================================================="
