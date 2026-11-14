# Rebuild soc_top at 100 MHz from RTL in a FRESH Genus 21.10 Common UI.
# Start in a new working directory to keep each run's fv/ independent.
# This runs the medium-effort synthesis baseline for the new 100 MHz target.
# Advanced PPA changes are selected after reviewing these results.
# No read_db, physical import, retiming or clock-gating experiment is run here.

if {[llength [get_db designs]] != 0} {
    error "Use a fresh Genus session, before read_db or elaborate."
}
set soc100_root [file normalize [file join [file dirname [info script]] ..]]
if {[file normalize [pwd]] eq [file join $soc100_root work_syn]} {
    error "Start Genus in a NEW working directory; keep old work_syn/fv intact."
}
set soc100_sdc [file join $soc100_root sdc sdc_top_100mhz.sdc]
set soc100_libdir /home/s23521798/PDK_GPDK45/lib
set soc100_libs [list \
    [file join $soc100_libdir slow_vdd1v0_basiccells.lib] \
    [file join $soc100_libdir sram_2k_macro.lib]]
set soc100_rtl_names {
    rv32i_alu.v rv32i_regfile.v rv32i_decode.v
    rv32i_fetch.v rv32i_core.v
    pe.v accelerator_top.v soc_accel.v
    soc_reset_sync.v soc_core2axil.v soc_axil_xbar.v
    soc_axil_sram.v soc_sram_wrap.v
    soc_axil2apb.v soc_axil_regif.v soc_apb_mux.v
    soc_fifo.v soc_timer.v soc_uart.v soc_gpio.v
    soc_fabric.v soc_top.v
}
set soc100_sources {}
foreach soc100_name $soc100_rtl_names {
    lappend soc100_sources [file join $soc100_root rtl $soc100_name]
}
foreach soc100_required [concat $soc100_libs $soc100_sources \
        [list $soc100_sdc [file join $soc100_root rtl rv32i_defs.vh]]] {
    if {![file isfile $soc100_required]} {
        error "Missing input: $soc100_required"
    }
}

set soc100_tag "soc_top_100mhz_[clock seconds]_[pid]"
set soc100_reports [file join $soc100_root reports synthesis_100mhz $soc100_tag]
set soc100_outputs [file join $soc100_root outputs synthesis $soc100_tag]
set soc100_checkpoints [file join $soc100_root outputs checkpoints $soc100_tag]
file mkdir $soc100_reports $soc100_outputs $soc100_checkpoints
file copy $soc100_sdc [file join $soc100_outputs input_constraints.sdc]

# Preserve input RTL/header copies. The run and generated LEC use these copies.
set soc100_snapshot [file join $soc100_outputs inputs rtl]
file mkdir $soc100_snapshot
foreach soc100_source [concat $soc100_sources \
        [list [file join $soc100_root rtl rv32i_defs.vh]]] {
    file copy $soc100_source [file join $soc100_snapshot [file tail $soc100_source]]
}
set soc100_run_sources {}
foreach soc100_name $soc100_rtl_names {
    lappend soc100_run_sources [file join $soc100_snapshot $soc100_name]
}
set soc100_fd [open [file join $soc100_outputs manifest.txt] w]
puts $soc100_fd "Top: soc_top; period 10 ns / 100 MHz; medium/medium/medium"
puts $soc100_fd "Working directory (keep fv here): [pwd]"
puts $soc100_fd "Libraries: $soc100_libs"
puts $soc100_fd "SDC source: $soc100_sdc"
puts $soc100_fd "RTL snapshot: $soc100_snapshot"
puts $soc100_fd "RTL parameters are not overridden; inspect defaults in the snapshot."
puts $soc100_fd "Reviewed defaults: SRAM_BANKS=4 GPIO_W=16 UART_DIV=434."
puts $soc100_fd "For actual 100 MHz and 115200 baud, configure UART DIV around 868."
puts $soc100_fd "IO/slew/load/margins are academic; no VCD/SAIF loaded by this script."
puts $soc100_fd "Known open items: raw reset coverage; SRAM model/PVT mismatch."
puts $soc100_fd "No physical synthesis or signoff claim; LEC must run separately."
close $soc100_fd

