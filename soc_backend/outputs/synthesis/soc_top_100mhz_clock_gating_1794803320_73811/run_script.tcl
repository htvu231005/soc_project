# Genus Common UI: 100 MHz, medium efforts, datapath extreme, RTL clock gating.
# Run in a FRESH Genus session from soc_backend/work_syn_clock_gating_100mhz.
# This is an independent experiment: no read_db, retiming, manual ungroup or Multi-Vt.
# Frozen inputs match the original 100 MHz synthesis baseline.

if {[llength [get_db designs]] != 0} {
    error "Start a fresh Genus session; do not read a checkpoint first."
}

set cg_root /home/s23521798/soc_project/soc_backend
set cg_work [file join $cg_root work_syn_clock_gating_100mhz]
if {[file normalize [pwd]] ne [file normalize $cg_work]} {
    error "Start Genus in $cg_work to keep this experiment's fv/ separate."
}
if {[file exists fv]} {
    error "This working directory already contains fv/. Keep it for LEC; use an unused working directory and update cg_work in this script."
}

set cg_reference [file join $cg_root outputs synthesis soc_top_100mhz_1794625401_88361]
set cg_rtl_input [file join $cg_reference inputs rtl]
set cg_sdc_input [file join $cg_reference input_constraints.sdc]
set cg_libdir /home/s23521798/PDK_GPDK45/lib
set cg_libraries [list \
    [file join $cg_libdir slow_vdd1v0_basiccells.lib] \
    [file join $cg_libdir sram_2k_macro.lib]]

set cg_rtl_names {
    rv32i_alu.v rv32i_regfile.v rv32i_decode.v rv32i_fetch.v rv32i_core.v
    pe.v accelerator_top.v soc_accel.v
    soc_reset_sync.v soc_core2axil.v soc_axil_xbar.v
    soc_axil_sram.v soc_sram_wrap.v soc_axil2apb.v
    soc_axil_regif.v soc_apb_mux.v soc_fifo.v soc_timer.v
    soc_uart.v soc_gpio.v soc_fabric.v soc_top.v
}
set cg_required [concat $cg_libraries [list $cg_sdc_input]]
foreach cg_name [concat $cg_rtl_names {rv32i_defs.vh}] {
    lappend cg_required [file join $cg_rtl_input $cg_name]
}
foreach cg_path $cg_required {
    if {![file isfile $cg_path]} {
        error "Missing input: $cg_path"
    }
}

set cg_tag "soc_top_100mhz_clock_gating_[clock seconds]_[pid]"
set cg_reports [file join $cg_root reports clock_gating_100mhz $cg_tag]
set cg_outputs [file join $cg_root outputs synthesis $cg_tag]
set cg_checkpoints [file join $cg_root outputs checkpoints $cg_tag]
set cg_snapshot [file join $cg_outputs inputs rtl]
file mkdir $cg_reports $cg_outputs $cg_checkpoints $cg_snapshot
foreach cg_stage {pre_syn post_generic post_map post_opt} {
    file mkdir [file join $cg_reports $cg_stage]
}

file copy $cg_sdc_input [file join $cg_outputs input_constraints.sdc]
foreach cg_name [concat $cg_rtl_names {rv32i_defs.vh}] {
    file copy [file join $cg_rtl_input $cg_name] [file join $cg_snapshot $cg_name]
}
file copy [info script] [file join $cg_outputs run_script.tcl]
set cg_sources {}
foreach cg_name $cg_rtl_names {
    lappend cg_sources [file join $cg_snapshot $cg_name]
}

set cg_fd [open [file join $cg_outputs manifest.txt] w]
puts $cg_fd "Design: soc_top; 100 MHz; medium/medium/medium; datapath extreme."
puts $cg_fd "Clock gating: enabled before elaborate; minimum bank size 4 FF."
puts $cg_fd "RTL and SDC reference: $cg_reference"
puts $cg_fd "Working directory for LEC: [pwd]"
puts $cg_fd "Libraries: $cg_libraries"
puts $cg_fd "No retiming, manual ungroup, physical synthesis or Multi-Vt."
puts $cg_fd "Power uses default activity; no VCD/SAIF is loaded."
puts $cg_fd "Inherited open items: SRAM characterization/PVT mismatch and raw reset coverage."
puts $cg_fd "Inherited SDC has clock-gating setup check 0.0; review ICG timing before acceptance."
puts $cg_fd "Synthesis completion does not mean LEC or signoff PASS."
close $cg_fd

# 1. Load the same timing libraries and RTL as the reference experiment.
set_db max_cpus_per_server 1
set_db init_lib_search_path [list $cg_libdir]
set_db init_hdl_search_path [list $cg_snapshot]
set_db library $cg_libraries

