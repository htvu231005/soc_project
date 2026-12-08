# Genus Common UI: 150 MHz (Tier A - Keep Major Blocks + Clock Gating).
# Run in a FRESH Genus session from:
#   <soc_backend>/work_syn_cg_keep_blocks_150mhz
#
# Strategy (grounded in 100 MHz post-route measurements & VLSI Expert guidelines):
# 1. Preserve the 14 major functional blocks; selectively ungroup the 24 child
#    modules before syn_generic (auto_ungroup none) to keep PnR/LEC clean.
# 2. Upgrade synthesis efforts from medium -> high/high/high + dp_analytical_opt
#    extreme + syn_opt -incremental so Genus replaces 100 MHz ripple-carry adders
#    (ADDFX1) and ripple comparators (OAI22/AOI22) with parallel-prefix trees.
# 3. Apply controlled synthesis over-constraining via temporary setup clock
#    uncertainty (+0.65 ns on top of 0.20 ns = 0.85 ns, ~10% of 6.667 ns period)
#    to guardband ~1.0-1.2 ns of post-CTS/post-route RC+skew+SI seen on this SoC.
# 4. Restore true 150 MHz setup uncertainty (0.20 ns) BEFORE final reporting and
#    write_sdc so PnR receives clean 150 MHz constraints and slack is reported honestly.
# 5. Keep 36 asynchronous/reset synchronizer FFs excluded from clock gating.

if {[llength [get_db designs]] != 0} {
    error "Start a fresh Genus session; do not read a checkpoint first."
}

set syn_root [file normalize [file join [file dirname [info script]] ..]]
set syn_work [file join $syn_root work_syn_cg_keep_blocks_150mhz]
if {[file normalize [pwd]] ne [file normalize $syn_work]} {
    error "Start Genus in $syn_work to keep this experiment's fv/ isolated from 100 MHz."
}
if {[file exists fv]} {
    error "This working directory already contains fv/. Keep it for LEC or move to a fresh work directory."
}

# --- Tunable experiment knobs ---
set syn_true_setup_unc          0.20   ;# True 150 MHz setup uncertainty (ns)
set syn_overconstrain_setup_unc 0.85   ;# Temporary synthesis uncertainty (ns): 0.20 + 0.65 (~10% over-constraint)
set syn_min_cg_flops            4      ;# Minimum register bank width for ICG

# --- Inputs ---
set syn_rtl_input [file join $syn_root rtl]
set syn_sdc_input [file join $syn_root sdc sdc_top_150mhz.sdc]
set syn_libdir /home/s23521798/PDK_GPDK45/lib
set syn_libraries [list \
    [file join $syn_libdir slow_vdd1v0_basiccells.lib] \
    [file join $syn_libdir sram_2k_macro.lib]]

set syn_rtl_names {
    rv32i_alu.v rv32i_regfile.v rv32i_decode.v rv32i_fetch.v rv32i_core.v
    pe.v accelerator_top.v soc_accel.v
    soc_reset_sync.v soc_core2axil.v soc_axil_xbar.v
    soc_axil_sram.v soc_sram_wrap.v soc_axil2apb.v
    soc_axil_regif.v soc_apb_mux.v soc_fifo.v soc_timer.v
    soc_uart.v soc_gpio.v soc_fabric.v soc_top.v
}

set syn_required [concat $syn_libraries [list $syn_sdc_input]]
foreach syn_name [concat $syn_rtl_names {rv32i_defs.vh}] {
    lappend syn_required [file join $syn_rtl_input $syn_name]
}
foreach syn_path $syn_required {
    if {![file isfile $syn_path]} {
        error "Missing input: $syn_path"
    }
}

set syn_tag "soc_top_150mhz_cg_keep_blocks_[clock seconds]_[pid]"
set syn_reports [file join $syn_root reports cg_keep_blocks_150mhz $syn_tag]
set syn_outputs [file join $syn_root outputs synthesis $syn_tag]
set syn_snapshot [file join $syn_outputs inputs rtl]
file mkdir $syn_reports $syn_outputs $syn_snapshot
foreach syn_stage {pre_syn post_generic post_map post_opt_overconstrained post_opt} {
    file mkdir [file join $syn_reports $syn_stage]
}

