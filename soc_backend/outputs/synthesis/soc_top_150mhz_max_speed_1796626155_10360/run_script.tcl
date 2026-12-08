# Genus Common UI: 150 MHz (Tier B - Max-Speed Backend Exploration, No RTL Edits).
# Run in a FRESH Genus session from:
#   <soc_backend>/work_syn_max_speed_150mhz
#
# When to use:
# - Run Tier A (run_soc_top_150mhz_cg_keep_blocks.tcl) first.
# - If Tier A produces Data Path > 5.4 ns (True 150 MHz Slack < +1000 ps), run
#   this Tier B script to unlock maximum backend speed without touching RTL:
#     1. Disable clock gating (lp_insert_clock_gating false) to recover the
#        ~425 ps timing penalty measured on the 100 MHz baseline.
#     2. Ungroup 4 interconnect bridges (u_i2axi, u_d2axi, u_fabric/u_xbar,
#        u_fabric/u_sram_ctrl) in addition to the 24 child modules (28 total),
#        allowing cross-boundary optimization on the 7.342 ns CPU->Accel/SRAM paths
#        while keeping the 10 core/peripheral/SRAM/accel blocks visible.
#     3. High/high/high efforts + dp_analytical_opt extreme + syn_opt -incremental
#        under temporary setup over-constraining (0.85 ns -> restored to 0.20 ns).

if {[llength [get_db designs]] != 0} {
    error "Start a fresh Genus session; do not read a checkpoint first."
}

set syn_root [file normalize [file join [file dirname [info script]] ..]]
set syn_work [file join $syn_root work_syn_max_speed_150mhz]
if {[file normalize [pwd]] ne [file normalize $syn_work]} {
    error "Start Genus in $syn_work to keep this experiment's fv/ isolated."
}
if {[file exists fv]} {
    error "This working directory already contains fv/. Keep it for LEC or use a fresh work directory."
}

# --- Tunable experiment knobs ---
set syn_true_setup_unc          0.20   ;# True 150 MHz setup uncertainty (ns)
set syn_overconstrain_setup_unc 0.85   ;# Temporary synthesis uncertainty (ns): 0.20 + 0.65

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

set syn_tag "soc_top_150mhz_max_speed_[clock seconds]_[pid]"
set syn_reports [file join $syn_root reports max_speed_150mhz $syn_tag]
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
puts $syn_fd "Design: soc_top; Target 150 MHz (period 6.667 ns); Tier B (Max-Speed, No Clock Gating)."
puts $syn_fd "Efforts: high/high/high + syn_opt -incremental; dp_analytical_opt extreme; dp_area_mode false; dp_sharing advanced."
puts $syn_fd "Over-constraint during syn_generic/map/opt: setup uncertainty $syn_overconstrain_setup_unc ns -> restored to $syn_true_setup_unc ns before final reports & write_sdc."
puts $syn_fd "Clock gating: DISABLED (lp_insert_clock_gating false) to maximize setup slack."
puts $syn_fd "Hierarchy: auto_ungroup none; manual ungroup of 28 modules (24 children + u_i2axi/u_d2axi/u_xbar/u_sram_ctrl); 10 major blocks preserved."
puts $syn_fd "RTL source: $syn_rtl_input"
puts $syn_fd "SDC source: $syn_sdc_input"
puts $syn_fd "Working directory for LEC (preserve fv/): [pwd]"
puts $syn_fd "Libraries: $syn_libraries"
close $syn_fd

# 1. Load libraries & RTL (clock gating disabled for max timing margin).
set_db max_cpus_per_server 1
set_db init_lib_search_path [list $syn_libdir]
set_db init_hdl_search_path [list $syn_snapshot]
set_db library $syn_libraries

set_db lp_insert_clock_gating false
set_db hdl_track_filename_row_col true
read_hdl -v2001 $syn_sources
elaborate soc_top
check_design -unresolved

# 2. Read true 150 MHz SDC, then apply temporary synthesis over-constraint.
read_sdc [file join $syn_outputs input_constraints.sdc]
if {[info exists ::dc::sdc_failed_commands]} {
    if {[llength $::dc::sdc_failed_commands] != 0} {
        error "read_sdc failed commands: $::dc::sdc_failed_commands"
    }
}
puts "Applying temporary synthesis setup over-constraint: clock_uncertainty -setup $syn_overconstrain_setup_unc ns"
set_clock_uncertainty -setup $syn_overconstrain_setup_unc [get_clocks clk]

set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high
set_db dp_analytical_opt extreme
set_db dp_area_mode false
set_db dp_sharing advanced

