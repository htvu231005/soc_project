`default_nettype none
// FPGA stand-in for the sram_2k_macro hard macro, used only by
// soc/scripts/impl_vivado.tcl: same ports and behaviour (1024 x 32,
// active-low CEN/WEN, whole-word write, synchronous read, output held), so
// Vivado maps it to block RAM. Not for the ASIC flow or for simulation.
module sram_2k_macro (
    input wire CLK,
    input wire CEN,
    input wire WEN,
    input wire [9:0] A,
    input wire [31:0] D,
    output reg [31:0] Q
);
    reg [31:0] mem [0:1023];
    always @(posedge CLK) begin
        if (!CEN) begin
            if (!WEN) mem[A] <= D;
            else Q <= mem[A];
        end
    end
endmodule
`default_nettype wire
