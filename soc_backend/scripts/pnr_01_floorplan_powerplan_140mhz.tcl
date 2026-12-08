# ==============================================================================
# Innovus 21.19 Legacy UI — Bước 1: Import + Floorplan + Powerplan (140 MHz)
# - Mật độ khởi tạo Floorplan: 0.67 (tương đương ~75% Core Utilization sau khi trừ Halo 8 um), bật 4 CPU (-localCpu 4).
# - Giữ nguyên kiến trúc 4 SRAM macro ở 4 góc + 53 chân IO + lưới nguồn M7/M8.
# - Tự động xuất báo cáo kiểm tra và lưu checkpoint sang thư mục 140 MHz.
# Cách chạy trong <soc_backend>/work_pnr_140mhz:
#   innovus
#   source ../scripts/pnr_01_floorplan_powerplan_140mhz.tcl
# ==============================================================================

set root /home/s23521798/soc_project/soc_backend
set pdk  /home/s23521798/PDK_GPDK45

# 1. Tự động tìm thư mục kết quả Synthesis 140 MHz mới nhất đã qua LEC
set syn_dirs [lsort -dictionary [glob -nocomplain -directory [file join $root outputs synthesis] -type d soc_top_140mhz_cg_keep_blocks_*]]
if {[llength $syn_dirs] == 0} {
    error "No soc_top_140mhz_cg_keep_blocks_* found under [file join $root outputs synthesis]"
}
set syn_dir [lindex $syn_dirs end]
puts "=== Using 140 MHz synthesis output: $syn_dir ==="

# Kiểm tra file LEF đã sửa lỗi chiều rộng chân BUFX2
set local_macro_lef [file join $root inputs lef gsclib045_macro_local.lef]
if {![file isfile $local_macro_lef]} {
    error "Missing local BUFX2-fixed LEF: $local_macro_lef"
}

# Tạo thư mục lưu report và checkpoint cho bước Floorplan + Powerplan 140 MHz
set rpt_dir  [file join $root reports pnr_140mhz 01_floorplan_powerplan]
set ckpt_dir [file join $root outputs pnr_140mhz checkpoints]
file mkdir $rpt_dir
file mkdir $ckpt_dir

# 2. Nạp thiết kế (Netlist, LEF, MMMC 140 MHz, lưới nguồn VDD/VSS)
set init_top_cell  soc_top
set init_verilog   [file join $syn_dir soc_top_140mhz_cg_keep_blocks.v]
set init_lef_file  [list \
    [file join $pdk lef gsclib045_tech.lef] \
    $local_macro_lef \
    [file join $pdk lef sram_2k_macro.lef]]
set init_mmmc_file [file join $root scripts soc_top_140mhz.view]
set init_pwr_net   VDD
set init_gnd_net   VSS

init_design

# Cấu hình công nghệ 45nm và chạy đa luồng 4 CPU cho các bước tối ưu/định tuyến
setDesignMode -process 45
setMultiCpuUsage -localCpu 4

# 3. Khởi tạo Floorplan với tỷ lệ vuông 1.0, mật độ 67% (0.67), lề Die-to-Core 15 um mỗi cạnh
floorPlan -site CoreSite -coreMarginsBy die -r 1.0 0.67 15 15 15 15

# Lấy tọa độ khung Die và khung Core để tính vị trí đặt macro, chân IO và lưới nguồn
lassign [lindex [dbGet top.fPlan.box] 0]     dx0 dy0 dx1 dy1
lassign [lindex [dbGet top.fPlan.coreBox] 0] cx0 cy0 cx1 cy1
set cw [expr {$cx1 - $cx0}]
set ch [expr {$cy1 - $cy0}]
puts "Die:  $dx0 $dy0 $dx1 $dy1"
puts "Core: $cx0 $cy0 $cx1 $cy1 (W=$cw, H=$ch)"

# 4. Đặt 4 bank SRAM macro đối xứng ở 4 góc vùng Core (các chân Q quay vào tâm chip)
set sram_w 80.0
set sram_h 100.0
set x_left  [expr {round(($cx0 + 8.0) / 0.2) * 0.2}]
set x_right [expr {round(($cx1 - 8.0 - $sram_w) / 0.2) * 0.2}]
set y_bot   [expr {$cy0 + 5 * 1.71}]
set y_top   [expr {$cy1 - 5 * 1.71 - $sram_h}]

placeInstance {u_fabric/u_sram/g_bank[0].u_macro} $x_left  $y_bot MY
placeInstance {u_fabric/u_sram/g_bank[1].u_macro} $x_left  $y_top R180
placeInstance {u_fabric/u_sram/g_bank[2].u_macro} $x_right $y_bot R0
placeInstance {u_fabric/u_sram/g_bank[3].u_macro} $x_right $y_top MX

# Cố định vị trí các macro và tạo vòng đệm Halo 8 um xung quanh để tránh nghẽn dây
setInstancePlacementStatus -allHardMacros -status fixed
addHaloToBlock 8 8 8 8 -snapToSite -allMacro

# 5. Gán cố định toàn bộ 53 chân tín hiệu IO dọc theo các khe hở giữa 4 macro
set mid_x [expr {($dx0 + $dx1) / 2.0}]
set mid_y [expr {($dy0 + $dy1) / 2.0}]

setPinAssignMode -pinEditInBatch true
# Cạnh TRÁI (Metal3): xung nhịp clk và tín hiệu reset rst_n
editPin -pin clk -side LEFT -layer Metal3 \
    -assign [list $dx0 [expr {$mid_y - 5.0}]] -snap TRACK \
    -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1
editPin -pin rst_n -side LEFT -layer Metal3 \
    -assign [list $dx0 [expr {$mid_y + 15.0}]] -snap TRACK \
    -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1

