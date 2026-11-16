// One request slot, one outstanding transaction, one IF/ID response slot.
// Once presented, a request remains stable even if a redirect kills it.
module rv32i_fetch #(
    parameter [31:0] RESET_VECTOR = 32'h00000000
) (
    input wire clk, rst_n,
    input wire stop, flush,
    input wire [31:0] redirect_pc,
    output wire imem_req,
    output wire [31:0] imem_addr,
    input wire imem_req_ready, imem_rsp_valid,
    input wire [31:0] imem_rsp_data,
    input wire imem_rsp_error,
    output reg valid,
    input wire ready,
    output reg [31:0] pc, instr,
    output reg access_fault, misaligned
);
    reg [31:0] next_pc, request_pc;
    reg request_active, pending, killed;
    wire accept = imem_req && imem_req_ready;
    wire response = imem_rsp_valid && (pending || accept);
    assign imem_req = request_active;
    assign imem_addr = request_pc;
    always @(posedge clk) begin
        if (!rst_n) begin
            next_pc <= RESET_VECTOR; request_pc <= RESET_VECTOR;
            request_active <= 0; pending <= 0; killed <= 0;
            valid <= 0; pc <= 0; instr <= 0;
            access_fault <= 0; misaligned <= 0;
        end else begin
            if (valid && ready) valid <= 0;
            if (accept) begin request_active <= 0; pending <= 1; end
            if (response) begin
                pending <= 0;
                killed <= 0;
                if (!killed && !flush && !stop) begin
                    valid <= 1; pc <= request_pc; instr <= imem_rsp_data;
                    access_fault <= imem_rsp_error; misaligned <= 0;
                end
            end
            if (!request_active && !pending && (!valid || ready) && !stop && !flush) begin
                if (next_pc[1:0] != 0) begin
                    valid <= 1; pc <= next_pc; instr <= 0;
                    access_fault <= 0; misaligned <= 1;
                end else begin
                    request_active <= 1; request_pc <= next_pc;
                    next_pc <= next_pc + 32'd4; killed <= 0;
                end
            end
            if (flush || stop) begin
                valid <= 0;
                if ((request_active || pending) && !response) killed <= 1;
                if (flush) next_pc <= redirect_pc;
            end
        end
    end
endmodule