set_db max_cpus_per_server 1
set_db init_lib_search_path [list $soc100_libdir]
set_db init_hdl_search_path [list $soc100_snapshot]
set_db library $soc100_libs
read_hdl -v2001 $soc100_run_sources
elaborate soc_top
check_design -unresolved
read_sdc [file join $soc100_outputs input_constraints.sdc]
if {[info exists ::dc::sdc_failed_commands]} {
    if {[llength $::dc::sdc_failed_commands] != 0} {
        error "read_sdc failed commands: $::dc::sdc_failed_commands"
    }
}
report_clocks
check_timing_intent -verbose

file mkdir [file join $soc100_reports pre_syn]
check_design -all > [file join $soc100_reports pre_syn design_check.rpt]
check_timing_intent -verbose > [file join $soc100_reports pre_syn timing_intent.rpt]
report_clocks > [file join $soc100_reports pre_syn clocks.rpt]
report_units > [file join $soc100_reports pre_syn units.rpt]
write_db -to_file [file join $soc100_checkpoints pre_syn.db]

set_db syn_generic_effort medium
set_db syn_map_effort medium
set_db syn_opt_effort medium

syn_generic
write_db -to_file [file join $soc100_checkpoints post_generic.db]
set soc100_stage [file join $soc100_reports post_generic]
file mkdir $soc100_stage
check_design -all > [file join $soc100_stage design_check.rpt]
check_timing_intent -verbose > [file join $soc100_stage timing_intent.rpt]
write_sdc > [file join $soc100_stage constraints_export.sdc]

syn_map
write_db -to_file [file join $soc100_checkpoints post_map.db]
set soc100_stage [file join $soc100_reports post_map]
file mkdir $soc100_stage
report_qor > [file join $soc100_stage qor.rpt]
report_area > [file join $soc100_stage area.rpt]
report_timing -max_paths 20 > [file join $soc100_stage timing_setup.rpt]
report_design_rules > [file join $soc100_stage design_rules.rpt]
check_timing_intent -verbose > [file join $soc100_stage timing_intent.rpt]

syn_opt
write_db -to_file [file join $soc100_checkpoints post_opt.db]
set soc100_stage [file join $soc100_reports post_opt]
file mkdir $soc100_stage
report_clocks > [file join $soc100_stage clocks.rpt]
report_qor > [file join $soc100_stage qor.rpt]
report_area > [file join $soc100_stage area.rpt]
report_gates > [file join $soc100_stage gates.rpt]
report_timing -max_paths 20 > [file join $soc100_stage timing_setup.rpt]
report_design_rules > [file join $soc100_stage design_rules.rpt]
check_design -all > [file join $soc100_stage design_check.rpt]
check_timing_intent -verbose > [file join $soc100_stage timing_intent.rpt]
report_power > [file join $soc100_stage power_estimate.rpt]
write_hdl -mapped > [file join $soc100_outputs soc_top_100mhz.v]
write_sdc > [file join $soc100_outputs soc_top_100mhz.sdc]
write_do_lec -golden_design rtl \
    -revised_design [file join $soc100_outputs soc_top_100mhz.v] \
    -logfile [file join $soc100_outputs conformal_100mhz.log] \
    > [file join $soc100_outputs rtl_to_100mhz.do]

report_qor
puts "100 MHz synthesis commands finished; inspect reports, not a signoff/LEC PASS."
puts "Post-opt reports: $soc100_stage"
puts "Outputs: $soc100_outputs"
puts "Checkpoints: $soc100_checkpoints"
puts "LEC working directory (preserve fv): [pwd]"
# Keep Genus open for review and subsequent optimization work.

