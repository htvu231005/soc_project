`timescale 1ns/1ps
// Functional coverage of the RV32I core, bound into every rv32i_core instance
// (SoC firmware runs and the core's own regression). The bind sits in
// rv32i_fcov_bind, which must be loaded as an extra top (vsim work.rv32i_fcov_bind):
// a bind at compilation-unit scope is not elaborated by Questa on its own.
// The covergroups live in a class in a package, so every testbench shares one
// covergroup type and vcover merges them (covergroups declared in the module
// become a separate type per top-level hierarchy).

package rv32i_fcov_pkg;
    typedef enum int {
        LUI, AUIPC, JAL, JALR, BEQ, BNE, BLT, BGE, BLTU, BGEU,
        LB, LH, LW, LBU, LHU, SB, SH, SW,
        ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI,
        ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND, FENCE, OTHER
    } insn_e;

    function automatic insn_e classify(logic [31:0] i);
        logic [2:0] f3 = i[14:12];
        logic f7 = i[30];
        case (i[6:0])
            7'b0110111: return LUI;
            7'b0010111: return AUIPC;
            7'b1101111: return JAL;
            7'b1100111: return JALR;
            7'b1100011: case (f3) 0: return BEQ; 1: return BNE; 4: return BLT; 5: return BGE;
                                  6: return BLTU; 7: return BGEU; default: return OTHER; endcase
            7'b0000011: case (f3) 0: return LB; 1: return LH; 2: return LW; 4: return LBU;
                                  5: return LHU; default: return OTHER; endcase
            7'b0100011: case (f3) 0: return SB; 1: return SH; 2: return SW; default: return OTHER; endcase
            7'b0010011: case (f3) 0: return ADDI; 2: return SLTI; 3: return SLTIU; 4: return XORI;
                                  6: return ORI; 7: return ANDI; 1: return SLLI;
                                  5: return f7 ? SRAI : SRLI; default: return OTHER; endcase
            7'b0110011: case (f3) 0: return f7 ? SUB : ADD; 1: return SLL; 2: return SLT; 3: return SLTU;
                                  4: return XOR; 5: return f7 ? SRA : SRL; 6: return OR; 7: return AND;
                                  default: return OTHER; endcase
            7'b0001111: return FENCE;
            default: return OTHER;
        endcase
    endfunction

    class rv32i_fcov_cg;
        covergroup cg_rv32i_insn with function sample(insn_e insn, bit rd_check, bit rd_x0);
            option.per_instance = 0;
            cp_insn: coverpoint insn {
                bins insn[] = {[LUI:FENCE]};
                ignore_bins other = {OTHER};     // illegal encodings never retire
            }
            cp_rd_x0: coverpoint rd_x0 iff (rd_check) { bins rd_x0 = {1}; bins rd_other = {0}; }
        endgroup

        covergroup cg_rv32i_branch with function sample(bit [2:0] f3, bit taken);
            option.per_instance = 0;
            cp_f3: coverpoint f3 { bins beq = {0}; bins bne = {1}; bins blt = {4}; bins bge = {5};
                                   bins bltu = {6}; bins bgeu = {7}; }
            cp_taken: coverpoint taken;
            x_branch: cross cp_f3, cp_taken;
        endgroup

        covergroup cg_rv32i_trap with function sample(bit [31:0] cause);
            option.per_instance = 0;
            cp_cause: coverpoint cause {
                bins inst_misaligned = {0}; bins inst_fault = {1}; bins illegal = {2}; bins ebreak = {3};
                bins load_misaligned = {4}; bins load_fault = {5}; bins store_misaligned = {6};
                bins store_fault = {7}; bins ecall = {11};
            }
        endgroup

        covergroup cg_rv32i_pipe with function sample(bit load_use, bit redirect, bit fwd_mem, bit fwd_wb,
                                                      bit killed, bit imem_stall, bit dmem_stall, bit dmem_wait);
            option.per_instance = 0;
            cp_load_use: coverpoint load_use { bins hit = {1}; }
            cp_redirect: coverpoint redirect { bins hit = {1}; }
            cp_fwd_mem: coverpoint fwd_mem { bins hit = {1}; }
            cp_fwd_wb: coverpoint fwd_wb { bins hit = {1}; }
            cp_killed: coverpoint killed { bins hit = {1}; }
            cp_imem_stall: coverpoint imem_stall { bins hit = {1}; }
            cp_dmem_stall: coverpoint dmem_stall { bins hit = {1}; }
            cp_dmem_wait: coverpoint dmem_wait { bins hit = {1}; }
        endgroup

        function new();
            cg_rv32i_insn = new();
            cg_rv32i_branch = new();
            cg_rv32i_trap = new();
            cg_rv32i_pipe = new();
        endfunction
    endclass
endpackage

module rv32i_fcov (
    input logic        clk, rst_n,
    input logic        retire_valid,
    input logic [31:0] retire_instr,
    input logic        trap_valid,
    input logic [31:0] trap_cause,
    input logic        br_eval, br_taken,
    input logic [2:0]  br_funct3,
    input logic        load_hazard, redirect, fwd_mem, fwd_wb, killed_rsp,
    input logic        imem_stall, dmem_stall, dmem_wait
);
    import rv32i_fcov_pkg::*;
    rv32i_fcov_cg cov = new();
    logic trap_q;
    always @(posedge clk) begin
        trap_q <= rst_n && trap_valid;
        if (rst_n) begin
            if (retire_valid) begin
                automatic insn_e c = classify(retire_instr);
                cov.cg_rv32i_insn.sample(c, c inside {[ADDI:AND], LUI, AUIPC, JAL, JALR},
                                         retire_instr[11:7] == 0);
            end
            if (br_eval) cov.cg_rv32i_branch.sample(br_funct3, br_taken);
            if (trap_valid && !trap_q) cov.cg_rv32i_trap.sample(trap_cause);
            cov.cg_rv32i_pipe.sample(load_hazard, redirect, fwd_mem, fwd_wb, killed_rsp,
                                     imem_stall, dmem_stall, dmem_wait);
        end
    end
endmodule

module rv32i_fcov_bind;
bind rv32i_core rv32i_fcov u_fcov (
    .clk(clk), .rst_n(rst_n),
    .retire_valid(retire_valid), .retire_instr(retire_instr),
    .trap_valid(trap_valid), .trap_cause(trap_cause),
    .br_eval(ex_fire && ex_branch), .br_taken(branch_taken), .br_funct3(ex_funct3),
    .load_hazard(load_hazard), .redirect(redirect),
    .fwd_mem(ex_valid && mem_valid && mem_we && !mem_load && !mem_exc && mem_rd != 0 &&
             ((ex_use1 && ex_rs1 == mem_rd) || (ex_use2 && ex_rs2 == mem_rd))),
    .fwd_wb(ex_valid && wb_valid && wb_we && wb_rd != 0 &&
            ((ex_use1 && ex_rs1 == wb_rd) || (ex_use2 && ex_rs2 == wb_rd))),
    .killed_rsp(fetch.killed && imem_rsp_valid),
    .imem_stall(imem_req && !imem_req_ready),
    .dmem_stall(dmem_req && !dmem_req_ready),
    .dmem_wait(mem_sent && !dmem_rsp_valid)
);
endmodule
