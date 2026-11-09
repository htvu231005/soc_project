# Synthesizability check of soc_top with Vivado (FPGA mapping). This is only a
# lint for latches, multiple drivers, loops and unresolved logic before the
# Cadence flow; it is NOT the GPDK45 ASIC synthesis.
#   vivado -mode batch -source soc/scripts/lint_vivado.tcl
# The sram_2k_macro hard macro is a black box, as in the ASIC flow.
set root [file normalize [file join [file dirname [info script]] .. ..]]
set out [file join $root soc build vivado]
file mkdir $out

set bb [file join $out sram_2k_macro_bb.v]
set fp [open $bb w]
puts $fp {(* black_box *) module sram_2k_macro (
    input wire CLK, CEN, WEN, input wire [9:0] A, input wire [31:0] D,
    output wire [31:0] Q);
endmodule}
close $fp

set sources {}
set fp [open [file join $root soc rtl files.f] r]
foreach line [split [read $fp] "\n"] {
    set line [string trim $line]
    if {$line eq "" || [string match "+incdir+*" $line]} continue
    lappend sources [file join $root $line]
}
close $fp
read_verilog [concat $sources [list $bb]]

synth_design -top soc_top -part xc7a100tcsg324-1 -mode out_of_context \
    -include_dirs [file join $root RV32I rtl] -flatten_hierarchy rebuilt
create_clock -name clk -period 20.000 [get_ports clk]
report_utilization -file [file join $out utilization.rpt]
report_utilization -hierarchical -file [file join $out utilization_hier.rpt]
report_timing_summary -file [file join $out timing.rpt]
report_drc -file [file join $out drc.rpt]
puts "LINT_DONE"
