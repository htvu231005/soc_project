`default_nettype none
// APB machine-style timer: 64-bit mtime/mtimecmp, polled through STATUS.
// irq is provided for a future interrupt-capable core; the RV32I core has none.
//  0x00 CTRL         [0] count enable  [1] irq enable
//  0x04 PRESCALE     [15:0] mtime advances every PRESCALE+1 clock cycles
//  0x08 MTIME_LO     0x0C MTIME_HI     read/write
//  0x10 MTIMECMP_LO  0x14 MTIMECMP_HI  read/write, reset value all ones
//  0x18 STATUS       [0] match = (mtime >= mtimecmp), read-only
// Software writing a 64-bit value updates one half per access, as on RISC-V.
module soc_timer (
    input wire clk, rst_n,
    input wire psel, penable, pwrite,
    input wire [11:0] paddr,
    input wire [31:0] pwdata,
    input wire [3:0] pstrb,
    output reg [31:0] prdata,
    output wire pready,
    output reg pslverr,
    output wire irq
);
    reg [1:0] ctrl;
    reg [15:0] prescale, prescale_cnt;
    reg [63:0] mtime, mtimecmp;
    wire match = (mtime >= mtimecmp);
    assign irq = ctrl[1] && match;
    assign pready = 1'b1;

    wire wr = psel && penable && pwrite;
    wire [31:0] bmask = {{8{pstrb[3]}}, {8{pstrb[2]}}, {8{pstrb[1]}}, {8{pstrb[0]}}};
    function [31:0] merge;
        input [31:0] old_value, new_value, mask;
        merge = (old_value & ~mask) | (new_value & mask);
    endfunction

    always @(posedge clk) begin
        if (!rst_n) begin
            ctrl <= 2'b00; prescale <= 16'd0; prescale_cnt <= 16'd0;
            mtime <= 64'd0; mtimecmp <= {64{1'b1}};
        end else begin
            if (ctrl[0]) begin
                // >= keeps counting correct when PRESCALE is lowered mid-period.
                if (prescale_cnt >= prescale) begin
                    prescale_cnt <= 16'd0;
                    mtime <= mtime + 64'd1;
                end else begin
                    prescale_cnt <= prescale_cnt + 16'd1;
                end
            end
            // A software write wins over the increment of the same half.
            if (wr) begin
                case (paddr[11:2])
                    10'd0: if (pstrb[0]) ctrl <= pwdata[1:0];
                    10'd1: begin
                        prescale <= merge({16'b0, prescale}, pwdata, bmask);
                        prescale_cnt <= 16'd0;
                    end
                    10'd2: mtime[31:0] <= merge(mtime[31:0], pwdata, bmask);
                    10'd3: mtime[63:32] <= merge(mtime[63:32], pwdata, bmask);
                    10'd4: mtimecmp[31:0] <= merge(mtimecmp[31:0], pwdata, bmask);
                    10'd5: mtimecmp[63:32] <= merge(mtimecmp[63:32], pwdata, bmask);
                    default: ;
                endcase
            end
        end
    end

    always @* begin
        prdata = 32'b0; pslverr = 1'b0;
        case (paddr[11:2])
            10'd0: prdata = {30'b0, ctrl};
            10'd1: prdata = {16'b0, prescale};
            10'd2: prdata = mtime[31:0];
            10'd3: prdata = mtime[63:32];
            10'd4: prdata = mtimecmp[31:0];
            10'd5: prdata = mtimecmp[63:32];
            10'd6: prdata = {31'b0, match};
            default: pslverr = psel;
        endcase
    end
endmodule
`default_nettype wire
