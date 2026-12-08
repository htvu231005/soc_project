`include "rv32i_defs.vh"
module rv32i_decode (
    input wire [31:0] instr,
    output wire [4:0] rs1, rs2, rd,
    output reg use_rs1, use_rs2, reg_write,
    output reg [31:0] imm,
    output reg [3:0] alu_op,
    output reg src_pc, src_imm, load, store, branch, jal, jalr,
    output wire [2:0] funct3,
    output reg illegal, ecall, ebreak
);
    wire [6:0] opcode = instr[6:0];
    wire [6:0] funct7 = instr[31:25];
    assign rs1 = instr[19:15];
    assign rs2 = instr[24:20];
    assign rd = instr[11:7];
    assign funct3 = instr[14:12];
    always @* begin
        use_rs1 = 0; use_rs2 = 0; reg_write = 0;
        imm = 0; alu_op = `ALU_ADD;
        src_pc = 0; src_imm = 0; load = 0; store = 0;
        branch = 0; jal = 0; jalr = 0;
        illegal = 0; ecall = 0; ebreak = 0;
        case (opcode)
            7'b0110011: begin
                use_rs1 = 1; use_rs2 = 1; reg_write = 1;
                case (funct3)
                    0: begin
                        if (funct7 == 0) alu_op = `ALU_ADD;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SUB;
                        else illegal = 1;
                    end
                    1: begin alu_op = `ALU_SLL; illegal = (funct7 != 0); end
                    2: begin alu_op = `ALU_SLT; illegal = (funct7 != 0); end
                    3: begin alu_op = `ALU_SLTU; illegal = (funct7 != 0); end
                    4: begin alu_op = `ALU_XOR; illegal = (funct7 != 0); end
                    5: begin
                        if (funct7 == 0) alu_op = `ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA;
                        else illegal = 1;
                    end
                    6: begin alu_op = `ALU_OR; illegal = (funct7 != 0); end
                    7: begin alu_op = `ALU_AND; illegal = (funct7 != 0); end
                    default: illegal = 1;
                endcase
            end
            7'b0010011: begin
                use_rs1 = 1; reg_write = 1; src_imm = 1;
                imm = {{20{instr[31]}}, instr[31:20]};
                case (funct3)
                    0: alu_op = `ALU_ADD;
                    2: alu_op = `ALU_SLT;
                    3: alu_op = `ALU_SLTU;
                    4: alu_op = `ALU_XOR;
                    6: alu_op = `ALU_OR;
                    7: alu_op = `ALU_AND;
                    1: begin alu_op = `ALU_SLL; illegal = (funct7 != 0); end
                    5: begin
                        if (funct7 == 0) alu_op = `ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA;
                        else illegal = 1;
                    end
                    default: illegal = 1;
                endcase
            end
            7'b0000011: begin
                use_rs1 = 1; reg_write = 1; src_imm = 1; load = 1;
                imm = {{20{instr[31]}}, instr[31:20]};
                case (funct3)
                    0,1,2,4,5: illegal = 0;
                    default: illegal = 1;
                endcase
            end
            7'b0100011: begin
                use_rs1 = 1; use_rs2 = 1; src_imm = 1; store = 1;
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
                case (funct3)
                    0,1,2: illegal = 0;
                    default: illegal = 1;
                endcase
            end
            7'b1100011: begin
                use_rs1 = 1; use_rs2 = 1; branch = 1;
                imm = {{19{instr[31]}}, instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};
                case (funct3)
                    0,1,4,5,6,7: illegal = 0;
                    default: illegal = 1;
                endcase
            end
            7'b1101111: begin
                jal = 1; reg_write = 1;
                imm = {{11{instr[31]}}, instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};
            end
            7'b1100111: begin
                use_rs1 = 1; jalr = 1; reg_write = 1;
                imm = {{20{instr[31]}}, instr[31:20]};
                illegal = (funct3 != 0);
            end
            7'b0110111: begin
                reg_write = 1; src_imm = 1; alu_op = `ALU_COPY;
                imm = {instr[31:12], 12'b0};
            end
            7'b0010111: begin
                reg_write = 1; src_imm = 1; src_pc = 1;
                imm = {instr[31:12], 12'b0};
            end
            // All fences serialize behind MEM. Ignore fm/rd/rs1 per RV32I.
            7'b0001111: illegal = (funct3 != 0);
            7'b1110011: begin
                if (instr == 32'h00000073) ecall = 1;
                else if (instr == 32'h00100073) ebreak = 1;
                else illegal = 1;
            end
            default: illegal = 1;
        endcase
    end
endmodule
