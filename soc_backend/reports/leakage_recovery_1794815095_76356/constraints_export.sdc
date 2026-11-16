# ####################################################################

#  Created by Genus(TM) Synthesis Solution 21.10-p002_1 on Mon Nov 16 14:45:00 +07 2026

# ####################################################################

set sdc_version 2.0

set_units -capacitance 1000fF
set_units -time 1000ps

# Set the current design
current_design soc_top

create_clock -name "clk" -period 10.0 -waveform {0.0 5.0} [get_ports clk]
set_clock_transition 0.1 [get_clocks clk]
set_load -pin_load 0.05 [get_ports uart_tx]
set_load -pin_load 0.05 [get_ports {gpio_out[15]}]
set_load -pin_load 0.05 [get_ports {gpio_out[14]}]
set_load -pin_load 0.05 [get_ports {gpio_out[13]}]
set_load -pin_load 0.05 [get_ports {gpio_out[12]}]
set_load -pin_load 0.05 [get_ports {gpio_out[11]}]
set_load -pin_load 0.05 [get_ports {gpio_out[10]}]
set_load -pin_load 0.05 [get_ports {gpio_out[9]}]
set_load -pin_load 0.05 [get_ports {gpio_out[8]}]
set_load -pin_load 0.05 [get_ports {gpio_out[7]}]
set_load -pin_load 0.05 [get_ports {gpio_out[6]}]
set_load -pin_load 0.05 [get_ports {gpio_out[5]}]
set_load -pin_load 0.05 [get_ports {gpio_out[4]}]
set_load -pin_load 0.05 [get_ports {gpio_out[3]}]
set_load -pin_load 0.05 [get_ports {gpio_out[2]}]
set_load -pin_load 0.05 [get_ports {gpio_out[1]}]
set_load -pin_load 0.05 [get_ports {gpio_out[0]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[15]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[14]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[13]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[12]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[11]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[10]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[9]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[8]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[7]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[6]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[5]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[4]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[3]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[2]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[1]}]
set_load -pin_load 0.05 [get_ports {gpio_oe[0]}]
set_load -pin_load 0.05 [get_ports cpu_halt]
set_false_path -from [get_ports uart_rx] -to [get_pins u_fabric_u_uart_rx_meta_reg/D]
set_false_path -from [list \
  [get_ports {gpio_in[15]}]  \
  [get_ports {gpio_in[14]}]  \
  [get_ports {gpio_in[13]}]  \
  [get_ports {gpio_in[12]}]  \
  [get_ports {gpio_in[11]}]  \
  [get_ports {gpio_in[10]}]  \
  [get_ports {gpio_in[9]}]  \
  [get_ports {gpio_in[8]}]  \
  [get_ports {gpio_in[7]}]  \
  [get_ports {gpio_in[6]}]  \
  [get_ports {gpio_in[5]}]  \
  [get_ports {gpio_in[4]}]  \
  [get_ports {gpio_in[3]}]  \
  [get_ports {gpio_in[2]}]  \
  [get_ports {gpio_in[1]}]  \
  [get_ports {gpio_in[0]}] ] -to [list \
  [get_pins {u_fabric_u_gpio_din_meta_reg[0]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[1]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[2]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[3]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[4]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[5]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[6]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[7]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[8]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[9]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[10]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[11]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[12]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[13]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[14]/D}]  \
  [get_pins {u_fabric_u_gpio_din_meta_reg[15]/D}] ]
set_false_path -from [get_ports rst_n] -to [list \
  [get_pins {u_fabric_u_rst_sync_reg[1]/RN}]  \
  [get_pins {u_fabric_u_rst_sync_reg[0]/RN}] ]
