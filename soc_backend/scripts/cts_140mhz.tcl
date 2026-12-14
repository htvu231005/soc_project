# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 3: CTS & Post-CTS Timing Closure (140 MHz)
# - Bản đầy đủ tái hiện đúng chuỗi lệnh thực tế từ innovus.cmd29 -> cmd30 -> cmd32
#   trên cấu hình floorPlan 0.77, đạt 0 Setup / 0 Hold / 0 DRV / 0 Overflow.
# - Chạy sau khi đã có 02_placement_140mhz.enc (bỏ comment dòng restoreDesign
#   bên dưới nếu chạy từ phiên Innovus mới tinh).
# ==============================================================================

set root     /home/s23521798/soc_project/soc_backend
set rpt_dir  [file join $root reports pnr_140mhz 03_cts]
set ckpt_dir [file join $root outputs pnr_140mhz checkpoints]
file mkdir $rpt_dir
file mkdir $ckpt_dir

# Nếu mở Innovus mới tinh, bỏ dấu # ở dòng dưới để nạp lại Placement:
# restoreDesign [file join $ckpt_dir 02_placement_140mhz.enc.dat] soc_top

puts "=================================================================="
puts "BUOC 3: CTS (CLK_2W2S, SKEW 60ps, OCV+CPPR) & POST-CTS CLOSURE"
puts "=================================================================="

# ------------------------------------------------------------------------------
# CHẶNG 0: Cấu hình công nghệ, thư viện Clock đối xứng, OCV+CPPR, NDR & ccopt_design
# ------------------------------------------------------------------------------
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

set spec_file [file join $rpt_dir ccopt_140mhz.spec]
create_ccopt_clock_tree_spec -file $spec_file
source $spec_file
ccopt_design

# ------------------------------------------------------------------------------
# CHẶNG 1: Bơm biên Setup làm đệm trước khi sửa Hold (+0.051ns -> +0.184ns)
# ------------------------------------------------------------------------------
setOptMode -reset
setOptMode -maxDensity 0.96 -setupTargetSlack 0.150 -holdTargetSlack 0.000 -fixDrc true
optDesign -postCTS -incr
timeDesign -postCTS -drvReports
saveDesign [file join $ckpt_dir 03a_setup_0184.enc]

# ------------------------------------------------------------------------------
# GHI CHÚ CHẶNG 2 (Thử nghiệm DLY*X4 đã loại bỏ - giữ để tham khảo lịch sử):
#   Khi dùng -holdFixingCells {DLY4X4 DLY3X4 ...} (03b_after_hold_dly4.enc) và
#   chèn thêm DLY4X4 hàng loạt cho GPIO, mật độ vọt lên 94.939% làm refinePlace
#   xô lệch cell lõi -> Setup sập xuống -0.074 ns. Đã rollback về 03a_setup_0184.enc
#   và chuyển sang dòng DLY*X1 gọn nhẹ ở Chặng 3 bên dưới.
# ------------------------------------------------------------------------------

# ------------------------------------------------------------------------------
# CHẶNG 3: Sửa Hold bằng DLY*X1 + ECO dọn sạch 100% lỗi phần lõi -> 03c_core_clean_0106
# ------------------------------------------------------------------------------
setOptMode -maxDensity 0.96 -setupTargetSlack 0.050 -holdTargetSlack 0.005 \
    -fixDrc true -drcMargin 0.020 \
    -fixHoldAllowResizing false -fixHoldAllowSetupTnsDegrade false \
    -holdFixingCells {DLY4X1 DLY3X1 DLY2X1 DLY1X4 DLY2X4 BUFX3 BUFX4 BUFX6 BUFX8}
optDesign -postCTS -hold
timeDesign -postCTS -drvReports

