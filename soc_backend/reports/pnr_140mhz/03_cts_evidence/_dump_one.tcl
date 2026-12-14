set tag  $env(EV_TAG)
set ckpt $env(EV_CKPT)
set out  $env(EV_OUT)
file mkdir $out

source $ckpt

# 1. Summary Timing + DRV
timeDesign -postCTS -drvReports -outDir $out/setup_drv -prefix $tag
timeDesign -postCTS -hold       -outDir $out/hold      -prefix $tag

# 2. Top critical paths lam bang chung trich dan
redirect $out/top_setup_paths.rpt  { report_timing -late  -max_paths 3 }
redirect $out/top_hold_reg2reg.rpt { report_timing -early -path_group reg2reg -max_paths 5 }
redirect $out/top_hold_default.rpt { report_timing -early -path_group default -max_paths 5 }

# 3. CheckPlace & thong ke cell da them sau CTS
checkPlace $out/check_place.rpt
set fp [open $out/cell_stats.rpt w]
puts $fp "=== CELL STATS: $tag ==="
puts $fp "Total insts : [llength [dbGet top.insts]]"
puts $fp "CLKBUF/INV  : [llength [dbGet -e top.insts.cell.name CLK*]]"
puts $fp "DLY* cells  : [llength [dbGet -e top.insts.cell.name DLY*]]"
puts $fp "DLY4X1      : [llength [dbGet -e top.insts.cell.name DLY4X1]]"
puts $fp "DLY4X4      : [llength [dbGet -e top.insts.cell.name DLY4X4]]"
puts $fp "DLY3X4      : [llength [dbGet -e top.insts.cell.name DLY3X4]]"
puts $fp "DLY2X1      : [llength [dbGet -e top.insts.cell.name DLY2X1]]"
puts $fp "DLY1X4      : [llength [dbGet -e top.insts.cell.name DLY1X4]]"
puts $fp "BUFX3       : [llength [dbGet -e top.insts.cell.name BUFX3]]"
puts $fp "BUFX8       : [llength [dbGet -e top.insts.cell.name BUFX8]]"
puts $fp "CLKBUFX20   : [llength [dbGet -e top.insts.cell.name CLKBUFX20]]"
close $fp

# 4. Chi xuat them Clock Tree, Congestion, Power, PG cho moc cuoi
if {$tag eq "06_final_03_cts_140mhz"} {
    redirect $out/ccopt_skew_groups.rpt { report_ccopt_skew_groups }
    redirect $out/ccopt_clock_trees.rpt { report_ccopt_clock_trees }
    redirect $out/congestion.rpt        { reportCongestion -overflow -hotSpot }
    redirect $out/power_postcts.rpt     { report_power }
    verifyConnectivity -type special -net {VDD VSS} -report $out/verify_pg_conn.rpt
}
exit