group_path -weight 1.000000 -name cg_enable_group_clk -through [list \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/RC_CGIC_INST/E}]  \
  [get_pins RC_CG_HIER_INST0/enable]  \
  [get_pins RC_CG_HIER_INST0/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST1/enable]  \
  [get_pins RC_CG_HIER_INST1/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST2/enable]  \
  [get_pins RC_CG_HIER_INST2/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST3/enable]  \
  [get_pins RC_CG_HIER_INST3/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST4/enable]  \
  [get_pins RC_CG_HIER_INST4/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST5/enable]  \
  [get_pins RC_CG_HIER_INST5/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST6/enable]  \
  [get_pins RC_CG_HIER_INST6/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST7/enable]  \
  [get_pins RC_CG_HIER_INST7/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST8/enable]  \
  [get_pins RC_CG_HIER_INST8/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST9/enable]  \
  [get_pins RC_CG_HIER_INST9/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST10/enable]  \
  [get_pins RC_CG_HIER_INST10/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST11/enable]  \
  [get_pins RC_CG_HIER_INST11/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST12/enable]  \
  [get_pins RC_CG_HIER_INST12/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST13/enable]  \
  [get_pins RC_CG_HIER_INST13/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST14/enable]  \
  [get_pins RC_CG_HIER_INST14/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST15/enable]  \
  [get_pins RC_CG_HIER_INST15/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST16/enable]  \
  [get_pins RC_CG_HIER_INST16/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST17/enable]  \
  [get_pins RC_CG_HIER_INST17/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST18/enable]  \
  [get_pins RC_CG_HIER_INST18/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST19/enable]  \
  [get_pins RC_CG_HIER_INST19/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST20/enable]  \
  [get_pins RC_CG_HIER_INST20/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST21/enable]  \
  [get_pins RC_CG_HIER_INST21/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST22/enable]  \
  [get_pins RC_CG_HIER_INST22/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST23/enable]  \
  [get_pins RC_CG_HIER_INST23/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST24/enable]  \
  [get_pins RC_CG_HIER_INST24/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST25/enable]  \
  [get_pins RC_CG_HIER_INST25/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST26/enable]  \
  [get_pins RC_CG_HIER_INST26/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST27/enable]  \
  [get_pins RC_CG_HIER_INST27/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST28/enable]  \
  [get_pins RC_CG_HIER_INST28/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST29/enable]  \
  [get_pins RC_CG_HIER_INST29/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST30/enable]  \
  [get_pins RC_CG_HIER_INST30/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST31/enable]  \
  [get_pins RC_CG_HIER_INST31/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST32/enable]  \
  [get_pins RC_CG_HIER_INST32/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST33/enable]  \
  [get_pins RC_CG_HIER_INST33/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST34/enable]  \
  [get_pins RC_CG_HIER_INST34/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST35/enable]  \
  [get_pins RC_CG_HIER_INST35/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST36/enable]  \
  [get_pins RC_CG_HIER_INST36/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST37/enable]  \
  [get_pins RC_CG_HIER_INST37/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST38/enable]  \
  [get_pins RC_CG_HIER_INST38/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST39/enable]  \
  [get_pins RC_CG_HIER_INST39/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST40/enable]  \
  [get_pins RC_CG_HIER_INST40/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST41/enable]  \
  [get_pins RC_CG_HIER_INST41/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST42/enable]  \
  [get_pins RC_CG_HIER_INST42/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST43/enable]  \
  [get_pins RC_CG_HIER_INST43/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST44/enable]  \
  [get_pins RC_CG_HIER_INST44/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST45/enable]  \
  [get_pins RC_CG_HIER_INST45/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST46/enable]  \
  [get_pins RC_CG_HIER_INST46/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST47/enable]  \
  [get_pins RC_CG_HIER_INST47/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST48/enable]  \
  [get_pins RC_CG_HIER_INST48/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST49/enable]  \
  [get_pins RC_CG_HIER_INST49/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST50/enable]  \
  [get_pins RC_CG_HIER_INST50/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST51/enable]  \
  [get_pins RC_CG_HIER_INST51/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST52/enable]  \
  [get_pins RC_CG_HIER_INST52/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST53/enable]  \
  [get_pins RC_CG_HIER_INST53/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST54/enable]  \
  [get_pins RC_CG_HIER_INST54/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST55/enable]  \
  [get_pins RC_CG_HIER_INST55/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST56/enable]  \
  [get_pins RC_CG_HIER_INST56/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST57/enable]  \
  [get_pins RC_CG_HIER_INST57/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST58/enable]  \
  [get_pins RC_CG_HIER_INST58/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST59/enable]  \
  [get_pins RC_CG_HIER_INST59/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST60/enable]  \
  [get_pins RC_CG_HIER_INST60/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST61/enable]  \
  [get_pins RC_CG_HIER_INST61/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST62/enable]  \
  [get_pins RC_CG_HIER_INST62/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST63/enable]  \
  [get_pins RC_CG_HIER_INST63/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST64/enable]  \
  [get_pins RC_CG_HIER_INST64/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST65/enable]  \
  [get_pins RC_CG_HIER_INST65/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST66/enable]  \
  [get_pins RC_CG_HIER_INST66/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST67/enable]  \
  [get_pins RC_CG_HIER_INST67/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST68/enable]  \
  [get_pins RC_CG_HIER_INST68/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST69/enable]  \
  [get_pins RC_CG_HIER_INST69/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST70/enable]  \
  [get_pins RC_CG_HIER_INST70/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST71/enable]  \
  [get_pins RC_CG_HIER_INST71/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST72/enable]  \
  [get_pins RC_CG_HIER_INST72/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST73/enable]  \
  [get_pins RC_CG_HIER_INST73/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST74/enable]  \
  [get_pins RC_CG_HIER_INST74/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST75/enable]  \
  [get_pins RC_CG_HIER_INST75/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST76/enable]  \
  [get_pins RC_CG_HIER_INST76/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST77/enable]  \
  [get_pins RC_CG_HIER_INST77/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST78/enable]  \
  [get_pins RC_CG_HIER_INST78/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST79/enable]  \
  [get_pins RC_CG_HIER_INST79/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST80/enable]  \
  [get_pins RC_CG_HIER_INST80/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST82/enable]  \
  [get_pins RC_CG_HIER_INST82/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST83/enable]  \
  [get_pins RC_CG_HIER_INST83/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST84/enable]  \
  [get_pins RC_CG_HIER_INST84/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST85/enable]  \
  [get_pins RC_CG_HIER_INST85/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST0/enable]  \
  [get_pins RC_CG_HIER_INST0/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST1/enable]  \
  [get_pins RC_CG_HIER_INST1/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST2/enable]  \
  [get_pins RC_CG_HIER_INST2/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST3/enable]  \
  [get_pins RC_CG_HIER_INST3/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST4/enable]  \
  [get_pins RC_CG_HIER_INST4/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST5/enable]  \
  [get_pins RC_CG_HIER_INST5/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST6/enable]  \
  [get_pins RC_CG_HIER_INST6/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST7/enable]  \
  [get_pins RC_CG_HIER_INST7/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST8/enable]  \
  [get_pins RC_CG_HIER_INST8/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST9/enable]  \
  [get_pins RC_CG_HIER_INST9/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST10/enable]  \
  [get_pins RC_CG_HIER_INST10/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST11/enable]  \
  [get_pins RC_CG_HIER_INST11/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST12/enable]  \
  [get_pins RC_CG_HIER_INST12/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST13/enable]  \
  [get_pins RC_CG_HIER_INST13/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST14/enable]  \
  [get_pins RC_CG_HIER_INST14/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST15/enable]  \
  [get_pins RC_CG_HIER_INST15/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST16/enable]  \
  [get_pins RC_CG_HIER_INST16/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST17/enable]  \
  [get_pins RC_CG_HIER_INST17/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST18/enable]  \
  [get_pins RC_CG_HIER_INST18/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST19/enable]  \
  [get_pins RC_CG_HIER_INST19/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST20/enable]  \
  [get_pins RC_CG_HIER_INST20/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST21/enable]  \
  [get_pins RC_CG_HIER_INST21/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST22/enable]  \
  [get_pins RC_CG_HIER_INST22/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST23/enable]  \
  [get_pins RC_CG_HIER_INST23/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST24/enable]  \
  [get_pins RC_CG_HIER_INST24/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST25/enable]  \
  [get_pins RC_CG_HIER_INST25/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST26/enable]  \
  [get_pins RC_CG_HIER_INST26/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST27/enable]  \
  [get_pins RC_CG_HIER_INST27/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST28/enable]  \
  [get_pins RC_CG_HIER_INST28/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST29/enable]  \
  [get_pins RC_CG_HIER_INST29/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST30/enable]  \
  [get_pins RC_CG_HIER_INST30/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST31/enable]  \
  [get_pins RC_CG_HIER_INST31/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST32/enable]  \
  [get_pins RC_CG_HIER_INST32/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST33/enable]  \
  [get_pins RC_CG_HIER_INST33/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST34/enable]  \
  [get_pins RC_CG_HIER_INST34/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST35/enable]  \
  [get_pins RC_CG_HIER_INST35/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST36/enable]  \
  [get_pins RC_CG_HIER_INST36/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST37/enable]  \
  [get_pins RC_CG_HIER_INST37/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST38/enable]  \
  [get_pins RC_CG_HIER_INST38/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST39/enable]  \
  [get_pins RC_CG_HIER_INST39/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST40/enable]  \
  [get_pins RC_CG_HIER_INST40/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST41/enable]  \
  [get_pins RC_CG_HIER_INST41/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST42/enable]  \
  [get_pins RC_CG_HIER_INST42/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST43/enable]  \
  [get_pins RC_CG_HIER_INST43/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST44/enable]  \
  [get_pins RC_CG_HIER_INST44/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST45/enable]  \
  [get_pins RC_CG_HIER_INST45/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST46/enable]  \
  [get_pins RC_CG_HIER_INST46/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST47/enable]  \
  [get_pins RC_CG_HIER_INST47/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST48/enable]  \
  [get_pins RC_CG_HIER_INST48/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST49/enable]  \
  [get_pins RC_CG_HIER_INST49/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST50/enable]  \
  [get_pins RC_CG_HIER_INST50/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST51/enable]  \
  [get_pins RC_CG_HIER_INST51/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST52/enable]  \
  [get_pins RC_CG_HIER_INST52/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST53/enable]  \
  [get_pins RC_CG_HIER_INST53/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST54/enable]  \
  [get_pins RC_CG_HIER_INST54/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST55/enable]  \
  [get_pins RC_CG_HIER_INST55/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST56/enable]  \
  [get_pins RC_CG_HIER_INST56/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST57/enable]  \
  [get_pins RC_CG_HIER_INST57/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST58/enable]  \
  [get_pins RC_CG_HIER_INST58/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST59/enable]  \
  [get_pins RC_CG_HIER_INST59/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST60/enable]  \
  [get_pins RC_CG_HIER_INST60/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST61/enable]  \
  [get_pins RC_CG_HIER_INST61/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST62/enable]  \
  [get_pins RC_CG_HIER_INST62/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST63/enable]  \
  [get_pins RC_CG_HIER_INST63/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST64/enable]  \
  [get_pins RC_CG_HIER_INST64/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST65/enable]  \
  [get_pins RC_CG_HIER_INST65/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST66/enable]  \
  [get_pins RC_CG_HIER_INST66/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST67/enable]  \
  [get_pins RC_CG_HIER_INST67/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST68/enable]  \
  [get_pins RC_CG_HIER_INST68/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST69/enable]  \
  [get_pins RC_CG_HIER_INST69/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST70/enable]  \
  [get_pins RC_CG_HIER_INST70/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST71/enable]  \
  [get_pins RC_CG_HIER_INST71/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST72/enable]  \
  [get_pins RC_CG_HIER_INST72/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST73/enable]  \
  [get_pins RC_CG_HIER_INST73/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST74/enable]  \
  [get_pins RC_CG_HIER_INST74/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST75/enable]  \
  [get_pins RC_CG_HIER_INST75/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST76/enable]  \
  [get_pins RC_CG_HIER_INST76/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST77/enable]  \
  [get_pins RC_CG_HIER_INST77/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST78/enable]  \
  [get_pins RC_CG_HIER_INST78/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST79/enable]  \
  [get_pins RC_CG_HIER_INST79/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST80/enable]  \
  [get_pins RC_CG_HIER_INST80/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST82/enable]  \
  [get_pins RC_CG_HIER_INST82/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST83/enable]  \
  [get_pins RC_CG_HIER_INST83/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST84/enable]  \
  [get_pins RC_CG_HIER_INST84/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST85/enable]  \
  [get_pins RC_CG_HIER_INST85/RC_CGIC_INST/E]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/RC_CGIC_INST/E}]  \
  [get_pins RC_CG_HIER_INST0/enable]  \
  [get_pins RC_CG_HIER_INST0/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST1/enable]  \
  [get_pins RC_CG_HIER_INST1/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST2/enable]  \
  [get_pins RC_CG_HIER_INST2/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST3/enable]  \
  [get_pins RC_CG_HIER_INST3/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST4/enable]  \
  [get_pins RC_CG_HIER_INST4/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST5/enable]  \
  [get_pins RC_CG_HIER_INST5/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST6/enable]  \
  [get_pins RC_CG_HIER_INST6/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST7/enable]  \
  [get_pins RC_CG_HIER_INST7/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST8/enable]  \
  [get_pins RC_CG_HIER_INST8/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST9/enable]  \
  [get_pins RC_CG_HIER_INST9/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST10/enable]  \
  [get_pins RC_CG_HIER_INST10/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST11/enable]  \
  [get_pins RC_CG_HIER_INST11/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST12/enable]  \
  [get_pins RC_CG_HIER_INST12/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST13/enable]  \
  [get_pins RC_CG_HIER_INST13/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST14/enable]  \
  [get_pins RC_CG_HIER_INST14/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST15/enable]  \
  [get_pins RC_CG_HIER_INST15/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST16/enable]  \
  [get_pins RC_CG_HIER_INST16/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST17/enable]  \
  [get_pins RC_CG_HIER_INST17/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST18/enable]  \
  [get_pins RC_CG_HIER_INST18/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST19/enable]  \
  [get_pins RC_CG_HIER_INST19/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST20/enable]  \
  [get_pins RC_CG_HIER_INST20/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST21/enable]  \
  [get_pins RC_CG_HIER_INST21/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST22/enable]  \
  [get_pins RC_CG_HIER_INST22/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST23/enable]  \
  [get_pins RC_CG_HIER_INST23/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST24/enable]  \
  [get_pins RC_CG_HIER_INST24/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST25/enable]  \
  [get_pins RC_CG_HIER_INST25/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST26/enable]  \
  [get_pins RC_CG_HIER_INST26/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST27/enable]  \
  [get_pins RC_CG_HIER_INST27/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST28/enable]  \
  [get_pins RC_CG_HIER_INST28/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST29/enable]  \
  [get_pins RC_CG_HIER_INST29/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST30/enable]  \
  [get_pins RC_CG_HIER_INST30/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST31/enable]  \
  [get_pins RC_CG_HIER_INST31/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST32/enable]  \
  [get_pins RC_CG_HIER_INST32/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST33/enable]  \
  [get_pins RC_CG_HIER_INST33/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST34/enable]  \
  [get_pins RC_CG_HIER_INST34/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST35/enable]  \
  [get_pins RC_CG_HIER_INST35/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST36/enable]  \
  [get_pins RC_CG_HIER_INST36/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST37/enable]  \
  [get_pins RC_CG_HIER_INST37/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST38/enable]  \
  [get_pins RC_CG_HIER_INST38/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST39/enable]  \
  [get_pins RC_CG_HIER_INST39/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST40/enable]  \
  [get_pins RC_CG_HIER_INST40/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST41/enable]  \
  [get_pins RC_CG_HIER_INST41/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST42/enable]  \
  [get_pins RC_CG_HIER_INST42/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST43/enable]  \
  [get_pins RC_CG_HIER_INST43/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST44/enable]  \
  [get_pins RC_CG_HIER_INST44/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST45/enable]  \
  [get_pins RC_CG_HIER_INST45/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST46/enable]  \
  [get_pins RC_CG_HIER_INST46/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST47/enable]  \
  [get_pins RC_CG_HIER_INST47/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST48/enable]  \
  [get_pins RC_CG_HIER_INST48/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST49/enable]  \
  [get_pins RC_CG_HIER_INST49/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST50/enable]  \
  [get_pins RC_CG_HIER_INST50/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST51/enable]  \
  [get_pins RC_CG_HIER_INST51/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST52/enable]  \
  [get_pins RC_CG_HIER_INST52/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST53/enable]  \
  [get_pins RC_CG_HIER_INST53/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST54/enable]  \
  [get_pins RC_CG_HIER_INST54/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST55/enable]  \
  [get_pins RC_CG_HIER_INST55/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST56/enable]  \
  [get_pins RC_CG_HIER_INST56/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST57/enable]  \
  [get_pins RC_CG_HIER_INST57/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST58/enable]  \
  [get_pins RC_CG_HIER_INST58/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST59/enable]  \
  [get_pins RC_CG_HIER_INST59/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST60/enable]  \
  [get_pins RC_CG_HIER_INST60/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST61/enable]  \
  [get_pins RC_CG_HIER_INST61/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST62/enable]  \
  [get_pins RC_CG_HIER_INST62/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST63/enable]  \
  [get_pins RC_CG_HIER_INST63/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST64/enable]  \
  [get_pins RC_CG_HIER_INST64/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST65/enable]  \
  [get_pins RC_CG_HIER_INST65/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST66/enable]  \
  [get_pins RC_CG_HIER_INST66/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST67/enable]  \
  [get_pins RC_CG_HIER_INST67/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST68/enable]  \
  [get_pins RC_CG_HIER_INST68/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST69/enable]  \
  [get_pins RC_CG_HIER_INST69/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST70/enable]  \
  [get_pins RC_CG_HIER_INST70/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST71/enable]  \
  [get_pins RC_CG_HIER_INST71/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST72/enable]  \
  [get_pins RC_CG_HIER_INST72/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST73/enable]  \
  [get_pins RC_CG_HIER_INST73/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST74/enable]  \
  [get_pins RC_CG_HIER_INST74/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST75/enable]  \
  [get_pins RC_CG_HIER_INST75/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST76/enable]  \
  [get_pins RC_CG_HIER_INST76/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST77/enable]  \
  [get_pins RC_CG_HIER_INST77/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST78/enable]  \
  [get_pins RC_CG_HIER_INST78/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST79/enable]  \
  [get_pins RC_CG_HIER_INST79/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST80/enable]  \
  [get_pins RC_CG_HIER_INST80/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST82/enable]  \
  [get_pins RC_CG_HIER_INST82/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST83/enable]  \
  [get_pins RC_CG_HIER_INST83/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST84/enable]  \
  [get_pins RC_CG_HIER_INST84/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST85/enable]  \
  [get_pins RC_CG_HIER_INST85/RC_CGIC_INST/E]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/RC_CGIC_INST/E}]  \
  [get_pins RC_CG_DECLONE_HIER_INST/RC_CGIC_INST/E]  \
  [get_pins RC_CG_DECLONE_HIER_INST/RC_CGIC_INST/E]  \
  [get_pins RC_CG_DECLONE_HIER_INST/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST0/enable]  \
  [get_pins RC_CG_HIER_INST0/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST1/enable]  \
  [get_pins RC_CG_HIER_INST1/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST2/enable]  \
  [get_pins RC_CG_HIER_INST2/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST3/enable]  \
  [get_pins RC_CG_HIER_INST3/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST4/enable]  \
  [get_pins RC_CG_HIER_INST4/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST5/enable]  \
  [get_pins RC_CG_HIER_INST5/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST6/enable]  \
  [get_pins RC_CG_HIER_INST6/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST7/enable]  \
  [get_pins RC_CG_HIER_INST7/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST8/enable]  \
  [get_pins RC_CG_HIER_INST8/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST9/enable]  \
  [get_pins RC_CG_HIER_INST9/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST10/enable]  \
  [get_pins RC_CG_HIER_INST10/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST11/enable]  \
  [get_pins RC_CG_HIER_INST11/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST12/enable]  \
  [get_pins RC_CG_HIER_INST12/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST13/enable]  \
  [get_pins RC_CG_HIER_INST13/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST14/enable]  \
  [get_pins RC_CG_HIER_INST14/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST15/enable]  \
  [get_pins RC_CG_HIER_INST15/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST16/enable]  \
  [get_pins RC_CG_HIER_INST16/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST17/enable]  \
  [get_pins RC_CG_HIER_INST17/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST18/enable]  \
  [get_pins RC_CG_HIER_INST18/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST19/enable]  \
  [get_pins RC_CG_HIER_INST19/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST20/enable]  \
  [get_pins RC_CG_HIER_INST20/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST21/enable]  \
  [get_pins RC_CG_HIER_INST21/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST22/enable]  \
  [get_pins RC_CG_HIER_INST22/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST23/enable]  \
  [get_pins RC_CG_HIER_INST23/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST24/enable]  \
  [get_pins RC_CG_HIER_INST24/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST25/enable]  \
  [get_pins RC_CG_HIER_INST25/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST26/enable]  \
  [get_pins RC_CG_HIER_INST26/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST27/enable]  \
  [get_pins RC_CG_HIER_INST27/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST28/enable]  \
  [get_pins RC_CG_HIER_INST28/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST29/enable]  \
  [get_pins RC_CG_HIER_INST29/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST30/enable]  \
  [get_pins RC_CG_HIER_INST30/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST31/enable]  \
  [get_pins RC_CG_HIER_INST31/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST32/enable]  \
  [get_pins RC_CG_HIER_INST32/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST33/enable]  \
  [get_pins RC_CG_HIER_INST33/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST34/enable]  \
  [get_pins RC_CG_HIER_INST34/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST35/enable]  \
  [get_pins RC_CG_HIER_INST35/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST36/enable]  \
  [get_pins RC_CG_HIER_INST36/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST37/enable]  \
  [get_pins RC_CG_HIER_INST37/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST38/enable]  \
  [get_pins RC_CG_HIER_INST38/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST39/enable]  \
  [get_pins RC_CG_HIER_INST39/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST40/enable]  \
  [get_pins RC_CG_HIER_INST40/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST41/enable]  \
  [get_pins RC_CG_HIER_INST41/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST42/enable]  \
  [get_pins RC_CG_HIER_INST42/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST43/enable]  \
  [get_pins RC_CG_HIER_INST43/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST44/enable]  \
  [get_pins RC_CG_HIER_INST44/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST45/enable]  \
  [get_pins RC_CG_HIER_INST45/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST46/enable]  \
  [get_pins RC_CG_HIER_INST46/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST47/enable]  \
  [get_pins RC_CG_HIER_INST47/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST48/enable]  \
  [get_pins RC_CG_HIER_INST48/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST49/enable]  \
  [get_pins RC_CG_HIER_INST49/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST50/enable]  \
  [get_pins RC_CG_HIER_INST50/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST51/enable]  \
  [get_pins RC_CG_HIER_INST51/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST52/enable]  \
  [get_pins RC_CG_HIER_INST52/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST53/enable]  \
  [get_pins RC_CG_HIER_INST53/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST54/enable]  \
  [get_pins RC_CG_HIER_INST54/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST55/enable]  \
  [get_pins RC_CG_HIER_INST55/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST56/enable]  \
  [get_pins RC_CG_HIER_INST56/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST57/enable]  \
  [get_pins RC_CG_HIER_INST57/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST58/enable]  \
  [get_pins RC_CG_HIER_INST58/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST59/enable]  \
  [get_pins RC_CG_HIER_INST59/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST60/enable]  \
  [get_pins RC_CG_HIER_INST60/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST61/enable]  \
  [get_pins RC_CG_HIER_INST61/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST62/enable]  \
  [get_pins RC_CG_HIER_INST62/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST63/enable]  \
  [get_pins RC_CG_HIER_INST63/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST64/enable]  \
  [get_pins RC_CG_HIER_INST64/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST65/enable]  \
  [get_pins RC_CG_HIER_INST65/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST66/enable]  \
  [get_pins RC_CG_HIER_INST66/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST67/enable]  \
  [get_pins RC_CG_HIER_INST67/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST68/enable]  \
  [get_pins RC_CG_HIER_INST68/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST69/enable]  \
  [get_pins RC_CG_HIER_INST69/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST70/enable]  \
  [get_pins RC_CG_HIER_INST70/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST71/enable]  \
  [get_pins RC_CG_HIER_INST71/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST72/enable]  \
  [get_pins RC_CG_HIER_INST72/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST73/enable]  \
  [get_pins RC_CG_HIER_INST73/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST74/enable]  \
  [get_pins RC_CG_HIER_INST74/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST75/enable]  \
  [get_pins RC_CG_HIER_INST75/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST76/enable]  \
  [get_pins RC_CG_HIER_INST76/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST77/enable]  \
  [get_pins RC_CG_HIER_INST77/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST78/enable]  \
  [get_pins RC_CG_HIER_INST78/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST79/enable]  \
  [get_pins RC_CG_HIER_INST79/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST80/enable]  \
  [get_pins RC_CG_HIER_INST80/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST82/enable]  \
  [get_pins RC_CG_HIER_INST82/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST83/enable]  \
  [get_pins RC_CG_HIER_INST83/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST84/enable]  \
  [get_pins RC_CG_HIER_INST84/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST85/enable]  \
  [get_pins RC_CG_HIER_INST85/RC_CGIC_INST/E]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/RC_CGIC_INST/E}]  \
  [get_pins RC_CG_DECLONE_HIER_INST/enable]  \
  [get_pins RC_CG_DECLONE_HIER_INST/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST0/enable]  \
  [get_pins RC_CG_HIER_INST0/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST1/enable]  \
  [get_pins RC_CG_HIER_INST1/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST2/enable]  \
  [get_pins RC_CG_HIER_INST2/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST3/enable]  \
  [get_pins RC_CG_HIER_INST3/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST4/enable]  \
  [get_pins RC_CG_HIER_INST4/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST5/enable]  \
  [get_pins RC_CG_HIER_INST5/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST6/enable]  \
  [get_pins RC_CG_HIER_INST6/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST7/enable]  \
  [get_pins RC_CG_HIER_INST7/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST8/enable]  \
  [get_pins RC_CG_HIER_INST8/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST9/enable]  \
  [get_pins RC_CG_HIER_INST9/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST10/enable]  \
  [get_pins RC_CG_HIER_INST10/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST11/enable]  \
  [get_pins RC_CG_HIER_INST11/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST12/enable]  \
  [get_pins RC_CG_HIER_INST12/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST13/enable]  \
  [get_pins RC_CG_HIER_INST13/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST14/enable]  \
  [get_pins RC_CG_HIER_INST14/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST15/enable]  \
  [get_pins RC_CG_HIER_INST15/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST16/enable]  \
  [get_pins RC_CG_HIER_INST16/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST17/enable]  \
  [get_pins RC_CG_HIER_INST17/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST18/enable]  \
  [get_pins RC_CG_HIER_INST18/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST19/enable]  \
  [get_pins RC_CG_HIER_INST19/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST20/enable]  \
  [get_pins RC_CG_HIER_INST20/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST21/enable]  \
  [get_pins RC_CG_HIER_INST21/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST22/enable]  \
  [get_pins RC_CG_HIER_INST22/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST23/enable]  \
  [get_pins RC_CG_HIER_INST23/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST24/enable]  \
  [get_pins RC_CG_HIER_INST24/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST25/enable]  \
  [get_pins RC_CG_HIER_INST25/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST26/enable]  \
  [get_pins RC_CG_HIER_INST26/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST27/enable]  \
  [get_pins RC_CG_HIER_INST27/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST28/enable]  \
  [get_pins RC_CG_HIER_INST28/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST29/enable]  \
  [get_pins RC_CG_HIER_INST29/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST30/enable]  \
  [get_pins RC_CG_HIER_INST30/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST31/enable]  \
  [get_pins RC_CG_HIER_INST31/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST32/enable]  \
  [get_pins RC_CG_HIER_INST32/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST33/enable]  \
  [get_pins RC_CG_HIER_INST33/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST34/enable]  \
  [get_pins RC_CG_HIER_INST34/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST35/enable]  \
  [get_pins RC_CG_HIER_INST35/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST36/enable]  \
  [get_pins RC_CG_HIER_INST36/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST37/enable]  \
  [get_pins RC_CG_HIER_INST37/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST38/enable]  \
  [get_pins RC_CG_HIER_INST38/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST39/enable]  \
  [get_pins RC_CG_HIER_INST39/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST40/enable]  \
  [get_pins RC_CG_HIER_INST40/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST41/enable]  \
  [get_pins RC_CG_HIER_INST41/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST42/enable]  \
  [get_pins RC_CG_HIER_INST42/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST43/enable]  \
  [get_pins RC_CG_HIER_INST43/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST44/enable]  \
  [get_pins RC_CG_HIER_INST44/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST45/enable]  \
  [get_pins RC_CG_HIER_INST45/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST46/enable]  \
  [get_pins RC_CG_HIER_INST46/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST47/enable]  \
  [get_pins RC_CG_HIER_INST47/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST48/enable]  \
  [get_pins RC_CG_HIER_INST48/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST49/enable]  \
  [get_pins RC_CG_HIER_INST49/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST50/enable]  \
  [get_pins RC_CG_HIER_INST50/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST51/enable]  \
  [get_pins RC_CG_HIER_INST51/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST52/enable]  \
  [get_pins RC_CG_HIER_INST52/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST53/enable]  \
  [get_pins RC_CG_HIER_INST53/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST54/enable]  \
  [get_pins RC_CG_HIER_INST54/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST55/enable]  \
  [get_pins RC_CG_HIER_INST55/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST56/enable]  \
  [get_pins RC_CG_HIER_INST56/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST57/enable]  \
  [get_pins RC_CG_HIER_INST57/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST58/enable]  \
  [get_pins RC_CG_HIER_INST58/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST59/enable]  \
  [get_pins RC_CG_HIER_INST59/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST60/enable]  \
  [get_pins RC_CG_HIER_INST60/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST61/enable]  \
  [get_pins RC_CG_HIER_INST61/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST62/enable]  \
  [get_pins RC_CG_HIER_INST62/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST63/enable]  \
  [get_pins RC_CG_HIER_INST63/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST64/enable]  \
  [get_pins RC_CG_HIER_INST64/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST65/enable]  \
  [get_pins RC_CG_HIER_INST65/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST66/enable]  \
  [get_pins RC_CG_HIER_INST66/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST67/enable]  \
  [get_pins RC_CG_HIER_INST67/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST68/enable]  \
  [get_pins RC_CG_HIER_INST68/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST69/enable]  \
  [get_pins RC_CG_HIER_INST69/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST70/enable]  \
  [get_pins RC_CG_HIER_INST70/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST71/enable]  \
  [get_pins RC_CG_HIER_INST71/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST72/enable]  \
  [get_pins RC_CG_HIER_INST72/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST73/enable]  \
  [get_pins RC_CG_HIER_INST73/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST74/enable]  \
  [get_pins RC_CG_HIER_INST74/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST75/enable]  \
  [get_pins RC_CG_HIER_INST75/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST76/enable]  \
  [get_pins RC_CG_HIER_INST76/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST77/enable]  \
  [get_pins RC_CG_HIER_INST77/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST78/enable]  \
  [get_pins RC_CG_HIER_INST78/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST79/enable]  \
  [get_pins RC_CG_HIER_INST79/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST80/enable]  \
  [get_pins RC_CG_HIER_INST80/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST82/enable]  \
  [get_pins RC_CG_HIER_INST82/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST83/enable]  \
  [get_pins RC_CG_HIER_INST83/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST84/enable]  \
  [get_pins RC_CG_HIER_INST84/RC_CGIC_INST/E]  \
  [get_pins RC_CG_HIER_INST85/enable]  \
  [get_pins RC_CG_HIER_INST85/RC_CGIC_INST/E]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[2].u_pe/RC_CG_HIER_INST87/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[1].COL[3].u_pe/RC_CG_HIER_INST88/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[2].u_pe/RC_CG_HIER_INST90/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[2].COL[3].u_pe/RC_CG_HIER_INST91/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[2].u_pe/RC_CG_HIER_INST93/RC_CGIC_INST/E}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/enable}]  \
  [get_pins {u_fabric_u_accel_u_array_ROW[3].COL[3].u_pe/RC_CG_HIER_INST94/RC_CGIC_INST/E}]  \
  [get_pins RC_CG_DECLONE_HIER_INST/enable]  \
  [get_pins RC_CG_DECLONE_HIER_INST/RC_CGIC_INST/E] ]
