# soc_top: 100 MHz synthesis source constraints.
# Load once after elaborate, before syn_generic, in Genus Common UI.
# IO budgets and clock margins are academic assumptions retained from setup.
# This is not a post-route signoff SDC; UART baud is configured separately.
current_design soc_top
set_time_unit -nanoseconds
set_load_unit -picofarads

create_clock -name clk -period 10.0 -waveform {0.0 5.0} [get_ports clk]
set_clock_transition 0.10 [get_clocks clk]
set_clock_uncertainty -setup 0.20 [get_clocks clk]
set_clock_uncertainty -hold 0.10 [get_clocks clk]

# Reference delays for asynchronous inputs, not a synchronous phase contract.
set SOC_IO_INPUTS [get_ports {rst_n uart_rx gpio_in*}]
set_input_delay -clock [get_clocks clk] -max 0.0 $SOC_IO_INPUTS
set_input_delay -clock [get_clocks clk] -min 0.0 $SOC_IO_INPUTS

# Cut external data only up to the first synchronizer stage.
set SOC_UART_META_D [get_db pins *u_fabric/u_uart/rx_meta_reg/d]
set SOC_GPIO_META_D [get_db pins *u_fabric/u_gpio/din_meta_reg*/d]
if {[llength $SOC_UART_META_D] != 1} {
    error "Expected exactly 1 UART first-stage D pin"
}
if {[llength $SOC_GPIO_META_D] != 16} {
    error "Expected exactly 16 GPIO first-stage D pins"
}
set_false_path -from [get_ports uart_rx] -to $SOC_UART_META_D
set_false_path -from [get_ports gpio_in*] -to $SOC_GPIO_META_D

# Retain the previously audited provisional raw-reset exception.
# Its no-effect warning and incomplete recovery/removal coverage remain open.
# Do not extend this cut to internal reset distribution or stage-to-stage D.
set SOC_RST_SYNC_ACLR [get_db pins *u_fabric/u_rst/sync_reg*/aclr]
if {[llength $SOC_RST_SYNC_ACLR] != 2} {
    error "Expected exactly 2 reset synchronizer asynchronous clear pins"
}
set_false_path -from [get_ports rst_n] -to $SOC_RST_SYNC_ACLR

# Absolute external budgets, not percentages that scale with the clock period.
# Replace when actual pad/receiver/board specifications are available.
set_output_delay -clock [get_clocks clk] -max 3.75 [all_outputs]
set_output_delay -clock [get_clocks clk] -min -0.50 [all_outputs]
set_input_transition 0.10 $SOC_IO_INPUTS
set_load -pin_load 0.05 [all_outputs]

set_wire_load_mode enclosed
# Does not turn on ICG insertion; retained from the inspected setup.
set_clock_gating_check -setup 0.0

# No invented max-fanout or capacitance limits are added.
# Existing SRAM Liberty limitations / PVT mismatch remain unchanged.

