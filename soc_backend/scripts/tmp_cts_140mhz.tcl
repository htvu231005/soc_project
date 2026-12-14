
# 2. Chạy CTS (giữ nguyên cấu hình 45nm, 4 CPU, NDR CLK_2W2S, OCV+CPPR)
setDesignMode -process 45
setMultiCpuUsage -localCpu 4
set_ccopt_property buffer_cells   {CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFX12 CLKBUFX16}
set_ccopt_property inverter_cells {CLKINVX3 CLKINVX4 CLKINVX8 CLKINVX12 CLKINVX16}
set_ccopt_property target_skew      0.060
set_ccopt_property target_max_trans 0.150
setAnalysisMode -analysisType onChipVariation -cppr both

if {[llength [get_db route_rules -if {.name == CLK_2W2S}]] == 0} {
    add_ndr -name CLK_2W2S \
        -width_multiplier   {Metal3 2 Metal4 2 Metal5 2 Metal6 2} \
        -spacing_multiplier {Metal3 2 Metal4 2 Metal5 2 Metal6 2}
    create_route_type -name clk_trunk_rule -non_default_rule CLK_2W2S \
        -top_preferred_layer Metal6 -bottom_preferred_layer Metal3
}
set_ccopt_property route_type clk_trunk_rule -net_type trunk

set spec_file /home/s23521798/soc_project/soc_backend/reports/pnr_140mhz/03_cts/ccopt_140mhz.spec
create_ccopt_clock_tree_spec -file $spec_file
source $spec_file
ccopt_design

setOptMode -reset 
setOptMode -maxDensity 0.96 -setupTargetSlack 0.150 -holdTargetSlack 0.000 -fixDrc true 
optDesign -postCTS -incr
timeDesign -postCTS -drvReports
