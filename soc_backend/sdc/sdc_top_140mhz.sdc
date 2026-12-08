# soc_top: 140 MHz (period = 7.143 ns) synthesis & PnR target constraints.
# Load once after elaborate, before syn_generic, in Genus Common UI.
# Derived from sdc_top_100mhz.sdc for 140 MHz push experiment.
#
# Notes:
# - Clock period scaled from 10.0 ns (100 MHz) to 7.143 ns (140 MHz).
# - Base clock_uncertainty (-setup 0.20, -hold 0.10) is preserved honestly.
# - Temporary synthesis over-constraining (uncertainty 1.35 ns) is applied inside
#   the Genus script and restored to 0.20 ns before final reports & write_sdc.
# - Academic output budgets are scaled proportionally from 100 MHz:
#     37.5% of 7.143 ns -> -max 2.68 ns  (was 3.75 ns at 10.0 ns)
#     -5.0% of 7.143 ns -> -min -0.36 ns (was -0.50 ns at 10.0 ns)
# - UART_DIV default in RTL is 434 (50 MHz / 115200); for 140 MHz @ 115200 baud,
#   configure UART DIV register to ~1215 in software.

current_design soc_top
set_time_unit -nanoseconds
set_load_unit -picofarads

create_clock -name clk -period 7.143 -waveform {0.0 3.5715} [get_ports clk]
set_clock_transition 0.10 [get_clocks clk]
set_clock_uncertainty -setup 0.20 [get_clocks clk]
set_clock_uncertainty -hold 0.10 [get_clocks clk]

# Reference delays for asynchronous inputs, not a synchronous phase contract.
set SOC_IO_INPUTS [get_ports {rst_n uart_rx gpio_in*}]
set_input_delay -clock [get_clocks clk] -max 0.0 $SOC_IO_INPUTS
set_input_delay -clock [get_clocks clk] -min 0.0 $SOC_IO_INPUTS

# Cut external asynchronous data only up to the first synchronizer stage.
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

# Retain the audited provisional raw-reset exception to first reset sync aclr pins.
set SOC_RST_SYNC_ACLR [get_db pins *u_fabric/u_rst/sync_reg*/aclr]
if {[llength $SOC_RST_SYNC_ACLR] != 2} {
    error "Expected exactly 2 reset synchronizer asynchronous clear pins"
}
set_false_path -from [get_ports rst_n] -to $SOC_RST_SYNC_ACLR

# Proportional academic output budgets for 140 MHz.
set_output_delay -clock [get_clocks clk] -max 2.68 [all_outputs]
set_output_delay -clock [get_clocks clk] -min -0.36 [all_outputs]
set_input_transition 0.10 $SOC_IO_INPUTS
set_load -pin_load 0.05 [all_outputs]

set_wire_load_mode enclosed
set_clock_gating_check -setup 0.05