# 3. Selective ungroup of 28 modules (24 children + 4 AXI/Xbar/SRAM-ctrl bridges).
set_db auto_ungroup none
set syn_selected {}
foreach syn_h [get_db hinsts] {
    if {
        [regexp {^hinst:soc_top/u_cpu/(alu|decoder|fetch|regfile)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_uart/(u_rxf|u_txf)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_accel/(u_if|u_array)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/u_accel/u_array/ROW\[[0-3]\]\.COL\[[0-3]\]\.u_pe$} $syn_h] ||
        [regexp {^hinst:soc_top/(u_i2axi|u_d2axi)$} $syn_h] ||
        [regexp {^hinst:soc_top/u_fabric/(u_xbar|u_sram_ctrl)$} $syn_h]
    } {
        lappend syn_selected $syn_h
    }
}
if {[llength $syn_selected] != 28} {
    foreach syn_h $syn_selected { puts $syn_h }
    error "Expected exactly 28 selected modules; got [llength $syn_selected]."
}
set syn_fd [open [file join $syn_reports pre_syn selected_ungroup.rpt] w]
foreach syn_h [lsort -decreasing $syn_selected] {
    puts $syn_fd $syn_h
    puts "Ungrouping $syn_h"
    ungroup $syn_h
}
close $syn_fd

set syn_major_names {
    hinst:soc_top/u_cpu
    hinst:soc_top/u_fabric
    hinst:soc_top/u_fabric/u_accel
    hinst:soc_top/u_fabric/u_apb hinst:soc_top/u_fabric/u_apb_mux
    hinst:soc_top/u_fabric/u_gpio hinst:soc_top/u_fabric/u_uart
    hinst:soc_top/u_fabric/u_timer hinst:soc_top/u_fabric/u_rst
    hinst:soc_top/u_fabric/u_sram
}
set syn_remaining [get_db hinsts]
foreach syn_h $syn_major_names {
    if {[lsearch -exact $syn_remaining $syn_h] < 0} {
        error "Expected major hierarchy missing before synthesis: $syn_h"
    }
}

set syn_fd [open [file join $syn_reports pre_syn hierarchy.rpt] w]
foreach syn_h [get_db hinsts] { puts $syn_fd $syn_h }
close $syn_fd
report_clocks > [file join $syn_reports pre_syn clocks.rpt]
check_design -all > [file join $syn_reports pre_syn design_check.rpt]
check_timing_intent -verbose > [file join $syn_reports pre_syn timing_intent.rpt]

# 4. Run high-effort synthesis + incremental optimization pass under over-constraint.
syn_generic
report_dp > [file join $syn_reports post_generic datapath.rpt]

syn_map
report_qor > [file join $syn_reports post_map qor.rpt]

syn_opt
syn_opt -incremental

# Record over-constrained snapshot before restoring true 150 MHz uncertainty.
set syn_oc [file join $syn_reports post_opt_overconstrained]
report_qor > [file join $syn_oc qor.rpt]
report_timing -max_paths 20 > [file join $syn_oc timing_setup.rpt]
report_clocks > [file join $syn_oc clocks.rpt]

# 5. Restore TRUE 150 MHz setup uncertainty (0.20 ns) before final reports & export.
puts "Restoring true 150 MHz setup uncertainty: $syn_true_setup_unc ns"
set_clock_uncertainty -setup $syn_true_setup_unc [get_clocks clk]

set syn_final [file join $syn_reports post_opt]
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

# 6. Export netlist, clean 150 MHz SDC, and Conformal LEC dofile.
write_hdl -mapped > [file join $syn_outputs soc_top_150mhz_max_speed.v]
write_sdc > [file join $syn_outputs soc_top_150mhz_max_speed.sdc]
write_do_lec -golden_design rtl \
    -revised_design [file join $syn_outputs soc_top_150mhz_max_speed.v] \
    -logfile [file join $syn_outputs conformal_150mhz_max_speed.log] \
    > [file join $syn_outputs rtl_to_150mhz_max_speed.do]

puts "=================================================================="
puts "150 MHz TIER B (MAX-SPEED, NO CG) SYNTHESIS SUMMARY (TRUE 150 MHz)"
puts "=================================================================="
report_qor
puts "Final Reports (True 150 MHz): $syn_final"
puts "Over-constrained Reports:     $syn_oc"
puts "Outputs / LEC dofile:         $syn_outputs"
puts "LEC working directory (fv/):  [pwd]"
puts "GATE CHECK: Check timing_setup.rpt -> target Data Path <= 5.2-5.4 ns (Slack >= +1000 ps)."
puts "If Data Path is STILL > 5.5 ns here, RTL pipelining in rv32i_core EX-stage is required."

