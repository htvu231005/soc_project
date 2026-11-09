# ============================================================================= Design : soc_top Target : 80 MHz, period = 12.5 ns Stage : 
# Pre-synthesis / elaborated Genus database
#
# Consolidated SDC draft - 2026-11-09 IO budgets, slew, load and clock margins are academic assumptions. Load ONCE after elaborate in a fresh Genus 
# session. =============================================================================
current_design soc_top
# Values below use ns and pF.
set_time_unit -nanoseconds
set_load_unit -picofarads
# ============================================================================= 1. MAIN CLOCK 
# =============================================================================
create_clock -name clk \
    -period 12.5 \
    -waveform {0.0 6.25} \
    [get_ports clk]
# ============================================================================= 2. PRE-CTS CLOCK ENVIRONMENT
#
# Assumed margins for this academic flow. These are not measured clock jitter or actual CTS skew. 
# =============================================================================
set_clock_transition 0.10 [get_clocks clk] 
set_clock_uncertainty -setup 0.20 [get_clocks clk] 
set_clock_uncertainty -hold 0.10 [get_clocks clk]
# ============================================================================= 3. ASYNCHRONOUS INPUT REFERENCE DELAYS
#
# Inputs: rst_n, uart_rx, gpio_in[15:0].
#
# Zero delays are reference-only values for the timing model. They do not mean these inputs are synchronous to clk. Scoped exceptions are defined 
# below. =============================================================================
set SOC_IO_INPUTS [get_ports {rst_n uart_rx gpio_in*}] 
set_input_delay -clock [get_clocks clk] \
    -max 0.0 $SOC_IO_INPUTS 
set_input_delay -clock [get_clocks clk] \
    -min 0.0 $SOC_IO_INPUTS
# ============================================================================= 4. UART AND GPIO ASYNCHRONOUS INPUT EXCEPTIONS
#
# Cut only: external input -> first synchronizer D pin. Keep first-stage Q -> second-stage D paths timed.
#
# These queries use Genus generic-stage pin names. Recheck endpoint names and coverage after mapping/flattening. 
# =============================================================================
set SOC_UART_META_D \
    [get_db pins *u_fabric/u_uart/rx_meta_reg/d] 
set SOC_GPIO_META_D \
    [get_db pins *u_fabric/u_gpio/din_meta_reg*/d] 
if {[llength $SOC_UART_META_D] != 1} {
    error "Expected exactly 1 UART first-stage D pin"
}
if {[llength $SOC_GPIO_META_D] != 16} {
    error "Expected exactly 16 GPIO first-stage D pins"
}
set_false_path \
    -from [get_ports uart_rx] \
    -to $SOC_UART_META_D 
set_false_path \
    -from [get_ports gpio_in*] \
    -to $SOC_GPIO_META_D
# ============================================================================= 5. EXTERNAL RESET EXCEPTION - PROVISIONAL / OPEN AUDIT ITEM
#
# Reproduce the reset exception inspected in the current session. Genus reported this exception as having no effect at the generic stage.
#
# Before final acceptance: - Check mapped reset timing arcs and recovery/removal checks. - Check internal reset distribution. - Recheck endpoint names 
# after mapping/flattening.
#
# Do not extend this exception to all internal reset paths. =============================================================================
set SOC_RST_SYNC_ACLR \
    [get_db pins *u_fabric/u_rst/sync_reg*/aclr] 
if {[llength $SOC_RST_SYNC_ACLR] != 2} {
    error "Expected exactly 2 reset-synchronizer asynchronous clear pins"
}
set_false_path \
    -from [get_ports rst_n] \
    -to $SOC_RST_SYNC_ACLR
# ============================================================================= 6. OUTPUT TIMING BUDGET
#
# Academic assumptions at the RTL boundary: - Maximum output delay: 3.75 ns. - Minimum output delay: -0.50 ns.
#
# The minimum models an assumed receiver hold requirement of 0.50 ns with zero external data/clock skew.
#
# These are abstract comparison budgets for UART/GPIO/status outputs, not verified specifications of actual external devices. 
# =============================================================================
set_output_delay -clock [get_clocks clk] \
    -max 3.75 [all_outputs] 
set_output_delay -clock [get_clocks clk] \
    -min -0.50 [all_outputs]
# ============================================================================= 7. INPUT SLEW AND OUTPUT LOAD
#
# Academic assumptions: - Non-clock input transition: 0.10 ns = 100 ps. - Output pin load: 0.05 pF = 50 fF.
#
# Clock transition is specified separately above. Replace these assumptions when actual IO/pad specifications are available. 
# =============================================================================
set_input_transition 0.10 $SOC_IO_INPUTS 
set_load -pin_load 0.05 [all_outputs]
# ============================================================================= 8. SETTINGS RETAINED FROM THE INSPECTED GENUS EXPORT 
# ============================================================================= Preserve the exported wire-load mode. This does not establish a 
# validated physical RC model.
set_wire_load_mode enclosed
# Preserve the exported default clock-gating setup check. This command does not enable clock-gating insertion.
set_clock_gating_check -setup 0.0
# ============================================================================= NOTES
#
# No extra max_transition/max_capacitance/max_fanout limits are invented. Existing SRAM model warnings and library PVT mismatch remain open. SDC does 
# not change RTL parameters such as UART_DIV. This file does not demonstrate timing closure at 80 MHz after PD.
# =============================================================================
