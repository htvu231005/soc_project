# Full Vivado implementation of soc_top (synthesis, placement, routing) on an
# Artix-7 to estimate Fmax. This is an FPGA result, NOT the GPDK45 ASIC flow:
# the SRAM hard macro is replaced by soc/syn/fpga/sram_2k_macro_fpga.v.
#   vivado -mode batch -source soc/scripts/impl_vivado.tcl [-tclargs <period_ns>]
# Fmax = 1000 / (period - WNS) MHz, reported in soc/build/impl/fmax.txt.
set period 10.000
if {[llength $argv] > 0} { set period [lindex $argv 0] }
set root [file normalize [file join [file dirname [info script]] .. ..]]
set out [file join $root soc build impl]
file mkdir $out

set sources {}
set fp [open [file join $root soc rtl files.f] r]
foreach line [split [read $fp] "\n"] {
    set line [string trim $line]
    if {$line eq "" || [string match "+incdir+*" $line]} continue
    lappend sources [file join $root $line]
}
close $fp
lappend sources [file join $root soc syn fpga sram_2k_macro_fpga.v]
read_verilog $sources

synth_design -top soc_top -part xc7a100tcsg324-1 -mode out_of_context \
    -include_dirs [file join $root RV32I rtl]
create_clock -name clk -period $period [get_ports clk]
opt_design
place_design
phys_opt_design
route_design

report_timing_summary -max_paths 5 -file [file join $out timing.rpt]
report_utilization -file [file join $out utilization.rpt]
report_utilization -hierarchical -file [file join $out utilization_hier.rpt]
set wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
set whs [get_property SLACK [get_timing_paths -max_paths 1 -hold]]
set fmax [expr {1000.0 / ($period - $wns)}]
set fp [open [file join $out fmax.txt] w]
puts $fp [format "period %.3f ns  WNS %.3f ns  WHS %.3f ns  Fmax %.1f MHz" $period $wns $whs $fmax]
close $fp
puts [format "IMPL_DONE period=%.3f WNS=%.3f WHS=%.3f Fmax=%.1f MHz" $period $wns $whs $fmax]
