# ####################################################################

#  Created by Genus(TM) Synthesis Solution 21.10-p002_1 on Mon Dec 07 13:58:32 +07 2026

# ####################################################################

set sdc_version 2.0

set_units -capacitance 1000fF
set_units -time 1000ps

# Set the current design
current_design soc_top

create_clock -name "clk" -period 6.667 -waveform {0.0 3.3335} [get_ports clk]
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
set_false_path -from [get_ports uart_rx] -to [get_pins u_fabric/u_uart/rx_meta_reg/D]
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
  [get_pins {u_fabric/u_gpio/din_meta_reg[0]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[1]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[2]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[3]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[4]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[5]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[6]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[7]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[8]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[9]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[10]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[11]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[12]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[13]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[14]/D}]  \
  [get_pins {u_fabric/u_gpio/din_meta_reg[15]/D}] ]
set_false_path -from [get_ports rst_n] -to [list \
  [get_pins {u_fabric/u_rst/sync_reg[1]/RN}]  \
  [get_pins {u_fabric/u_rst/sync_reg[0]/RN}] ]
set_clock_gating_check -setup 0.05 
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
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_out[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports {gpio_oe[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -max 2.5 [get_ports cpu_halt]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_out[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[15]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[14]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[13]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[12]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[11]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[10]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[9]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[8]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[7]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[6]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[5]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[4]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[3]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[2]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[1]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports {gpio_oe[0]}]
set_output_delay -clock [get_clocks clk] -add_delay -min -0.33 [get_ports cpu_halt]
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