# ECO nâng nhẹ 14 driver bị max_tran + chèn BUFX3 vào 8 chân D reg2reg còn -1..-3ps
setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoChangeCell -inst u_fabric/u_gpio/g2831             -cell AOI22X1
ecoChangeCell -inst u_fabric/u_timer/g11727           -cell NAND2X1
ecoChangeCell -inst u_fabric/u_gpio/g2824             -cell AOI22X1
ecoChangeCell -inst u_fabric/u_timer/g11716           -cell NAND2X1
ecoChangeCell -inst {u_fabric/u_gpio/din_sync_reg[8]} -cell DFFQX1
ecoChangeCell -inst u_fabric/u_timer/gte_24_25_g4032  -cell OAI211X2
ecoChangeCell -inst u_fabric/u_gpio/g2832             -cell AOI22X1
ecoChangeCell -inst u_fabric/u_timer/g12425           -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g11653           -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12450           -cell NAND2X2
ecoChangeCell -inst u_fabric/u_timer/g12476           -cell NAND2X2
ecoChangeCell -inst u_fabric/u_timer/g11576           -cell NAND2X2
ecoChangeCell -inst u_fabric/u_gpio/g2822             -cell AOI22X1
ecoChangeCell -inst u_fabric/u_gpio/g2826             -cell AOI22X1

ecoAddRepeater -term {u_fabric/u_uart/tx_shift_reg[7]/D} -cell BUFX3
ecoAddRepeater -term {u_fabric/u_uart/tx_shift_reg[3]/D} -cell BUFX3
ecoAddRepeater -term {u_fabric/u_uart/tx_shift_reg[8]/D} -cell BUFX3
ecoAddRepeater -term {u_fabric/u_uart/tx_shift_reg[5]/D} -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dout_reg[1]/D}     -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dout_reg[12]/D}    -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dout_reg[3]/D}     -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dout_reg[15]/D}    -cell BUFX3
setEcoMode -batchMode false

checkPlace
timeDesign -postCTS -drvReports
timeDesign -postCTS -hold
saveDesign [file join $ckpt_dir 03c_core_clean_0106.enc]

# ------------------------------------------------------------------------------
# CHẶNG 4: Khóa lõi chống xô lệch + Hạ CLKBUFX20 -> BUFX8 + Chèn DLY cho 32 GPIO
# ------------------------------------------------------------------------------
# Khóa tạm các cell placed ở lõi (không chạm vào các buffer GPIO và 97 cell fixed gốc)
set locked_ptrs {}
foreach inst [dbGet -p top.insts.pStatus placed] {
    set iname [dbGet $inst.name]
    if {![string match "*FE_PHC*_gpio_*" $iname]} {
        lappend locked_ptrs $inst
    }
}
if {[llength $locked_ptrs] > 0} {
    dbSet $locked_ptrs.pStatus fixed
}

# Đợt 4A: Hạ 23 CLKBUFX20 -> BUFX8 lấy chỗ tại chỗ và chèn DLY4X1/DLY2X1 cho 31/32 GPIO
setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
foreach inst {
    FE_PHC661_gpio_oe_1  FE_PHC653_gpio_oe_0  FE_PHC663_gpio_oe_4  FE_PHC657_gpio_oe_3
    FE_PHC635_gpio_oe_5  FE_PHC637_gpio_oe_12 FE_PHC647_gpio_oe_11 FE_PHC641_gpio_oe_9
    FE_PHC627_gpio_oe_13 FE_PHC667_gpio_oe_10 FE_PHC659_gpio_oe_8  FE_PHC625_gpio_oe_14
    FE_PHC665_gpio_out_7 FE_PHC643_gpio_out_8 FE_PHC655_gpio_oe_6  FE_PHC649_gpio_out_3
    FE_PHC639_gpio_out_12 FE_PHC645_gpio_out_1 FE_PHC629_gpio_out_15 FE_PHC631_gpio_out_13
    FE_PHC633_gpio_out_14
} {
    ecoChangeCell -inst $inst -cell BUFX8
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY2X1
}
foreach inst {FE_PHC363_gpio_out_2 FE_PHC355_gpio_out_10 FE_PHC365_gpio_out_11} {
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY2X1
}
ecoChangeCell  -inst FE_PHC619_gpio_out_9  -cell BUFX8
ecoAddRepeater -term FE_PHC619_gpio_out_9/A -cell DLY4X1
ecoAddRepeater -term FE_PHC619_gpio_out_9/A -cell DLY4X1

