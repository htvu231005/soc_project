# Cadence Genus Common UI template. Run from any directory with:
# genus -no_gui -files scripts/synth_genus.tcl
# Requires LIBERTY_FILES (Tcl list of actual standard-cell .lib paths), OUTPUT_LOAD.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file join $root build genus]
file mkdir $out
if {![info exists ::env(LIBERTY_FILES)] || [llength $::env(LIBERTY_FILES)] == 0} {
    error "LIBERTY_FILES must name the actual GPDK-compatible standard-cell libraries"
}
foreach lib $::env(LIBERTY_FILES) {
    if {![file isfile $lib]} { error "Missing Liberty file: $lib" }
}
set_db init_hdl_search_path [list [file join $root rtl]]
set_db library $::env(LIBERTY_FILES)
set sources {}
set channel [open [file join $root rtl files.f] r]
foreach line [split [read $channel] \n] {
    set line [string trim $line]
    if {$line ne ""} { lappend sources [file join $root $line] }
}
close $channel
read_hdl -v2001 $sources
elaborate rv32i_core
check_design -unresolved > [file join $out unresolved.rpt]
read_sdc [file join $root constraints rv32i_core.sdc]
set_db syn_generic_effort medium
set_db syn_map_effort medium
set_db syn_opt_effort medium
syn_generic
syn_map
syn_opt
check_design -unresolved > [file join $out final_check.rpt]
report_area > [file join $out area.rpt]
report_gates > [file join $out gates.rpt]
report_timing -max_paths 20 > [file join $out setup.rpt]
report_timing -lint > [file join $out timing_lint.rpt]
write_hdl > [file join $out rv32i_core_mapped.v]
write_sdc > [file join $out rv32i_core_mapped.sdc]
# Power is intentionally not reported without specified switching activity.
# Review timing_lint, unconstrained paths, latch counts and WNS before accepting.
exit
