# Core interface budget, in ns; target 50 MHz. Replace IO assumptions at integration.
create_clock -name core_clk -period 20.000 [get_ports clk]
set_clock_uncertainty -setup 0.200 [get_clocks core_clk]
set_clock_uncertainty -hold 0.100 [get_clocks core_clk]
set_clock_transition 0.100 [get_clocks core_clk]
set core_inputs [remove_from_collection [all_inputs] [get_ports clk]]
set_input_delay -clock core_clk -max 4.000 $core_inputs
set_input_delay -clock core_clk -min 0.200 $core_inputs
set_input_transition 0.200 $core_inputs
set_output_delay -clock core_clk -max 4.000 [all_outputs]
set_output_delay -clock core_clk -min 0.200 [all_outputs]
# This value is in the loaded Liberty capacitance unit (often pF).
# The synthesis driver requires the user to declare the integration load.
if {![info exists ::env(OUTPUT_LOAD)]} {
    error "Set OUTPUT_LOAD in the Liberty capacitance unit before reading SDC"
}
set_load $::env(OUTPUT_LOAD) [all_outputs]
# rst_n is SYNCHRONOUS: it remains timed as an ordinary input. No false path.
# No multicycle paths, generated clocks, or combinational clock gating.