file copy $syn_sdc_input [file join $syn_outputs input_constraints.sdc]
foreach syn_name [concat $syn_rtl_names {rv32i_defs.vh}] {
    file copy [file join $syn_rtl_input $syn_name] [file join $syn_snapshot $syn_name]
}
file copy [info script] [file join $syn_outputs run_script.tcl]
set syn_sources {}
foreach syn_name $syn_rtl_names {
    lappend syn_sources [file join $syn_snapshot $syn_name]
}

set syn_fd [open [file join $syn_outputs manifest.txt] w]
puts $syn_fd "Design: soc_top; Target 150 MHz (period 6.667 ns); Tier A (Keep 14 blocks + Clock Gating)."
puts $syn_fd "Efforts: high/high/high + syn_opt -incremental; dp_analytical_opt extreme; dp_area_mode false; dp_sharing advanced."
puts $syn_fd "Over-constraint during syn_generic/map/opt: setup uncertainty $syn_overconstrain_setup_unc ns -> restored to $syn_true_setup_unc ns before final reports & write_sdc."
puts $syn_fd "Clock gating: enabled before elaborate; lp_clock_gating_min_flops $syn_min_cg_flops; 36 sync FFs excluded."
puts $syn_fd "Hierarchy: auto_ungroup none; manual ungroup of 24 selected children before syn_generic."
puts $syn_fd "RTL source: $syn_rtl_input"
puts $syn_fd "SDC source: $syn_sdc_input"
puts $syn_fd "Working directory for LEC (preserve fv/): [pwd]"
puts $syn_fd "Libraries: $syn_libraries"
puts $syn_fd "Note: UART_DIV RTL default remains 434 (program DIV=1302 in software for 150 MHz @ 115200 baud)."
puts $syn_fd "Note: PnR Gate Check -> aim for Data Path <= 5.2-5.4 ns (True 150 MHz Slack >= +1000 ps)."
close $syn_fd

# 1. Load libraries & RTL.
set_db max_cpus_per_server 1
set_db init_lib_search_path [list $syn_libdir]
set_db init_hdl_search_path [list $syn_snapshot]
set_db library $syn_libraries

# Enable RTL clock-gating inference before elaborate.
set_db lp_insert_clock_gating true
set_db hdl_track_filename_row_col true
read_hdl -v2001 $syn_sources
elaborate soc_top
check_design -unresolved

# 2. Configure clock gating & protect all 36 synchronizer FFs (both stages).
set_db design:soc_top .lp_clock_gating_min_flops $syn_min_cg_flops
set syn_sync_regs {}
foreach {syn_pattern syn_expected} {
    *u_rst*sync_reg*       2
    *u_uart*rx_meta_reg*   1
    *u_uart*rx_sync_reg*   1
    *u_gpio*din_meta_reg* 16
    *u_gpio*din_sync_reg* 16
} {
    set syn_group [get_db insts $syn_pattern]
    if {[llength $syn_group] != $syn_expected} {
        error "Synchronizer query $syn_pattern: expected $syn_expected, got [llength $syn_group]."
    }
    set_db $syn_group .lp_clock_gating_exclude true
    set syn_sync_regs [concat $syn_sync_regs $syn_group]
}
set syn_fd [open [file join $syn_reports pre_syn synchronizer_exclusions.rpt] w]
foreach syn_inst $syn_sync_regs {
    puts $syn_fd "$syn_inst : [get_db $syn_inst .lp_clock_gating_exclude]"
}
close $syn_fd

# 3. Read true 150 MHz SDC, then apply temporary synthesis over-constraint.
read_sdc [file join $syn_outputs input_constraints.sdc]
if {[info exists ::dc::sdc_failed_commands]} {
    if {[llength $::dc::sdc_failed_commands] != 0} {
        error "read_sdc failed commands: $::dc::sdc_failed_commands"
    }
}
puts "Applying temporary synthesis setup over-constraint: clock_uncertainty -setup $syn_overconstrain_setup_unc ns"
set_clock_uncertainty -setup $syn_overconstrain_setup_unc [get_clocks clk]

