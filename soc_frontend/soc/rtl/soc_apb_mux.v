`default_nettype none
// APB decoder: 4 KiB slots selected by PADDR[15:12], slot n -> slave n.
// Slots without a slave complete at once with PSLVERR.
module soc_apb_mux #(
    parameter integer NSLV = 3   // at most 16
) (
    input wire psel,
    input wire [31:0] paddr,
    output reg [NSLV-1:0] psel_s,
    input wire [NSLV*32-1:0] prdata_s,
    input wire [NSLV-1:0] pready_s, pslverr_s,
    output reg [31:0] prdata,
    output reg pready, pslverr
);
    wire [3:0] slot = paddr[15:12];
    integer n;
    always @* begin
        psel_s = 0; prdata = 32'b0; pready = 1'b1; pslverr = psel;
        for (n = 0; n < NSLV; n = n + 1) begin
            if (slot == n) begin
                psel_s[n] = psel;
                prdata = prdata_s[n*32 +: 32];
                pready = pready_s[n];
                pslverr = pslverr_s[n];
            end
        end
    end
endmodule
`default_nettype wire
