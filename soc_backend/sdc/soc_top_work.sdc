#Clock-only constraints for initial inspection.
current_design soc_top
set_time_unit -nanoseconds
set_load_unit -picofarads
create_clock -name clk  -period 12.5  -waveform {0.0 6.25}  [get_ports clk]


    # Asynchronous data inputs: exceptions end at first-stage D pins.
    # Genus-specific database queries for the elaborated design.

    set uart_meta_d [get_db pins *u_fabric/u_uart/rx_meta_reg/d]
    set gpio_meta_d [get_db pins *u_fabric/u_gpio/din_meta_reg*/d]

    if {[llength $uart_meta_d] != 1} {
        error "Expected exactly 1 UART first-stage D pin"
    }

    if {[llength $gpio_meta_d] != 16} {
        error "Expected exactly 16 GPIO first-stage D pins"
    }

    set_false_path  -from [get_ports uart_rx]  -to $uart_meta_d

    set_false_path  -from [get_ports gpio_in*]  -to $gpio_meta_d

# Reference-only delays for asynchronous inputs.
set async_data_ports [get_ports {uart_rx gpio_in*}]
set_input_delay -clock [get_clocks clk] -max 0.0 $async_data_ports
set_input_delay -clock [get_clocks clk] -min 0.0 $async_data_ports
# Academic assumptions at the RTL boundary. Replace these values when actual IO/pad specifications are available. Fixed input slew: 0.10 ns. Clock is 
# handled separately.
set io_in_ports [get_ports {rst_n uart_rx gpio_in*}]
set_input_transition 0.10 $io_in_ports
# External output pin load: 0.05 pF.
set_load -pin_load 0.05 [all_outputs]
