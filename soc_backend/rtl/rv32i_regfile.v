module rv32i_regfile (
    input wire clk, rst_n,
    input wire we,
    input wire [4:0] waddr, raddr1, raddr2,
    input wire [31:0] wdata,
    output wire [31:0] rdata1, rdata2
);
    reg [31:0] regs [1:31];
    integer i;
    always @(posedge clk) begin
        if (!rst_n) begin
            for (i = 1; i < 32; i = i + 1) regs[i] <= 32'b0;
        end else if (we && waddr != 0) regs[waddr] <= wdata;
    end
    // Explicit WB -> ID bypass, independent of inferred storage semantics.
    assign rdata1 = (raddr1 == 0) ? 32'b0 :
                    ((we && waddr == raddr1) ? wdata : regs[raddr1]);
    assign rdata2 = (raddr2 == 0) ? 32'b0 :
                    ((we && waddr == raddr2) ? wdata : regs[raddr2]);
endmodule
