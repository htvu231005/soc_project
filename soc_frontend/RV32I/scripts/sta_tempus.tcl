# Cadence Tempus template for mapped-netlist STA, before physical implementation.
# Set LIBERTY_MAX/LIBERTY_MIN to Tcl lists of real setup/hold corner libraries.
# Optional SPEF_FILE enables parasitic analysis after implementation.
set root [file normalize [file join [file dirname [info script]] ..]]
set mapped [file join $root build genus]
set out [file join $root build tempus]
file mkdir $out
foreach var {LIBERTY_MAX LIBERTY_MIN OUTPUT_LOAD} {
    if {![info exists ::env($var)]} { error "Missing environment variable $var" }
}
foreach lib [concat $::env(LIBERTY_MAX) $::env(LIBERTY_MIN)] {
    if {![file isfile $lib]} { error "Missing Liberty file: $lib" }
}
read_lib -max $::env(LIBERTY_MAX)
read_lib -min $::env(LIBERTY_MIN)
read_verilog [file join $mapped rv32i_core_mapped.v]
set_top_module rv32i_core
read_sdc [file join $mapped rv32i_core_mapped.sdc]
if {[info exists ::env(SPEF_FILE)]} {
    if {![file isfile $::env(SPEF_FILE)]} { error "Missing SPEF_FILE" }
    read_spef $::env(SPEF_FILE)
}
report_timing -late -max_paths 20 > [file join $out setup.rpt]
report_timing -early -max_paths 20 > [file join $out hold.rpt]
report_constraint -all_violators > [file join $out violations.rpt]
# No SPEF => pre-layout estimate, NOT physical timing signoff.
exit
