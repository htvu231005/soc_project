setEcoMode -reset
setEcoMode -batchMode true -refinePlace true

# --- NHÓM A: Dọn sạch 6 nets max_tran về 0 (0) ---
ecoChangeCell -inst u_fabric/u_timer/g12450 -cell NAND2X2
ecoChangeCell -inst u_fabric/u_timer/g12458 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_timer/g12448 -cell NAND2X1
ecoChangeCell -inst u_fabric/u_gpio/g3107   -cell AOI22X2

# Tự chọn size lớn hơn có sẵn trong thư viện cho INVX3 và AND3X1
if {[llength [get_lib_cells */INVX6]] > 0} {
    ecoChangeCell -inst u_fabric/u_gpio/g3207 -cell INVX6
} elseif {[llength [get_lib_cells */INVX4]] > 0} {
    ecoChangeCell -inst u_fabric/u_gpio/g3207 -cell INVX4
}
if {[llength [get_lib_cells */AND3X2]] > 0} {
    ecoChangeCell -inst u_fabric/u_gpio/g2861 -cell AND3X2
} elseif {[llength [get_lib_cells */AND3X4]] > 0} {
    ecoChangeCell -inst u_fabric/u_gpio/g2861 -cell AND3X4
}

# --- NHÓM B: Dọn sạch 6 đường reg2reg Hold (-1 đến -3 ps; Setup đang dư ~5 ns) ---
foreach pin {
    {u_fabric/u_uart/tx_shift_reg[7]/D}
    {u_fabric/u_uart/tx_shift_reg[3]/D}
    {u_fabric/u_uart/tx_shift_reg[8]/D}
    {u_fabric/u_uart/tx_shift_reg[5]/D}
    {u_fabric/u_gpio/dout_reg[1]/D}
    {u_fabric/u_gpio/dout_reg[3]/D}
} {
    ecoAddRepeater -term $pin -cell BUFX3
}

# --- NHÓM C: Chèn Delay Cell khỏe DLY*X4 cho đúng 28 chân GPIO đang âm Hold ---
# 2 chân âm nhẹ (-0.054 đến -0.063 ns)
foreach net { {gpio_oe[7]} {gpio_out[5]} } {
    ecoAddRepeater -net $net -cell DLY2X4
}
# 26 chân âm từ -0.213 đến -0.375 ns
foreach net {
    {gpio_oe[0]}  {gpio_oe[1]}  {gpio_oe[2]}  {gpio_oe[3]}  {gpio_oe[4]}
    {gpio_oe[5]}  {gpio_oe[6]}  {gpio_oe[8]}  {gpio_oe[9]}  {gpio_oe[10]}
    {gpio_oe[11]} {gpio_oe[12]} {gpio_oe[13]} {gpio_oe[14]} {gpio_oe[15]}
    {gpio_out[0]} {gpio_out[1]} {gpio_out[2]} {gpio_out[3]} {gpio_out[7]}
    {gpio_out[8]} {gpio_out[9]} {gpio_out[12]} {gpio_out[13]} {gpio_out[14]} {gpio_out[15]}
} {
    ecoAddRepeater -net $net -cell DLY4X4
}

setEcoMode -batchMode false

# --- KIỂM TRA LẠI PLACEMENT, DRV, SETUP VÀ HOLD ---
checkPlace
timeDesign -postCTS -drvReports
timeDesign -postCTS -hold
