set init_top_cell soc_top 
set init_verilog /home/s23521798/soc_project/soc_backend/outputs/synthesis/soc_top_100mhz_cg_keep_blocks_1795365219_5732/soc_top_100mhz_cg_keep_blocks.v 

set init_lef_file {
    /home/s23521798/PDK_GPDK45/lef/gsclib045_tech.lef
    /home/s23521798/soc_project/soc_backend/inputs/lef/gsclib045_macro_local.lef
    /home/s23521798/PDK_GPDK45/lef/sram_2k_macro.lef
}
set init_mmmc_file /home/s23521798/soc_project/soc_backend/scripts/soc_top_100mhz.view 
set init_pwr_net VDD
set init_gnd_net VSS
init_design
globalNetConnect VDD -type pgpin -pin VDD -inst * -verbose 
globalNetConnect VSS -type pgpin -pin VSS -inst * -verbose 
setTieHiLoMode -cell {TIEHI TIELO}
checkDesign -all

floorPlan -site CoreSite -r 1.0 0.70 15 15 15 15
