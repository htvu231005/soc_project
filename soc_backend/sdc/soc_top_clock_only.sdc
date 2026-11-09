#Clock-only constraints for initial inspection.
current_design soc_top
set_time_unit -nanoseconds
set_load_unit -picofarads
create_clock -name clk  -period 12.5  -waveform {0.0 6.25}  [get_ports clk]

