`timescale 1ns/1ps
// Integration contract: reset cancels transactions in BOTH core and responders.
module tb_reset;
    reg clk = 0;
    always #10 clk = ~clk;
    reg rst_n = 0;
    reg allow_i = 1, allow_d = 1, release_i = 1, release_d = 1;
    reg ip = 0, dp = 0;
    reg [31:0] saved_i = 0, saved_d = 0, stored = 0;
    reg saved_we = 0;
    wire iq, dq, we, tv, rv;
    wire [31:0] ia, da, wd, tc, tp, tt;
    wire [3:0] ws;
    wire ir = allow_i && !ip;
    wire dr = allow_d && !dp;
    wire iv = ip && release_i;
    wire dv = dp && release_d;
    reg [31:0] instruction;
    integer n, timeout_count = 0;
    rv32i_core dut (
        .clk(clk), .rst_n(rst_n), .imem_req(iq), .imem_addr(ia),
        .imem_req_ready(ir), .imem_rsp_valid(iv), .imem_rsp_data(instruction), .imem_rsp_error(1'b0),
        .dmem_req(dq), .dmem_we(we), .dmem_addr(da), .dmem_wdata(wd), .dmem_wstrb(ws),
        .dmem_req_ready(dr), .dmem_rsp_valid(dv), .dmem_rsp_data(stored), .dmem_rsp_error(1'b0),
        .trap_valid(tv), .trap_cause(tc), .trap_pc(tp), .trap_tval(tt), .retire_valid(rv),
        .retire_pc(), .retire_instr(), .retire_we(), .retire_rd(), .retire_wdata()
    );
    always @* begin
        case (saved_i)
            0: instruction = 32'h40000f93; // addi x31,x0,1024
            4: instruction = 32'h02a00093; // addi x1,x0,42
            8: instruction = 32'h001fa023; // sw x1,0(x31)
            12: instruction = 32'h000fa103; // lw x2,0(x31)
            16: instruction = 32'h00000073;
            default: instruction = 32'h00000013;
        endcase
    end
    always @(posedge clk) begin
        timeout_count <= timeout_count + 1;
        if (timeout_count > 1000) begin $display("FAIL reset timeout"); $finish; end
        if (!rst_n) begin
            ip <= 0; dp <= 0; stored <= 0;
        end else begin
            if (iq && ir) begin ip <= 1; saved_i <= ia; end
            if (iv) ip <= 0;
            if (dq && dr) begin dp <= 1; saved_d <= wd; saved_we <= we; end
            if (dv) begin dp <= 0; if (saved_we) stored <= saved_d; end
        end
    end
    task reset_core;
        begin
            @(negedge clk); rst_n = 0;
            @(negedge clk);
            if (iq || dq || tv || rv || dut.ex_valid || dut.mem_valid || dut.wb_valid || dut.if_valid)
                begin $display("FAIL reset did not clear valid state"); $finish; end
            for (n = 1; n < 32; n = n + 1)
                if (dut.regfile.regs[n] !== 0)
                    begin $display("FAIL register reset"); $finish; end
            rst_n = 1;
        end
    endtask
    initial begin
        allow_i = 0;
        reset_core;
        wait(iq && !ir); // reset a request held under backpressure
        reset_core;
        allow_i = 1; release_i = 0;
        wait(ip); // reset accepted fetch with response outstanding
        reset_core;
        release_i = 1; allow_d = 0;
        wait(dq && !dr); // reset held store request
        reset_core;
        allow_d = 1; release_d = 0;
        wait(dp); // reset accepted store with response outstanding
        reset_core;
        release_d = 1;
        wait(tv);
        @(negedge clk);
        if (tc != 11 || tp != 16 || tt != 0 || stored != 42 || dut.regfile.regs[2] != 42)
            begin $display("FAIL execution after reset"); $finish; end
        // Check active-low reset is synchronous: assertion cannot clear trap until edge.
        rst_n = 0;
        #1;
        if (!tv) begin $display("FAIL asynchronous reset behavior"); $finish; end
        reset_core;
        wait(tv);
        @(negedge clk);
        if (tc != 11 || tp != 16 || stored != 42 || dut.regfile.regs[2] != 42)
            begin $display("FAIL restart after trap"); $finish; end
        $display("PASS reset: held/accepted IMEM, held/accepted DMEM, synchronous trap restart");
        $finish;
    end
endmodule
