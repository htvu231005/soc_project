`timescale 1ns/1ps
module tb_core;
    parameter RESET_VECTOR = 32'h0;
    reg clk = 0;
    always #10 clk = ~clk;
    reg rst_n = 0;
    wire iq, dq, dwe, tv, rv, rwe;
    wire [31:0] ia, da, dw, tc, tp, tt, rp, ri, rw;
    wire [3:0] ds;
    wire [4:0] rd;
    wire ir, dr, iv, dv, ie, de;
    wire [31:0] idata, ddata;
    rv32i_core #(.RESET_VECTOR(RESET_VECTOR)) dut (
        .clk(clk), .rst_n(rst_n),
        .imem_req(iq), .imem_addr(ia), .imem_req_ready(ir),
        .imem_rsp_valid(iv), .imem_rsp_data(idata), .imem_rsp_error(ie),
        .dmem_req(dq), .dmem_we(dwe), .dmem_addr(da), .dmem_wdata(dw), .dmem_wstrb(ds),
        .dmem_req_ready(dr), .dmem_rsp_valid(dv), .dmem_rsp_data(ddata), .dmem_rsp_error(de),
        .trap_valid(tv), .trap_cause(tc), .trap_pc(tp), .trap_tval(tt),
        .retire_valid(rv), .retire_pc(rp), .retire_instr(ri),
        .retire_we(rwe), .retire_rd(rd), .retire_wdata(rw)
    );
    reg [31:0] rom [0:4095];
    reg [7:0] ram [0:4095];
    integer mode, seed, fd, cycles, trap_age, i, lane;
    integer if_delay, df_delay;
    integer cov_fwd_mem, cov_fwd_wb, cov_load, cov_redirect, cov_istall, cov_dstall;
    integer cov_kill, cov_capture, cov_full;
    reg [31:0] rng;
    reg ipending, dpending;
    reg [31:0] saved_ia, saved_da, saved_dw;
    reg saved_we;
    reg [3:0] saved_ds;
    reg [31:0] ifault, dfault;
    reg ihold, dhold;
    reg [31:0] prev_ia, prev_da, prev_dw;
    reg prev_we;
    reg [3:0] prev_ds;
    reg [31:0] saved_tc, saved_tp, saved_tt;
    wire [31:0] read_ia = ipending ? saved_ia : ia;
    wire [31:0] read_da = dpending ? saved_da : da;
    wire [31:0] write_data = dpending ? saved_dw : dw;
    wire [3:0] write_strb = dpending ? saved_ds : ds;
    wire write_en = dpending ? saved_we : dwe;
    // mode 0: same-cycle response; 1: one-cycle response;
    // mode 2: random ready/latency; 3: long MEM waits with fast fetch.
    assign ir = rst_n && !ipending && (mode != 2 || rng[0] || rng[4]);
    assign dr = rst_n && !dpending && (mode < 2 || rng[2]);
    assign iv = rst_n && ((ipending && if_delay == 0) || (mode == 0 && iq && ir));
    assign dv = rst_n && ((dpending && df_delay == 0) || (mode == 0 && dq && dr));
    assign idata = read_ia < 16384 ? rom[read_ia[13:2]] : 32'h0;
    assign ie = (read_ia == ifault) || (read_ia >= 16384);
    assign de = (read_da == dfault) || (read_da >= 4096);
    assign ddata = read_da < 4096 ?
                   {ram[read_da+3], ram[read_da+2], ram[read_da+1], ram[read_da]} : 32'b0;
    initial begin
        mode = 2; seed = 1; ifault = 32'hffffffff; dfault = 32'hffffffff;
        i = $value$plusargs("MODE=%d", mode);
        i = $value$plusargs("SEED=%d", seed);
        i = $value$plusargs("IFAULT=%h", ifault);
        i = $value$plusargs("DFAULT=%h", dfault);
        for (i = 0; i < 4096; i = i + 1) begin
            rom[i] = 32'h00000013;
            ram[i] = (i * 37 + 11) & 255;
        end
        $readmemh("program.hex", rom);
        fd = $fopen("trace.log", "w");
        if (fd == 0) begin $display("FAIL: cannot open trace"); $finish; end
        repeat (4) @(negedge clk);
        rst_n = 1;
    end
    task fail;
        input [511:0] reason;
        begin
            $display("FAIL cycle %0d: %0s", cycles, reason);
            $fdisplay(fd, "FAIL %0s", reason);
            $fclose(fd); $finish;
        end
    endtask
    always @(posedge clk) begin
        if (!rst_n) begin
            rng <= seed == 0 ? 32'd1 : seed;
            ipending <= 0; dpending <= 0; if_delay <= 0; df_delay <= 0;
            saved_ia <= 0; saved_da <= 0; saved_dw <= 0; saved_we <= 0; saved_ds <= 0;
            ihold <= 0; dhold <= 0;
            cycles <= 0; trap_age <= 0;
            cov_fwd_mem <= 0; cov_fwd_wb <= 0; cov_load <= 0; cov_redirect <= 0;
            cov_istall <= 0; cov_dstall <= 0; cov_kill <= 0; cov_capture <= 0; cov_full <= 0;
        end else begin
            cycles <= cycles + 1;
            rng <= {rng[30:0], rng[31] ^ rng[21] ^ rng[1] ^ rng[0]};
            if (cycles > 100000) fail("timeout");
            if (ihold && (!iq || ia !== prev_ia)) fail("instruction request changed under backpressure");
            if (dhold && (!dq || da !== prev_da || dw !== prev_dw || ds !== prev_ds || dwe !== prev_we))
                fail("data request changed under backpressure");
            ihold <= iq && !ir; prev_ia <= ia;
            dhold <= dq && !dr; prev_da <= da; prev_dw <= dw; prev_ds <= ds; prev_we <= dwe;
            if (iq && ipending) fail("duplicate instruction request while outstanding");
            if (dq && dpending) fail("duplicate data request while outstanding");
            if (dq && da[1:0] != 0) fail("unaligned bus word address");
            if (dq && !dwe && ds != 0) fail("read has write strobes");
            if (dut.load_hazard) cov_load <= cov_load + 1;
            if (dut.redirect) cov_redirect <= cov_redirect + 1;
            if (iq && !ir) cov_istall <= cov_istall + 1;
            if (dq && !dr) cov_dstall <= cov_dstall + 1;
            if (dut.fetch.killed && iv) cov_kill <= cov_kill + 1;
            if (dut.ex_valid && dut.mem_valid && dut.if_valid) cov_full <= cov_full + 1;
            if (dut.ex_valid && dut.mem_valid && dut.mem_we && !dut.mem_load && dut.mem_rd != 0 &&
                ((dut.ex_use1 && dut.ex_rs1 == dut.mem_rd) || (dut.ex_use2 && dut.ex_rs2 == dut.mem_rd)))
                cov_fwd_mem <= cov_fwd_mem + 1;
            if (dut.ex_valid && dut.wb_valid && dut.wb_we && dut.wb_rd != 0 &&
                ((dut.ex_use1 && dut.ex_rs1 == dut.wb_rd) || (dut.ex_use2 && dut.ex_rs2 == dut.wb_rd))) begin
                cov_fwd_wb <= cov_fwd_wb + 1;
                if (!dut.ex_fire) cov_capture <= cov_capture + 1;
            end
            if (iq && ir && !iv) begin
                ipending <= 1; saved_ia <= ia;
                if_delay <= mode == 2 ? {28'b0, rng[7:4]} : 0;
            end
            if (ipending && if_delay > 0) if_delay <= if_delay - 1;
            if (iv) ipending <= 0;
            if (dq && dr) begin
                $fdisplay(fd, "D %08x %01x %08x %01x", da, dwe, dwe ? dw : 32'b0, ds);
                if (!dv) begin
                    dpending <= 1; saved_da <= da; saved_dw <= dw;
                    saved_we <= dwe; saved_ds <= ds;
                    df_delay <= mode == 3 ? 40 : mode == 2 ? {28'b0, rng[11:8]} : 0;
                end
            end
            if (dpending && df_delay > 0) df_delay <= df_delay - 1;
            if (dv) begin
                dpending <= 0;
                if (write_en && !de) begin
                    for (lane = 0; lane < 4; lane = lane + 1)
                        if (write_strb[lane]) ram[read_da+lane] <= write_data >> (8*lane);
                end
            end
        end
    end
    // Observe registered trace after the active clock edge, without races.
    always @(negedge clk) begin
        if (rst_n) begin
            if (rv) begin
                if (trap_age > 0) fail("retired instruction after trap");
                $fdisplay(fd, "R %08x %08x %01x %02x %08x", rp, ri, rwe, rd, rw);
            end
            if (tv) begin
                if (trap_age == 0) begin
                    $fdisplay(fd, "T %08x %08x %08x", tc, tp, tt);
                    saved_tc = tc; saved_tp = tp; saved_tt = tt;
                end else if (tc !== saved_tc || tp !== saved_tp || tt !== saved_tt)
                    fail("trap outputs not sticky");
                if (dq) fail("data request after trap");
                trap_age = trap_age + 1;
                if (trap_age == 64) begin
                    if (ipending || iq || dpending) fail("outstanding request not drained");
                    for (i = 1; i < 32; i = i + 1)
                        $fdisplay(fd, "G %02x %08x", i, dut.regfile.regs[i]);
                    for (i = 0; i < 4096; i = i + 1)
                        $fdisplay(fd, "M %04x %02x", i, ram[i]);
                    $fdisplay(fd, "C %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d",
                              cycles, cov_fwd_mem, cov_fwd_wb, cov_load, cov_redirect,
                              cov_istall, cov_dstall, cov_kill, cov_capture, cov_full);
                    $fdisplay(fd, "PASS");
                    $fclose(fd); $display("PASS cycles=%0d", cycles); $finish;
                end
            end
        end
    end
endmodule
