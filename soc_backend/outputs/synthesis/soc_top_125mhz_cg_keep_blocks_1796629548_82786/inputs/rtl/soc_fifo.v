`default_nettype none
// Small synchronous FIFO, first-word fall-through, depth 2**AW (AW >= 1).
// Push when full and pop when empty are ignored. Storage is not reset.
module soc_fifo #(
    parameter integer W = 8,
    parameter integer AW = 2
) (
    input wire clk, rst_n,
    input wire push, pop,
    input wire [W-1:0] din,
    output wire [W-1:0] dout,
    output wire full, empty
);
    reg [W-1:0] mem [0:(1<<AW)-1];
    reg [AW:0] wptr, rptr;
    assign empty = (wptr == rptr);
    assign full = (wptr[AW] != rptr[AW]) && (wptr[AW-1:0] == rptr[AW-1:0]);
    assign dout = mem[rptr[AW-1:0]];
    always @(posedge clk) begin
        if (push && !full) mem[wptr[AW-1:0]] <= din;
    end
    always @(posedge clk) begin
        if (!rst_n) begin
            wptr <= 0; rptr <= 0;
        end else begin
            if (push && !full) wptr <= wptr + 1'b1;
            if (pop && !empty) rptr <= rptr + 1'b1;
        end
    end
endmodule
`default_nettype wire