foreach inst {FE_PHC651_gpio_oe_2 FE_PHC623_gpio_oe_15 FE_PHC621_gpio_out_0} {
    ecoChangeCell -inst $inst -cell BUFX8
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY2X1
}
foreach inst {FE_PHC351_gpio_out_5 FE_PHC361_gpio_out_6} {
    ecoAddRepeater -term ${inst}/A -cell DLY4X1
    ecoAddRepeater -term ${inst}/A -cell DLY2X1
}
ecoAddRepeater -term FE_PHC353_gpio_out_4/A -cell DLY2X1
setEcoMode -batchMode false

# Đợt 4B: Sửa nốt gpio_oe[7] và 3 chân dir_reg[8,0,3]/D -> Đóng kín Hold 0/3660
setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoAddRepeater -term FE_PHC341_gpio_oe_7/A            -cell DLY2X1
ecoAddRepeater -term {u_fabric/u_gpio/dir_reg[8]/D}  -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dir_reg[0]/D}  -cell BUFX3
ecoAddRepeater -term {u_fabric/u_gpio/dir_reg[3]/D}  -cell BUFX3
setEcoMode -batchMode false

# Mở khóa trả lại trạng thái placed cho các cell lõi
if {[llength $locked_ptrs] > 0} {
    dbSet $locked_ptrs.pStatus placed
}

checkPlace
timeDesign -postCTS -hold
timeDesign -postCTS -drvReports
saveDesign [file join $ckpt_dir 03d_all_timing_0_viol.enc]

# ------------------------------------------------------------------------------
# CHẶNG 5: Dọn sạch 40 max_tran (giữ nguyên 0 Hold) & Lưu bàn giao 03_cts_140mhz.enc
# ------------------------------------------------------------------------------
# Đợt 5A: Nâng 4 DLY4X1 nặng -> DLY4X4 (+ bù DLY1X4), 3 sram_wdata -> DLY3X4, và 33 driver nhẹ
setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoChangeCell  -inst FE_ECOC2242_FE_PHN644_gpio_out_1   -cell DLY4X4
ecoAddRepeater -term FE_ECOC2242_FE_PHN644_gpio_out_1/A -cell DLY1X4
ecoChangeCell  -inst FE_ECOC2252_FE_PHN632_gpio_out_14  -cell DLY4X4
ecoAddRepeater -term FE_ECOC2252_FE_PHN632_gpio_out_14/A -cell DLY1X4
ecoChangeCell  -inst FE_ECOC2237_FE_PHN648_gpio_out_3   -cell DLY4X4
ecoChangeCell  -inst FE_ECOC2236_FE_PHN648_gpio_out_3   -cell DLY4X4
ecoAddRepeater -term FE_ECOC2236_FE_PHN648_gpio_out_3/A -cell DLY1X4

ecoChangeCell -inst u_fabric/u_sram/FE_PHC534_sram_wdata_31 -cell DLY3X4
ecoChangeCell -inst u_fabric/u_sram/FE_PHC532_sram_wdata_20 -cell DLY3X4
ecoChangeCell -inst u_fabric/u_sram/FE_PHC533_sram_wdata_22 -cell DLY3X4