set_clock_gating_check -setup 0.0 
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports rst_n]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports uart_rx]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[15]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[14]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[13]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[12]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[11]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[10]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[9]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[8]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[7]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[6]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[5]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[4]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[3]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[2]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[1]}]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.0 [get_ports {gpio_in[0]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports rst_n]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports uart_rx]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[15]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[14]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[13]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[12]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[11]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[10]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[9]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[8]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[7]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[6]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[5]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[4]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[3]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[2]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[1]}]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports {gpio_in[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_out[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports {gpio_oe[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 3.75 [get_ports cpu_halt]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_out[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports {gpio_oe[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.5 [get_ports cpu_halt]
set_max_leakage_power 0.0
set_input_transition 0.1 [get_ports rst_n]
set_input_transition 0.1 [get_ports uart_rx]
set_input_transition 0.1 [get_ports {gpio_in[15]}]
set_input_transition 0.1 [get_ports {gpio_in[14]}]
set_input_transition 0.1 [get_ports {gpio_in[13]}]
set_input_transition 0.1 [get_ports {gpio_in[12]}]
set_input_transition 0.1 [get_ports {gpio_in[11]}]
set_input_transition 0.1 [get_ports {gpio_in[10]}]
set_input_transition 0.1 [get_ports {gpio_in[9]}]
set_input_transition 0.1 [get_ports {gpio_in[8]}]
set_input_transition 0.1 [get_ports {gpio_in[7]}]
set_input_transition 0.1 [get_ports {gpio_in[6]}]
set_input_transition 0.1 [get_ports {gpio_in[5]}]
set_input_transition 0.1 [get_ports {gpio_in[4]}]
set_input_transition 0.1 [get_ports {gpio_in[3]}]
set_input_transition 0.1 [get_ports {gpio_in[2]}]
set_input_transition 0.1 [get_ports {gpio_in[1]}]
set_input_transition 0.1 [get_ports {gpio_in[0]}]
set_wire_load_mode "enclosed"
set_clock_uncertainty -setup 0.2 [get_clocks clk]
set_clock_uncertainty -hold 0.1 [get_clocks clk]