# These attributes MUST be set before elaborate.
set_db lp_insert_clock_gating true
set_db hdl_track_filename_row_col true
read_hdl -v2001 $cg_sources
elaborate soc_top
check_design -unresolved

# 2. Configure clock gating after the design object exists, before synthesis.
# Use Genus' automatic library selection; do not guess an ICG cell name.
# Four FF is an experimental threshold, not a universal recommendation.
set_db design:soc_top .lp_clock_gating_min_flops 4

# Keep BOTH stages of each asynchronous-input/reset synchronizer ungated.
# Names are queried before synthesis; check each group rather than silently
# applying an exclusion to an empty list.
set cg_sync_regs {}
foreach {cg_pattern cg_expected} {
    *u_rst*sync_reg*       2
    *u_uart*rx_meta_reg*   1
    *u_uart*rx_sync_reg*   1
    *u_gpio*din_meta_reg* 16
    *u_gpio*din_sync_reg* 16
} {
    set cg_group [get_db insts $cg_pattern]
    if {[llength $cg_group] != $cg_expected} {
        error "Synchronizer query $cg_pattern: expected $cg_expected, got [llength $cg_group]. Stop and inspect the elaborated names."
    }
    set_db $cg_group .lp_clock_gating_exclude true
    set cg_sync_regs [concat $cg_sync_regs $cg_group]
}
set cg_fd [open [file join $cg_reports pre_syn synchronizer_exclusions.rpt] w]
foreach cg_inst $cg_sync_regs {
    puts $cg_fd "$cg_inst : [get_db $cg_inst .lp_clock_gating_exclude]"
}
close $cg_fd

# 3. Keep the SAME 100 MHz SDC and synthesis settings as datapath extreme.
read_sdc [file join $cg_outputs input_constraints.sdc]
if {[info exists ::dc::sdc_failed_commands]} {
    if {[llength $::dc::sdc_failed_commands] != 0} {
        error "read_sdc failed commands: $::dc::sdc_failed_commands"
    }
}
set_db syn_generic_effort medium
set_db syn_map_effort medium
set_db syn_opt_effort medium
set_db dp_analytical_opt extreme
set_db dp_area_mode false
set_db dp_sharing advanced

report_clocks > [file join $cg_reports pre_syn clocks.rpt]
check_design -all > [file join $cg_reports pre_syn design_check.rpt]
check_timing_intent -verbose > [file join $cg_reports pre_syn timing_intent.rpt]
write_db -to_file [file join $cg_checkpoints pre_syn.db]

# 4. Synthesize and keep checkpoints for reconnect/restart.
syn_generic
write_db -to_file [file join $cg_checkpoints post_generic.db]
report_dp > [file join $cg_reports post_generic datapath.rpt]
report_clock_gating > [file join $cg_reports post_generic clock_gating.rpt]

syn_map
write_db -to_file [file join $cg_checkpoints post_map.db]
report_qor > [file join $cg_reports post_map qor.rpt]
report_clock_gating > [file join $cg_reports post_map clock_gating.rpt]

syn_opt
write_db -to_file [file join $cg_checkpoints post_opt.db]

# 5. Record results. Verify actual gated FF coverage, timing and power.
set cg_final [file join $cg_reports post_opt]
report_clock_gating > [file join $cg_final clock_gating.rpt]
report_qor > [file join $cg_final qor.rpt]
report_area > [file join $cg_final area.rpt]
report_gates > [file join $cg_final gates.rpt]
report_power > [file join $cg_final power_estimate.rpt]
report_timing -max_paths 20 > [file join $cg_final timing_setup.rpt]
report_design_rules > [file join $cg_final design_rules.rpt]
check_design -all > [file join $cg_final design_check.rpt]
check_timing_intent -verbose > [file join $cg_final timing_intent.rpt]
report_clocks > [file join $cg_final clocks.rpt]

# Candidate exports: these are NOT a final verified PD handoff.
write_hdl -mapped > [file join $cg_outputs soc_top_100mhz_clock_gating.v]
write_sdc > [file join $cg_outputs soc_top_100mhz_clock_gating.sdc]
write_do_lec -golden_design rtl \
    -revised_design [file join $cg_outputs soc_top_100mhz_clock_gating.v] \
    -logfile [file join $cg_outputs conformal_clock_gating.log] \
    > [file join $cg_outputs rtl_to_clock_gating.do]

# Preserve a copy of native formal data before another run overwrites fv/.
# The generated dofile should still be run from the original cg_work directory.
if {[file isdirectory fv]} {
    file copy fv [file join $cg_checkpoints fv_archive]
}

report_qor
report_clock_gating
puts "Reports: $cg_final"
puts "Outputs / LEC dofile: $cg_outputs"
puts "Checkpoints: $cg_checkpoints"
puts "LEC working directory: [pwd]"
puts "Inspect gating coverage, timing checks, power and LEC before accepting this candidate."