ecoChangeCell -inst {u_fabric/u_sram_ctrl/rmw_addr_reg[2]}  -cell DFFQX1
ecoChangeCell -inst {u_fabric/u_sram_ctrl/rmw_addr_reg[1]}  -cell DFFQX1
ecoChangeCell -inst {u_fabric/u_sram_ctrl/rmw_strb_reg[2]}  -cell DFFQX1
ecoChangeCell -inst {u_fabric/u_uart/u_txf_mem_reg[3][4]}   -cell DFFQX1
ecoChangeCell -inst {u_fabric/u_uart/u_txf_mem_reg[3][5]}   -cell DFFQX1
ecoChangeCell -inst {u_fabric/u_uart/u_txf_mem_reg[2][0]}   -cell DFFQX1
ecoChangeCell -inst u_fabric/u_timer/g12423                 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12458                 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12433                 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12428                 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12431                 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g11579                 -cell NAND2X2
ecoChangeCell -inst u_fabric/u_gpio/g2820                   -cell AOI22X1
ecoChangeCell -inst u_cpu/g64034                            -cell AOI22X2
ecoChangeCell -inst u_cpu/g64042                            -cell AOI22X2
ecoChangeCell -inst u_cpu/g64033                            -cell AOI22X2
ecoChangeCell -inst u_cpu/g64036                            -cell AOI22X2
ecoChangeCell -inst u_cpu/g64030                            -cell AOI22X2
ecoChangeCell -inst u_fabric/u_gpio/g3200                   -cell AOI22X2
ecoChangeCell -inst u_fabric/u_gpio/g3199                   -cell AOI22X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3614              -cell AO21X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3607              -cell AO21X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3602              -cell AO21X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3605              -cell AO21X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3627              -cell AO21X2
ecoChangeCell -inst u_fabric/u_sram_ctrl/g3609              -cell AO21X2
ecoChangeCell -inst {u_fabric/u_sram/rbank_reg[0]}          -cell SDFFQX2
ecoChangeCell -inst {u_fabric/u_xbar/r_own_reg[3]}          -cell DFFHQX2
ecoChangeCell -inst {u_cpu/fetch_instr_reg[29]}             -cell DFFHQX2
ecoChangeCell -inst u_fabric/u_gpio/g3207                   -cell INVX6
ecoChangeCell -inst u_fabric/u_timer/g11613                 -cell AOI222X2
ecoChangeCell -inst u_fabric/u_gpio/g3122                   -cell OAI21X1
ecoChangeCell -inst u_fabric/u_timer/g12018                 -cell XNOR2X2
setEcoMode -batchMode false

# Đợt 5B & 5C: Dọn 2 vòng cuối (1..4 ps)
setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoChangeCell -inst u_fabric/u_gpio/g2839                   -cell NOR2X4
ecoChangeCell -inst {u_fabric/u_uart/u_txf_mem_reg[3][3]}   -cell DFFQX1
setEcoMode -batchMode false

setEcoMode -reset
setEcoMode -batchMode true -refinePlace true
ecoChangeCell -inst u_fabric/u_gpio/g2860                   -cell NAND2BX2
setEcoMode -batchMode false

# ------------------------------------------------------------------------------
# Hậu kiểm PG Connectivity, xuất trọn bộ Report & Lưu checkpoint chốt 03_cts_140mhz.enc
# ------------------------------------------------------------------------------
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
verifyConnectivity -type special -net {VDD VSS}

setOptMode -reset
setEcoMode -reset
report_ccopt_skew_groups -summary > [file join $rpt_dir ccopt_skew_groups.rpt]
report_ccopt_clock_trees -summary > [file join $rpt_dir ccopt_clock_trees.rpt]
checkPlace                        [file join $rpt_dir check_place_postcts.rpt]
reportCongestion -overflow        > [file join $rpt_dir congestion_postcts.rpt]
report_power                      > [file join $rpt_dir power_postcts.rpt]
timeDesign -postCTS -drvReports   -outDir [file join $rpt_dir postcts_setup]
timeDesign -postCTS -hold         -outDir [file join $rpt_dir postcts_hold]

saveDesign [file join $ckpt_dir 03_cts_140mhz.enc]

puts "=================================================================="
puts "HOAN THANH BUOC 3 (CTS & CLOSURE). Report: $rpt_dir"
puts "=================================================================="
