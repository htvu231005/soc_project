# soc_top: 150 MHz (period = 6.667 ns) synthesis & PnR target constraints.
# Load once after elaborate, before syn_generic, in Genus Common UI.
# Derived from sdc_top_100mhz.sdc for 150 MHz timing closure experiments.
#
# Notes:
# - Clock period scaled from 10.0 ns (100 MHz) to 6.667 ns (150 MHz).
# - Base clock_uncertainty (-setup 0.20, -hold 0.10) is preserved honestly;
#   do NOT relax uncertainty to 0.0 to fake timing closure.
# - Temporary synthesis over-constraining (e.g. extra +0.65 ns setup margin)
#   is applied inside the Genus run script and restored to 0.20 before write_sdc.
# - Academic output budgets are scaled proportionally from 100 MHz:
#     37.5% of 6.667 ns -> -max 2.50 ns  (was 3.75 ns at 10.0 ns)
#     -5.0% of 6.667 ns -> -min -0.33 ns (was -0.50 ns at 10.0 ns)
#   If an external board/receiver requires a fixed 3.75 ns / -0.50 ns budget,
#   restore those values here and expect tight Setup/Hold pinch on output paths.
# - UART_DIV default in RTL is 434 (50 MHz / 115200); for 150 MHz @ 115200 baud,
#   configure UART DIV register to ~1302 in software (or override parameter).

current_design soc_top
set_time_unit -nanoseconds
set_load_unit -picofarads

create_clock -name clk -period 6.667 -waveform {0.0 3.3335} [get_ports clk]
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
# Do not extend this cut to internal reset distribution or stage-to-stage D.
set SOC_RST_SYNC_ACLR [get_db pins *u_fabric/u_rst/sync_reg*/aclr]
if {[llength $SOC_RST_SYNC_ACLR] != 2} {
    error "Expected exactly 2 reset synchronizer asynchronous clear pins"
}
set_false_path -from [get_ports rst_n] -to $SOC_RST_SYNC_ACLR

# Proportional academic output budgets for 150 MHz (replace with real IO spec when available).
set_output_delay -clock [get_clocks clk] -max 2.50 [all_outputs]
set_output_delay -clock [get_clocks clk] -min -0.33 [all_outputs]
set_input_transition 0.10 $SOC_IO_INPUTS
set_load -pin_load 0.05 [all_outputs]

set_wire_load_mode enclosed

# Tighten ICG enable setup check slightly at 150 MHz (was 0.0 at 100 MHz).
set_clock_gating_check -setup 0.05

# Known open items retained transparently:
# - sram_2k_macro.lib is characterized at 1.0V / 25C (PVT mismatch vs slow 0.9V / 125C).
# - Raw reset recovery/removal coverage remains open for later signoff refinement.