# High effort + extreme datapath optimization for 150 MHz.
set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high
set_db dp_analytical_opt extreme
set_db dp_area_mode false
set_db dp_sharing advanced

# 4. Selective ungroup of 24 child modules before syn_generic; keep 14 major blocks.
set_db auto_ungroup none
set syn_selected {}
foreach syn_h [get_db hinsts] {
    if {
        [regexp {^hinst:soc_top/u_cpu/(alu|decoder|fetch|regfile)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_uart/(u_rxf|u_txf)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_accel/(u_if|u_array)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_accel/u_array/ROW\[[0-3]\]\.COL\[[0-3]\]\.u_pe$} $syn_h]
    } {
        lappend syn_selected $syn_h
    }
}
if {[llength $syn_selected] != 24} {
    foreach syn_h $syn_selected { puts $syn_h }
    error "Expected exactly 24 child modules; got [llength $syn_selected]."
}
set syn_fd [open [file join $syn_reports pre_syn selected_ungroup.rpt] w]
foreach syn_h [lsort -decreasing $syn_selected] {
    puts $syn_fd $syn_h
    puts "Ungrouping $syn_h"
    ungroup $syn_h
}
close $syn_fd

set syn_major_names {
    hinst:soc_top/u_cpu hinst:soc_top/u_i2axi hinst:soc_top/u_d2axi
    hinst:soc_top/u_fabric
    hinst:soc_top/u_fabric/u_accel hinst:soc_top/u_fabric/u_xbar
    hinst:soc_top/u_fabric/u_apb hinst:soc_top/u_fabric/u_apb_mux
    hinst:soc_top/u_fabric/u_gpio hinst:soc_top/u_fabric/u_uart
    hinst:soc_top/u_fabric/u_timer hinst:soc_top/u_fabric/u_rst
    hinst:soc_top/u_fabric/u_sram hinst:soc_top/u_fabric/u_sram_ctrl
}
set syn_remaining [get_db hinsts]
foreach syn_h $syn_major_names {
    if {[lsearch -exact $syn_remaining $syn_h] < 0} {
        error "Expected major hierarchy missing before synthesis: $syn_h"
    }
}

# Re-verify synchronizer exclusions after ungroup.
foreach {syn_pattern syn_expected} {
    *u_rst*sync_reg* 2
    *u_uart*rx_meta_reg* 1
    *u_uart*rx_sync_reg* 1
    *u_gpio*din_meta_reg* 16
    *u_gpio*din_sync_reg* 16
} {
    set syn_group [get_db insts $syn_pattern]
    if {[llength $syn_group] != $syn_expected} {
        error "Synchronizer count changed after selected ungroup: $syn_pattern"
    }
    set_db $syn_group .lp_clock_gating_exclude true
}

set syn_fd [open [file join $syn_reports pre_syn hierarchy.rpt] w]
foreach syn_h [get_db hinsts] { puts $syn_fd $syn_h }
close $syn_fd
report_clocks > [file join $syn_reports pre_syn clocks.rpt]
check_design -all > [file join $syn_reports pre_syn design_check.rpt]
check_timing_intent -verbose > [file join $syn_reports pre_syn timing_intent.rpt]

# 5. Run high-effort synthesis + incremental optimization pass under over-constraint.
syn_generic
report_dp > [file join $syn_reports post_generic datapath.rpt]
report_clock_gating > [file join $syn_reports post_generic clock_gating.rpt]

syn_map
report_qor > [file join $syn_reports post_map qor.rpt]
report_clock_gating > [file join $syn_reports post_map clock_gating.rpt]

syn_opt
syn_opt -incremental

# Record over-constrained snapshot before restoring true 150 MHz uncertainty.
set syn_oc [file join $syn_reports post_opt_overconstrained]
report_qor > [file join $syn_oc qor.rpt]
report_timing -max_paths 20 > [file join $syn_oc timing_setup.rpt]
report_clocks > [file join $syn_oc clocks.rpt]

