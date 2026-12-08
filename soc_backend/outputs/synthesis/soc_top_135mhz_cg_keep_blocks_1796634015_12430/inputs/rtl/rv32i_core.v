`include "rv32i_defs.vh"
module rv32i_core #(
    parameter [31:0] RESET_VECTOR = 32'h00000000
) (
    input wire clk, rst_n,
    output wire imem_req,
    output wire [31:0] imem_addr,
    input wire imem_req_ready, imem_rsp_valid,
    input wire [31:0] imem_rsp_data,
    input wire imem_rsp_error,
    output wire dmem_req, dmem_we,
    output wire [31:0] dmem_addr, dmem_wdata,
    output wire [3:0] dmem_wstrb,
    input wire dmem_req_ready, dmem_rsp_valid,
    input wire [31:0] dmem_rsp_data,
    input wire dmem_rsp_error,
    // Sticky, precise execution-environment trap; reset is the only resume.
    output reg trap_valid,
    output reg [31:0] trap_cause, trap_pc, trap_tval,
    // Registered architectural retirement trace, useful to SoC verification.
    output reg retire_valid,
    output reg [31:0] retire_pc, retire_instr,
    output reg retire_we,
    output reg [4:0] retire_rd,
    output reg [31:0] retire_wdata
);
    wire if_valid, if_ready, if_fault, if_misaligned;
    wire [31:0] if_pc, if_instr;
    wire redirect, trap_event;
    wire [31:0] branch_target;
    rv32i_fetch #(.RESET_VECTOR(RESET_VECTOR)) fetch (
        .clk(clk), .rst_n(rst_n), .stop(trap_valid),
        .flush(redirect || trap_event), .redirect_pc(branch_target),
        .imem_req(imem_req), .imem_addr(imem_addr),
        .imem_req_ready(imem_req_ready), .imem_rsp_valid(imem_rsp_valid),
        .imem_rsp_data(imem_rsp_data), .imem_rsp_error(imem_rsp_error),
        .valid(if_valid), .ready(if_ready), .pc(if_pc), .instr(if_instr),
        .access_fault(if_fault), .misaligned(if_misaligned)
    );

    wire [4:0] dec_rs1, dec_rs2, dec_rd;
    wire dec_use1, dec_use2, dec_we, dec_pc, dec_imm_sel;
    wire dec_load, dec_store, dec_branch, dec_jal, dec_jalr;
    wire dec_illegal, dec_ecall, dec_ebreak;
    wire [31:0] dec_imm, rf_a, rf_b;
    wire [3:0] dec_alu;
    wire [2:0] dec_funct3;
    rv32i_decode decoder (
        .instr(if_instr), .rs1(dec_rs1), .rs2(dec_rs2), .rd(dec_rd),
        .use_rs1(dec_use1), .use_rs2(dec_use2), .reg_write(dec_we),
        .imm(dec_imm), .alu_op(dec_alu), .src_pc(dec_pc), .src_imm(dec_imm_sel),
        .load(dec_load), .store(dec_store), .branch(dec_branch),
        .jal(dec_jal), .jalr(dec_jalr), .funct3(dec_funct3),
        .illegal(dec_illegal), .ecall(dec_ecall), .ebreak(dec_ebreak)
    );

    // ID/EX
    reg ex_valid;
    reg [31:0] ex_pc, ex_instr, ex_a, ex_b, ex_imm;
    reg [4:0] ex_rs1, ex_rs2, ex_rd;
    reg ex_use1, ex_use2, ex_we, ex_src_pc, ex_src_imm;
    reg [3:0] ex_alu;
    reg [2:0] ex_funct3;
    reg ex_load, ex_store, ex_branch, ex_jal, ex_jalr;
    reg ex_exc;
    reg [31:0] ex_cause, ex_tval;
    // EX/MEM
    reg mem_valid;
    reg [31:0] mem_pc, mem_instr, mem_result, mem_store_data;
    reg [4:0] mem_rd;
    reg mem_we, mem_load, mem_store, mem_exc;
    reg [2:0] mem_funct3;
    reg [31:0] mem_cause, mem_tval;
    reg mem_sent;
    // MEM/WB. WB always consumes its valid slot exactly once.
    reg wb_valid;
    reg [31:0] wb_pc, wb_instr, wb_result;
    reg [4:0] wb_rd;
    reg wb_we;
    wire rf_we = wb_valid && wb_we && !trap_valid;
    rv32i_regfile regfile (
        .clk(clk), .rst_n(rst_n), .we(rf_we), .waddr(wb_rd), .wdata(wb_result),
        .raddr1(dec_rs1), .raddr2(dec_rs2), .rdata1(rf_a), .rdata2(rf_b)
    );

    // The newest older writer wins. A pending load can never forward its address.
    reg [31:0] forward_a, forward_b;
    always @* begin
        forward_a = ex_a; forward_b = ex_b;
        if (wb_valid && wb_we && wb_rd != 0) begin
            if (ex_use1 && ex_rs1 == wb_rd) forward_a = wb_result;
            if (ex_use2 && ex_rs2 == wb_rd) forward_b = wb_result;
        end
        if (mem_valid && mem_we && !mem_load && !mem_exc && mem_rd != 0) begin
            if (ex_use1 && ex_rs1 == mem_rd) forward_a = mem_result;
            if (ex_use2 && ex_rs2 == mem_rd) forward_b = mem_result;
        end
    end
    wire load_hazard = ex_valid && mem_valid && mem_load && mem_rd != 0 &&
                       ((ex_use1 && ex_rs1 == mem_rd) ||
                        (ex_use2 && ex_rs2 == mem_rd));
    wire [31:0] alu_a = ex_src_pc ? ex_pc : forward_a;
    wire [31:0] alu_b = ex_src_imm ? ex_imm : forward_b;
    wire [31:0] alu_result;
    rv32i_alu alu (.a(alu_a), .b(alu_b), .op(ex_alu), .result(alu_result));
    reg branch_taken;
    always @* begin
        case (ex_funct3)
            0: branch_taken = (forward_a == forward_b);
            1: branch_taken = (forward_a != forward_b);
            4: branch_taken = ($signed(forward_a) < $signed(forward_b));
            5: branch_taken = ($signed(forward_a) >= $signed(forward_b));
            6: branch_taken = (forward_a < forward_b);
            7: branch_taken = (forward_a >= forward_b);
            default: branch_taken = 0;
        endcase
    end
    wire control_taken = ex_jal || ex_jalr || (ex_branch && branch_taken);
    wire [31:0] jalr_sum = forward_a + ex_imm;
    assign branch_target = ex_jalr ? {jalr_sum[31:1], 1'b0} : ex_pc + ex_imm;
    wire data_misaligned = (ex_load || ex_store) &&
                           (((ex_funct3[1:0] == 1) && alu_result[0]) ||
                            ((ex_funct3[1:0] == 2) && (alu_result[1:0] != 0)));
    reg execute_exc;
    reg [31:0] execute_cause, execute_tval;
    always @* begin
        execute_exc = ex_exc; execute_cause = ex_cause; execute_tval = ex_tval;
        if (!ex_exc) begin
            if (control_taken && branch_target[1:0] != 0) begin
                execute_exc = 1; execute_cause = 0; execute_tval = branch_target;
            end else if (data_misaligned) begin
                execute_exc = 1; execute_cause = ex_store ? 32'd6 : 32'd4;
                execute_tval = alu_result;
            end
        end
    end

    // Data port addresses are byte addresses of aligned 32-bit bus words.
    // Effective low bits remain in mem_result for lane extraction and trap tval.
    assign dmem_req = mem_valid && (mem_load || mem_store) &&
                      !mem_exc && !mem_sent && !trap_valid;
    assign dmem_we = mem_store;
    assign dmem_addr = {mem_result[31:2], 2'b00};
    assign dmem_wdata = mem_store_data << {mem_result[1:0], 3'b000};
    assign dmem_wstrb = !mem_store ? 4'b0000 :
                        (mem_funct3 == 0 ? (4'b0001 << mem_result[1:0]) :
                         mem_funct3 == 1 ? (4'b0011 << mem_result[1:0]) : 4'b1111);
    wire mem_accept = dmem_req && dmem_req_ready;
    wire mem_response = dmem_rsp_valid && (mem_sent || mem_accept);
    wire mem_done = mem_exc || !(mem_load || mem_store) || mem_response;
    wire mem_fire = mem_valid && mem_done && !trap_valid;
    wire mem_fault = mem_exc || ((mem_load || mem_store) && mem_response && dmem_rsp_error);
    assign trap_event = mem_fire && mem_fault;
    wire mem_ready = !mem_valid || mem_fire;
    wire ex_fire = ex_valid && mem_ready && !load_hazard && !trap_event && !trap_valid;
    assign redirect = ex_fire && control_taken && !execute_exc;
    assign if_ready = (!ex_valid || ex_fire) && !redirect && !trap_event && !trap_valid;
    wire [31:0] shifted_load = dmem_rsp_data >> {mem_result[1:0], 3'b000};
    reg [31:0] load_result;
    always @* begin
        case (mem_funct3)
            0: load_result = {{24{shifted_load[7]}}, shifted_load[7:0]};
            1: load_result = {{16{shifted_load[15]}}, shifted_load[15:0]};
            2: load_result = shifted_load;
            4: load_result = {24'b0, shifted_load[7:0]};
            5: load_result = {16'b0, shifted_load[15:0]};
            default: load_result = 0;
        endcase
    end

    // Priority for each valid slot: reset > trap/redirect flush > advance > hold.
    always @(posedge clk) begin
        if (!rst_n) begin
            ex_valid <= 0; ex_pc <= 0; ex_instr <= 0; ex_a <= 0; ex_b <= 0;
            ex_imm <= 0; ex_rs1 <= 0; ex_rs2 <= 0; ex_rd <= 0;
            ex_use1 <= 0; ex_use2 <= 0; ex_we <= 0; ex_src_pc <= 0; ex_src_imm <= 0;
            ex_alu <= 0; ex_funct3 <= 0; ex_load <= 0; ex_store <= 0;
            ex_branch <= 0; ex_jal <= 0; ex_jalr <= 0;
            ex_exc <= 0; ex_cause <= 0; ex_tval <= 0;
        end else if (trap_event || trap_valid || redirect) begin
            ex_valid <= 0;
        end else if (if_ready) begin
            ex_valid <= if_valid;
            if (if_valid) begin
                ex_pc <= if_pc; ex_instr <= if_instr; ex_a <= rf_a; ex_b <= rf_b;
                ex_imm <= dec_imm; ex_rs1 <= dec_rs1; ex_rs2 <= dec_rs2; ex_rd <= dec_rd;
                ex_use1 <= dec_use1; ex_use2 <= dec_use2; ex_we <= dec_we;
                ex_src_pc <= dec_pc; ex_src_imm <= dec_imm_sel; ex_alu <= dec_alu;
                ex_funct3 <= dec_funct3; ex_load <= dec_load; ex_store <= dec_store;
                ex_branch <= dec_branch; ex_jal <= dec_jal; ex_jalr <= dec_jalr;
                ex_exc <= if_misaligned || if_fault || dec_illegal || dec_ecall || dec_ebreak;
                if (if_misaligned) begin ex_cause <= 0; ex_tval <= if_pc; end
                else if (if_fault) begin ex_cause <= 1; ex_tval <= if_pc; end
                else if (dec_illegal) begin ex_cause <= 2; ex_tval <= if_instr; end
                else if (dec_ebreak) begin ex_cause <= 3; ex_tval <= if_pc; end
                else begin ex_cause <= 11; ex_tval <= 0; end
            end
        end else if (ex_valid) begin
            // A forwarding source can retire while MEM stalls EX. Preserve it.
            ex_a <= forward_a; ex_b <= forward_b;
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            mem_valid <= 0; mem_pc <= 0; mem_instr <= 0; mem_result <= 0;
            mem_store_data <= 0; mem_rd <= 0; mem_we <= 0; mem_load <= 0;
            mem_store <= 0; mem_exc <= 0; mem_funct3 <= 0; mem_cause <= 0;
            mem_tval <= 0; mem_sent <= 0;
        end else if (trap_event || trap_valid) begin
            mem_valid <= 0; mem_sent <= 0;
        end else if (mem_ready) begin
            mem_valid <= ex_fire; mem_sent <= 0;
            if (ex_fire) begin
                mem_pc <= ex_pc; mem_instr <= ex_instr;
                mem_result <= (ex_jal || ex_jalr) ? ex_pc + 32'd4 : alu_result;
                mem_store_data <= forward_b; mem_rd <= ex_rd; mem_we <= ex_we;
                mem_load <= ex_load; mem_store <= ex_store; mem_funct3 <= ex_funct3;
                mem_exc <= execute_exc; mem_cause <= execute_cause; mem_tval <= execute_tval;
            end
        end else if (mem_accept) mem_sent <= 1;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            wb_valid <= 0; wb_pc <= 0; wb_instr <= 0; wb_result <= 0;
            wb_rd <= 0; wb_we <= 0;
            trap_valid <= 0; trap_cause <= 0; trap_pc <= 0; trap_tval <= 0;
            retire_valid <= 0; retire_pc <= 0; retire_instr <= 0;
            retire_we <= 0; retire_rd <= 0; retire_wdata <= 0;
        end else begin
            retire_valid <= wb_valid && !trap_valid;
            retire_pc <= wb_pc; retire_instr <= wb_instr;
            retire_we <= wb_we && wb_rd != 0;
            retire_rd <= (wb_we && wb_rd != 0) ? wb_rd : 5'b0;
            retire_wdata <= (wb_we && wb_rd != 0) ? wb_result : 32'b0;
            wb_valid <= mem_fire && !mem_fault;
            if (mem_fire && !mem_fault) begin
                wb_pc <= mem_pc; wb_instr <= mem_instr; wb_rd <= mem_rd;
                wb_we <= mem_we; wb_result <= mem_load ? load_result : mem_result;
            end
            if (trap_event) begin
                trap_valid <= 1; trap_pc <= mem_pc;
                trap_cause <= mem_exc ? mem_cause : (mem_store ? 32'd7 : 32'd5);
                trap_tval <= mem_exc ? mem_tval : mem_result;
            end
        end
    end
endmodule