# Cạnh DƯỚI (Metal2): 48 chân bus GPIO (gpio_in, gpio_out, gpio_oe mỗi bus 16 bit)
set gpio_x0 [expr {$mid_x - 47.0}]
set gpio_idx 0
foreach bus_name {gpio_in gpio_out gpio_oe} {
    for {set bit 0} {$bit < 16} {incr bit} {
        set n [format {%s[%d]} $bus_name $bit]
        set x [expr {$gpio_x0 + 2.0 * $gpio_idx}]
        editPin -pin $n -side BOTTOM -layer Metal2 \
            -assign [list $x $dy0] -snap TRACK \
            -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1
        incr gpio_idx
    }
}

# Cạnh PHẢI (Metal3): cặp giao tiếp UART (uart_rx, uart_tx)
editPin -pin uart_rx -side RIGHT -layer Metal3 \
    -assign [list $dx1 [expr {$mid_y - 10.0}]] -snap TRACK \
    -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1
editPin -pin uart_tx -side RIGHT -layer Metal3 \
    -assign [list $dx1 [expr {$mid_y + 5.0}]] -snap TRACK \
    -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1

# Cạnh TRÊN (Metal2): tín hiệu báo dừng cpu_halt
editPin -pin cpu_halt -side TOP -layer Metal2 \
    -assign [list $mid_x $dy1] -snap TRACK \
    -pinWidth 0.08 -pinDepth 0.50 -fixedPin 1
setPinAssignMode -pinEditInBatch false

# 6. Quy hoạch lưới nguồn PDN (Vòng Ring M7/M8 + Stripes căn giữa + Nối dây nguồn sroute)
clearGlobalNets
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *

# Tạo vòng Core Ring quanh vùng Core (Metal7 nằm ngang, Metal8 nằm dọc)
addRing -nets {VDD VSS} -type core_rings -follow core \
    -layer {top Metal7 bottom Metal7 left Metal8 right Metal8} \
    -width 2.0 -spacing 1.0 -offset 1.5 -center 0

# Cho phép xếp chồng via giữa Metal7 và Metal8 khi tạo stripes
setAddStripeMode -stacked_via_bottom_layer Metal7 \
                 -stacked_via_top_layer Metal8

# Tính toán khoảng lề tự động để các cặp Stripe nguồn phân bố đối xứng giữa vùng Core
set pitch  30.0
set pair_w 4.0
set nx [expr {int(($cw - 20.0 - $pair_w) / $pitch) + 1}]
set off_x [expr {($cw - (($nx - 1) * $pitch + $pair_w)) / 2.0}]
set ny [expr {int(($ch - 20.0 - $pair_w) / $pitch) + 1}]
set off_y [expr {($ch - (($ny - 1) * $pitch + $pair_w)) / 2.0}]
puts "Centered Stripes -> Vertical: $nx pairs (offset=$off_x), Horizontal: $ny pairs (offset=$off_y)"

# Kẻ các cặp Stripe dọc trên Metal8
addStripe -nets {VDD VSS} -layer Metal8 -direction vertical \
    -width 1.5 -spacing 1.0 -set_to_set_distance $pitch \
    -start_from left -start_offset $off_x -stop_offset 10.0 \
    -snap_wire_center_to_grid Grid

# Kẻ các cặp Stripe ngang trên Metal7
addStripe -nets {VDD VSS} -layer Metal7 -direction horizontal \
    -width 1.5 -spacing 1.0 -set_to_set_distance $pitch \
    -start_from bottom -start_offset $off_y -stop_offset 10.0 \
    -snap_wire_center_to_grid Grid

# Nối đường ray nguồn (Follow Pins) cho hàng standard cell từ Metal1 lên lưới Metal8
sroute -connect {corePin} -nets {VDD VSS} \
    -corePinTarget {firstAfterRowEnd} \
    -layerChangeRange {Metal1 Metal8} \
    -crossoverViaLayerRange {Metal1 Metal8} \
    -targetViaLayerRange {Metal1 Metal8} \
    -allowLayerChange 1

# Nối chân nguồn cho 4 khối SRAM macro lên lưới Metal4..Metal8
sroute -connect {blockPin} -nets {VDD VSS} \
    -blockPin useLef -blockPinTarget {nearestTarget} \
    -layerChangeRange {Metal4 Metal8} \
    -crossoverViaLayerRange {Metal4 Metal8} \
    -targetViaLayerRange {Metal4 Metal8} \
    -allowLayerChange 1 -allowJogging 1

# 7. Kiểm tra chất lượng Floorplan & Powerplan, xuất báo cáo và lưu checkpoint
puts "=================================================================="
puts "STEP 1 DONE: FLOORPLAN (0.67) + POWERPLAN 140 MHz VERIFICATION"
puts "=================================================================="
checkFPlan -reportUtil -outFile [file join $rpt_dir check_fplan.rpt]
checkPinAssignment -outFile [file join $rpt_dir check_pin_assignment.rpt]
verify_drc -check_only special -report [file join $rpt_dir verify_drc_special.rpt]
verifyConnectivity -type special -net {VDD VSS} -report [file join $rpt_dir verify_connectivity_special.rpt]

saveDesign [file join $ckpt_dir 01_floorplan_powerplan_140mhz.enc]

puts "Saved reports to: $rpt_dir"
puts "Saved checkpoint to: [file join $ckpt_dir 01_floorplan_powerplan_140mhz.enc]"
puts "If DRC=0 and Connectivity=0, proceed in the SAME Innovus session with:"
puts "  source ../scripts/pnr_02_place_cts_route_140mhz.tcl"