# 6. Restore TRUE 150 MHz setup uncertainty (0.20 ns) before final reports & export.
puts "Restoring true 150 MHz setup uncertainty: $syn_true_setup_unc ns"
set_clock_uncertainty -setup $syn_true_setup_unc [get_clocks clk]

set syn_final [file join $syn_reports post_opt]
report_clock_gating > [file join $syn_final clock_gating.rpt]
report_qor > [file join $syn_final qor.rpt]
report_area > [file join $syn_final area.rpt]
report_gates > [file join $syn_final gates.rpt]
report_dp > [file join $syn_final datapath.rpt]
report_power > [file join $syn_final power_estimate.rpt]
report_timing -max_paths 20 > [file join $syn_final timing_setup.rpt]
report_design_rules > [file join $syn_final design_rules.rpt]
check_design -all > [file join $syn_final design_check.rpt]
check_timing_intent -verbose > [file join $syn_final timing_intent.rpt]
report_clocks > [file join $syn_final clocks.rpt]

# Targeted bottleneck diagnostics (guarded so collection syntax never aborts export).
if {[catch { report_timing -max_paths 10 -to [all_outputs] > [file join $syn_final timing_outputs.rpt] } err]} {
    puts "INFO: timing_outputs.rpt skipped ($err)"
}
if {[catch { report_timing -max_paths 10 -from [get_cells -hier *u_macro*] > [file join $syn_final timing_from_sram.rpt] } err]} {
    puts "INFO: timing_from_sram.rpt skipped ($err)"
}
if {[catch { report_timing -max_paths 10 -to [get_cells -hier *u_macro*] > [file join $syn_final timing_to_sram.rpt] } err]} {
    puts "INFO: timing_to_sram.rpt skipped ($err)"
}
if {[catch { report_timing -max_paths 10 -through [get_pins {u_fabric/u_accel/*}] > [file join $syn_final timing_accel.rpt] } err]} {
    puts "INFO: timing_accel.rpt skipped ($err)"
}

# Verify preserved major blocks.
set syn_fd [open [file join $syn_final hierarchy.rpt] w]
foreach syn_h [get_db hinsts] { puts $syn_fd $syn_h }
close $syn_fd
set syn_remaining [get_db hinsts]
set syn_fd [open [file join $syn_final major_blocks_check.rpt] w]
foreach syn_h $syn_major_names {
    if {[lsearch -exact $syn_remaining $syn_h] >= 0} {
        puts $syn_fd "PRESENT $syn_h"
    } else {
        puts $syn_fd "MISSING $syn_h"
        puts "WARNING: inspect missing major hierarchy $syn_h"
    }
}
close $syn_fd

# 7. Export netlist, clean 150 MHz SDC, and Conformal LEC dofile.
write_hdl -mapped > [file join $syn_outputs soc_top_150mhz_cg_keep_blocks.v]
write_sdc > [file join $syn_outputs soc_top_150mhz_cg_keep_blocks.sdc]
write_do_lec -golden_design rtl \
    -revised_design [file join $syn_outputs soc_top_150mhz_cg_keep_blocks.v] \
    -logfile [file join $syn_outputs conformal_150mhz_cg_keep_blocks.log] \
    > [file join $syn_outputs rtl_to_150mhz_cg_keep_blocks.do]

puts "=================================================================="
puts "150 MHz TIER A (CG + KEEP BLOCKS) SYNTHESIS SUMMARY (TRUE 150 MHz)"
puts "=================================================================="
report_qor
report_clock_gating
puts "Final Reports (True 150 MHz): $syn_final"
puts "Over-constrained Reports:     $syn_oc"
puts "Outputs / LEC dofile:         $syn_outputs"
puts "LEC working directory (fv/):  [pwd]"
puts "GATE CHECK: Check timing_setup.rpt -> target Data Path <= 5.2-5.4 ns (Slack >= +1000 ps)."
puts "If Data Path > 5.4 ns, try Tier B script: run_soc_top_150mhz_max_speed.tcl"

