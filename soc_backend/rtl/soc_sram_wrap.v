`default_nettype none
// SoC SRAM built from BANKS sram_2k_macro hard macros (1024 x 32 each,
// GPDK45, active-low CEN/WEN, whole-word writes only, read latency 1).
// Generic active-high port towards soc_axil_sram:
//   ce     access this cycle
//   we     write the whole word (the macro has no byte mask)
//   rdata  word read in the previous enabled read cycle; held until the next
//          read of the same bank (output selected by the bank last read)
// Banks are selected by addr[AW-1:10], so each bank holds a contiguous range.
module soc_sram_wrap #(
    parameter integer BANKS = 4,            // 1, 2 or 4
    parameter integer AW = 12                // word address width = 10 + log2(BANKS)
) (
    input wire clk,
    input wire ce, we,
    input wire [AW-1:0] addr,
    input wire [31:0] wdata,
    output wire [31:0] rdata
);
    localparam integer BW = (AW > 10) ? AW - 10 : 1;
    wire [BW-1:0] bank;
    generate
        if (AW > 10) begin : g_sel
            assign bank = addr[AW-1:10];
        end else begin : g_one
            assign bank = {BW{1'b0}};
        end
    endgenerate
    reg [BW-1:0] rbank;                      // bank of the last read
    wire [BANKS*32-1:0] q;
    always @(posedge clk)
        if (ce && !we) rbank <= bank;
    assign rdata = q[rbank*32 +: 32];

    genvar gb;
    generate
        for (gb = 0; gb < BANKS; gb = gb + 1) begin : g_bank
            sram_2k_macro u_macro (
                .CLK(clk),
                .CEN(!(ce && bank == gb)),
                .WEN(!we),
                .A(addr[9:0]),
                .D(wdata),
                .Q(q[gb*32 +: 32])
            );
        end
    endgenerate

    // synthesis translate_off
    // Simulation preload: +SRAM_INIT=<hex> ($readmemh, one 32-bit word per
    // line, word 0 at address 0) is split across the banks after the macro
    // models have cleared themselves at time 0 (first falling clock edge,
    // while the SoC is still in reset).
    reg [31:0] image [0:BANKS*1024-1];
    reg [8*256-1:0] init_file;
    integer w;
    initial begin
        if ($value$plusargs("SRAM_INIT=%s", init_file)) begin
            for (w = 0; w < BANKS*1024; w = w + 1) image[w] = 32'h0;
            $readmemh(init_file, image);
            @(negedge clk);
            for (w = 0; w < BANKS*1024; w = w + 1)
                case (w / 1024)
                    0: g_bank[0].u_macro.mem[w % 1024] = image[w];
                    1: if (BANKS > 1) g_bank[(BANKS > 1) ? 1 : 0].u_macro.mem[w % 1024] = image[w];
                    2: if (BANKS > 2) g_bank[(BANKS > 2) ? 2 : 0].u_macro.mem[w % 1024] = image[w];
                    default: if (BANKS > 3) g_bank[(BANKS > 3) ? 3 : 0].u_macro.mem[w % 1024] = image[w];
                endcase
        end
    end
    // synthesis translate_on
endmodule
`default_nettype wire
