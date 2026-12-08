# ==============================================================================
# Innovus 21.19 Legacy UI — Step 2: Placement -> CTS -> Routing Trial (140 MHz)
# - Run in the SAME Innovus session right after pnr_01_floorplan_powerplan_140mhz.tcl.
# - No reports or checkpoints saved inside project folder (temp files only in /tmp).
# - Prints stage-by-stage timing, skew, congestion, DRC, area & power to console.
# ==============================================================================

set tmp_dir /tmp/inn140_trial_[pid]
file mkdir $tmp_dir

# ==============================================================================
# PHASE A: PLACEMENT & PRE-CTS OPTIMIZATION
# ==============================================================================
puts "=================================================================="
puts "PHASE A: PLACEMENT & PRE-CTS OPTIMIZATION (140 MHz)"
puts "=================================================================="
setDesignMode -process 45
setDontUse CLKBUFX2 true

setPlaceMode -place_design_floorplan_mode false
setPlaceMode -place_global_cong_effort high
setPlaceMode -place_global_timing_effort high
setPlaceMode -place_global_place_io_pins false

place_opt_design

# Add setup margin before CTS to absorb clock skew & post-CTS hold fixing
setOptMode -setupTargetSlack 0.300
optDesign -preCTS -incr
setOptMode -setupTargetSlack 0.000

# Insert Tie-Hi / Tie-Lo cells
globalNetConnect VDD -type tiehi -inst *
globalNetConnect VSS -type tielo -inst *
setTieHiLoMode -cell {TIEHI TIELO}
addTieHiLo

checkPlace
timeDesign -preCTS -drvReports -outDir [file join $tmp_dir prects]

# ==============================================================================
# PHASE B: CLOCK TREE SYNTHESIS (CTS) & POST-CTS TIMING CLOSURE
# ==============================================================================
puts "=================================================================="
puts "PHASE B: CTS (CLK_2W2S, SKEW 60ps, OCV+CPPR) & POST-CTS OPT"
puts "=================================================================="
set_ccopt_property buffer_cells   {CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFX12 CLKBUFX16}
set_ccopt_property inverter_cells {CLKINVX3 CLKINVX4 CLKINVX8 CLKINVX12 CLKINVX16}
set_ccopt_property target_skew 0.060
set_ccopt_property target_max_trans 0.150

setAnalysisMode -analysisType onChipVariation -cppr both

add_ndr -name CLK_2W2S \
    -width_multiplier   {Metal3 2 Metal4 2 Metal5 2 Metal6 2} \
    -spacing_multiplier {Metal3 2 Metal4 2 Metal5 2 Metal6 2}

create_route_type -name clk_trunk_rule -non_default_rule CLK_2W2S \
    -top_preferred_layer Metal6 -bottom_preferred_layer Metal3
set_ccopt_property route_type clk_trunk_rule -net_type trunk

create_ccopt_clock_tree_spec -file [file join $tmp_dir ccopt_140mhz.spec]
source [file join $tmp_dir ccopt_140mhz.spec]
ccopt_design

report_ccopt_skew_groups -summary

# Post-CTS Hold + Setup + DRV cleanup
setOptMode -setupTargetSlack 0.150 -holdTargetSlack 0.020
optDesign -postCTS -hold
optDesign -postCTS -drv
optDesign -postCTS -hold -incr
optDesign -postCTS -incr
setOptMode -setupTargetSlack 0.000 -holdTargetSlack 0.000

timeDesign -postCTS -drvReports -outDir [file join $tmp_dir postcts_setup]
timeDesign -postCTS -hold       -outDir [file join $tmp_dir postcts_hold]

# ==============================================================================
# PHASE C: NANOROUTE (TIMING + SI HIGH + ANTENNA), POST-ROUTE OPT & FILLER
# ==============================================================================
puts "=================================================================="
puts "PHASE C: NANOROUTE, POST-ROUTE OPT (SI ON), FILLERS & AUDIT"
puts "=================================================================="
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *

setAnalysisMode -analysisType onChipVariation -cppr both
setNanoRouteMode -quiet -routeWithTimingDriven true
setNanoRouteMode -quiet -routeWithSiDriven true
setNanoRouteMode -quiet -routeSiEffort high
setNanoRouteMode -quiet -drouteFixAntenna true
setNanoRouteMode -quiet -drouteEndIteration 15

routeDesign

optDesign -postRoute
optDesign -postRoute -hold
optDesign -postRoute -drv
optDesign -postRoute -hold

addFiller -cell {FILL64 FILL32 FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILLER
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *

# Final screen-only summary
puts "=================================================================="
puts "FINAL 140 MHz POST-ROUTE TRIAL SUMMARY (SCREEN ONLY)"
puts "=================================================================="
reportCongestion -overflow
verify_drc
verifyConnectivity -type all
verifyProcessAntenna -report [file join $tmp_dir antenna.rpt]
timeDesign -postRoute -drvReports -outDir [file join $tmp_dir postroute_setup]
timeDesign -postRoute -hold       -outDir [file join $tmp_dir postroute_hold]
report_area
report_power

puts "Trial finished. Temporary timeDesign dumps are only in $tmp_dir (project workspace untouched)."

