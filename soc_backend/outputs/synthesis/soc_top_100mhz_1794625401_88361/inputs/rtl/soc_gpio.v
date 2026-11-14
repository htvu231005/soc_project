`default_nettype none
// APB GPIO with W pins; inputs pass a two-flop synchronizer.
//  0x00 DIN   R   synchronized pin levels
//  0x04 DOUT  RW  output register
//  0x08 DIR   RW  1 = drive the pin (gpio_oe)
//  0x0C SET   W   DOUT |= value      0x10 CLR  W  DOUT &= ~value
//  0x14 TGL   W   DOUT ^= value      write-only registers read as zero
module soc_gpio #(
    parameter integer W = 16   // 1..32
) (
    input wire clk, rst_n,
    input wire psel, penable, pwrite,
    input wire [11:0] paddr,
    input wire [31:0] pwdata,
    input wire [3:0] pstrb,
    output reg [31:0] prdata,
    output wire pready,
    output reg pslverr,
    input wire [W-1:0] gpio_in,
    output wire [W-1:0] gpio_out, gpio_oe
);
    reg [W-1:0] din_meta, din_sync, dout, dir;
    assign gpio_out = dout;
    assign gpio_oe = dir;
    assign pready = 1'b1;
    wire wr = psel && penable && pwrite;
    wire [31:0] bmask32 = {{8{pstrb[3]}}, {8{pstrb[2]}}, {8{pstrb[1]}}, {8{pstrb[0]}}};
    wire [W-1:0] bmask = bmask32[W-1:0];
    wire [W-1:0] value = pwdata[W-1:0] & bmask;

    always @(posedge clk) begin
        if (!rst_n) begin
            din_meta <= 0; din_sync <= 0; dout <= 0; dir <= 0;
        end else begin
            din_meta <= gpio_in; din_sync <= din_meta;
            if (wr) begin
                case (paddr[11:2])
                    10'd1: dout <= (dout & ~bmask) | value;
                    10'd2: dir <= (dir & ~bmask) | value;
                    10'd3: dout <= dout | value;
                    10'd4: dout <= dout & ~value;
                    10'd5: dout <= dout ^ value;
                    default: ;
                endcase
            end
        end
    end

    always @* begin
        prdata = 32'b0; pslverr = 1'b0;
        case (paddr[11:2])
            10'd0: prdata[W-1:0] = din_sync;
            10'd1: prdata[W-1:0] = dout;
            10'd2: prdata[W-1:0] = dir;
            10'd3, 10'd4, 10'd5: ;
            default: pslverr = psel;
        endcase
    end
endmodule
`default_nettype wire
