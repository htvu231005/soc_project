`timescale 1ns/1ps
// SoC testbench. Firmware is preloaded into the SRAM model (+SRAM_INIT=...).
// A program reports through the UART ("PASS\n" or "FAIL ...") and ends with
// ECALL, which halts the core (cpu_halt).
// Plusargs:
//   +SRAM_INIT=<hex>   firmware image, preloaded by soc_sram_wrap into the macros
//   +UART_DIV=<n>      bit time used by the UART monitor (firmware sets the same)
//   +UART_LOOPBACK     connect uart_tx back to uart_rx
//   +EXPECT_CAUSE=<n>  expected trap cause (default 11 = ECALL, needs "PASS")
//   +EXPECT_TVAL=<hex> expected trap value, checked when given
//   +TIMEOUT=<cycles>  default 3000000
//   +UART_RX_DRIVE     drive uart_rx from the testbench once firmware sets GPIO 0:
//                      32 frames (16 nominal back to back, 8 at -3 %, 8 at +3 %
//                      baud); after GPIO 1 a frame with its stop bit held
//                      low, then 0x5A
//   +IRQ_TO_GPIO       feed {accel irq, timer irq} into gpio_in[15:14] (RTL only)
//   +RESET_EVERY=<n> +RESET_COUNT=<k>  assert rst_n asynchronously k times while
//                      the program runs, n cycles apart; odd pulses are 6 ns
//                      (shorter than a clock), even ones last 3 cycles
// Define GATE_SIM for netlist simulation: hierarchical probes are then removed
// and only pins are checked (trap-cause tests need RTL).
module tb_soc;
    localparam integer GPIO_W = 16;
    localparam [GPIO_W-1:0] GPIO_PATTERN = 16'h5AA5;   // level on pins not driven by the SoC

    reg clk = 1'b0;
    always #10 clk = ~clk;                             // 50 MHz
    reg rst_n = 1'b0;

    wire uart_tx, uart_rx, cpu_halt;
    wire [GPIO_W-1:0] gpio_in, gpio_out, gpio_oe;
    reg loopback, irq_to_gpio;
    reg tb_rx_line = 1'b1;
    assign uart_rx = loopback ? uart_tx : tb_rx_line;
    wire [1:0] irq_mirror;
`ifndef GATE_SIM
    assign irq_mirror = {dut.accel_irq, dut.timer_irq};
`else
    assign irq_mirror = 2'b00;
`endif
    wire [GPIO_W-1:0] gpio_loop = (gpio_oe & gpio_out) | (~gpio_oe & GPIO_PATTERN);
    assign gpio_in = irq_to_gpio ? {irq_mirror, gpio_loop[GPIO_W-3:0]} : gpio_loop;

    soc_top #(.GPIO_W(GPIO_W)) dut (
        .clk(clk), .rst_n(rst_n), .uart_tx(uart_tx), .uart_rx(uart_rx),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_oe(gpio_oe), .cpu_halt(cpu_halt)
    );

    integer uart_div, timeout, expect_cause, cycles, halt_cycle, idle;
    reg [31:0] expect_tval;
    reg check_tval;
    reg [8*8-1:0] tail;
    reg pass_seen, fail_seen;
    reg [7:0] ch;
    integer bitn, nchars;

    initial begin
        if (!$value$plusargs("UART_DIV=%d", uart_div)) uart_div = 16;
        if (!$value$plusargs("TIMEOUT=%d", timeout)) timeout = 3000000;
        if (!$value$plusargs("EXPECT_CAUSE=%d", expect_cause)) expect_cause = 11;
        check_tval = $value$plusargs("EXPECT_TVAL=%h", expect_tval);
        loopback = $test$plusargs("UART_LOOPBACK");
        irq_to_gpio = $test$plusargs("IRQ_TO_GPIO");
        tail = 0; pass_seen = 0; fail_seen = 0; nchars = 0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
    end

    // UART monitor on uart_tx: 8N1, samples at the centre of each bit. After
    // a framing error it waits for a full idle frame to resynchronize.
    initial begin
        wait (rst_n === 1'b1);
        forever begin
            @(negedge uart_tx);
            repeat (uart_div / 2) @(posedge clk);
            if (uart_tx === 1'b0) begin
                for (bitn = 0; bitn < 8; bitn = bitn + 1) begin
                    repeat (uart_div) @(posedge clk);
                    ch[bitn] = uart_tx;
                end
                repeat (uart_div) @(posedge clk);
                if (uart_tx !== 1'b1) begin
                    if (!loopback) $display("[tb] UART framing error on TX");
                    idle = 0;
                    while (idle < 10 * uart_div) begin
                        @(posedge clk);
                        idle = (uart_tx === 1'b1) ? idle + 1 : 0;
                    end
                end else begin
                    nchars = nchars + 1;
                    $write("%c", ch);
                    tail = {tail[8*7-1:0], ch};
                    if (tail[8*5-1:0] == "PASS\n") pass_seen = 1'b1;
                    if (tail[8*4-1:0] == "FAIL") fail_seen = 1'b1;
                end
            end
        end
    end

    // ---------------- external UART transmitter on uart_rx ----------------
    integer j, k;
    real bit_ns;
    task uart_send;
        input [7:0] value;
        input real bit_time;
        input integer stop_bits_low;       // 0 for a good frame
        begin
            tb_rx_line = 1'b0; #(bit_time);
            for (j = 0; j < 8; j = j + 1) begin tb_rx_line = value[j]; #(bit_time); end
            if (stop_bits_low > 0) begin tb_rx_line = 1'b0; #(bit_time * stop_bits_low); end
            tb_rx_line = 1'b1; #(bit_time);
        end
    endtask
    initial if ($test$plusargs("UART_RX_DRIVE")) begin
        wait (rst_n === 1'b1);
        wait (gpio_oe[0] === 1'b1 && gpio_out[0] === 1'b1);
        bit_ns = uart_div * 20.0;
        for (k = 0; k < 32; k = k + 1)
            uart_send((k * 37 + 11) & 8'hFF, (k < 16) ? bit_ns : (k < 24) ? bit_ns * 0.97 : bit_ns * 1.03, 0);
        wait (gpio_out[1] === 1'b1);       // firmware checked the clean frames
        uart_send(8'hA5, bit_ns, 3);       // stop bit low for three bit times
        #(bit_ns * 20);
        uart_send(8'h5A, bit_ns, 0);
    end

    // ---------------- reset injection while the program runs ----------------
    integer reset_every, reset_count, nresets;
    integer reboots, reboot_done;       // +REBOOT_AFTER_HALT, see the run loop
    reg running;
    initial begin
        if (!$value$plusargs("RESET_EVERY=%d", reset_every)) reset_every = 0;
        if (!$value$plusargs("RESET_COUNT=%d", reset_count)) reset_count = 0;
        nresets = 0;
        wait (rst_n === 1'b1);
        while (nresets < reset_count) begin
            repeat (reset_every) @(posedge clk);
            #7;                                 // between clock edges
            nresets = nresets + 1;
            rst_n = 1'b0;
            if (nresets % 2) #6;
            else repeat (3) @(posedge clk);
            #3 rst_n = 1'b1;
            $display("
[tb] reset pulse %0d", nresets);
        end
    end

`ifndef GATE_SIM
    // ---------------- RTL probes ----------------
    // AXI4-Lite protocol checkers on the internal links.
    axil_checker #(.NAME("cpu_d_port"), .MAX_OUT(1)) chk_d (
        .clk(clk), .rst_n(dut.rst_sync_n),
        .awaddr(dut.mx_awaddr[31:0]), .awprot(dut.mx_awprot[2:0]), .awvalid(dut.mx_awvalid[0]), .awready(dut.mx_awready[0]),
        .wdata(dut.mx_wdata[31:0]), .wstrb(dut.mx_wstrb[3:0]), .wvalid(dut.mx_wvalid[0]), .wready(dut.mx_wready[0]),
        .bresp(dut.mx_bresp[1:0]), .bvalid(dut.mx_bvalid[0]), .bready(dut.mx_bready[0]),
        .araddr(dut.mx_araddr[31:0]), .arprot(dut.mx_arprot[2:0]), .arvalid(dut.mx_arvalid[0]), .arready(dut.mx_arready[0]),
        .rdata(dut.mx_rdata[31:0]), .rresp(dut.mx_rresp[1:0]), .rvalid(dut.mx_rvalid[0]), .rready(dut.mx_rready[0]));
    axil_checker #(.NAME("cpu_i_port"), .MAX_OUT(1)) chk_i (
        .clk(clk), .rst_n(dut.rst_sync_n),
        .awaddr(dut.mx_awaddr[63:32]), .awprot(dut.mx_awprot[5:3]), .awvalid(dut.mx_awvalid[1]), .awready(dut.mx_awready[1]),
        .wdata(dut.mx_wdata[63:32]), .wstrb(dut.mx_wstrb[7:4]), .wvalid(dut.mx_wvalid[1]), .wready(dut.mx_wready[1]),
        .bresp(dut.mx_bresp[3:2]), .bvalid(dut.mx_bvalid[1]), .bready(dut.mx_bready[1]),
        .araddr(dut.mx_araddr[63:32]), .arprot(dut.mx_arprot[5:3]), .arvalid(dut.mx_arvalid[1]), .arready(dut.mx_arready[1]),
        .rdata(dut.mx_rdata[63:32]), .rresp(dut.mx_rresp[3:2]), .rvalid(dut.mx_rvalid[1]), .rready(dut.mx_rready[1]));
    axil_checker #(.NAME("sram_port"), .MAX_OUT(1)) chk_sram (
        .clk(clk), .rst_n(dut.rst_sync_n),
        .awaddr(dut.u_fabric.sx_awaddr[31:0]), .awprot(dut.u_fabric.sx_awprot[2:0]), .awvalid(dut.u_fabric.sx_awvalid[0]), .awready(dut.u_fabric.sx_awready[0]),
        .wdata(dut.u_fabric.sx_wdata[31:0]), .wstrb(dut.u_fabric.sx_wstrb[3:0]), .wvalid(dut.u_fabric.sx_wvalid[0]), .wready(dut.u_fabric.sx_wready[0]),
        .bresp(dut.u_fabric.sx_bresp[1:0]), .bvalid(dut.u_fabric.sx_bvalid[0]), .bready(dut.u_fabric.sx_bready[0]),
        .araddr(dut.u_fabric.sx_araddr[31:0]), .arprot(dut.u_fabric.sx_arprot[2:0]), .arvalid(dut.u_fabric.sx_arvalid[0]), .arready(dut.u_fabric.sx_arready[0]),
        .rdata(dut.u_fabric.sx_rdata[31:0]), .rresp(dut.u_fabric.sx_rresp[1:0]), .rvalid(dut.u_fabric.sx_rvalid[0]), .rready(dut.u_fabric.sx_rready[0]));
    axil_checker #(.NAME("apb_bridge_port"), .MAX_OUT(1)) chk_apb (
        .clk(clk), .rst_n(dut.rst_sync_n),
        .awaddr(dut.u_fabric.sx_awaddr[63:32]), .awprot(dut.u_fabric.sx_awprot[5:3]), .awvalid(dut.u_fabric.sx_awvalid[1]), .awready(dut.u_fabric.sx_awready[1]),
        .wdata(dut.u_fabric.sx_wdata[63:32]), .wstrb(dut.u_fabric.sx_wstrb[7:4]), .wvalid(dut.u_fabric.sx_wvalid[1]), .wready(dut.u_fabric.sx_wready[1]),
        .bresp(dut.u_fabric.sx_bresp[3:2]), .bvalid(dut.u_fabric.sx_bvalid[1]), .bready(dut.u_fabric.sx_bready[1]),
        .araddr(dut.u_fabric.sx_araddr[63:32]), .arprot(dut.u_fabric.sx_arprot[5:3]), .arvalid(dut.u_fabric.sx_arvalid[1]), .arready(dut.u_fabric.sx_arready[1]),
        .rdata(dut.u_fabric.sx_rdata[63:32]), .rresp(dut.u_fabric.sx_rresp[3:2]), .rvalid(dut.u_fabric.sx_rvalid[1]), .rready(dut.u_fabric.sx_rready[1]));
    axil_checker #(.NAME("accel_port"), .MAX_OUT(1)) chk_acc (
        .clk(clk), .rst_n(dut.rst_sync_n),
        .awaddr(dut.u_fabric.sx_awaddr[95:64]), .awprot(dut.u_fabric.sx_awprot[8:6]), .awvalid(dut.u_fabric.sx_awvalid[2]), .awready(dut.u_fabric.sx_awready[2]),
        .wdata(dut.u_fabric.sx_wdata[95:64]), .wstrb(dut.u_fabric.sx_wstrb[11:8]), .wvalid(dut.u_fabric.sx_wvalid[2]), .wready(dut.u_fabric.sx_wready[2]),
        .bresp(dut.u_fabric.sx_bresp[5:4]), .bvalid(dut.u_fabric.sx_bvalid[2]), .bready(dut.u_fabric.sx_bready[2]),
        .araddr(dut.u_fabric.sx_araddr[95:64]), .arprot(dut.u_fabric.sx_arprot[8:6]), .arvalid(dut.u_fabric.sx_arvalid[2]), .arready(dut.u_fabric.sx_arready[2]),
        .rdata(dut.u_fabric.sx_rdata[95:64]), .rresp(dut.u_fabric.sx_rresp[5:4]), .rvalid(dut.u_fabric.sx_rvalid[2]), .rready(dut.u_fabric.sx_rready[2]));

    // Each external reset pulse must release the internal reset once more
    // and make the core fetch again from the reset vector.
    integer sync_releases, reboot_errors;
    reg expect_boot;
    initial begin sync_releases = 0; reboot_errors = 0; expect_boot = 0; end
    always @(posedge dut.rst_sync_n) begin
        sync_releases = sync_releases + 1; expect_boot = 1;
    end
    always @(posedge clk) if (expect_boot && dut.i_req) begin
        expect_boot = 0;
        if (dut.i_addr !== 32'h0) begin
            reboot_errors = reboot_errors + 1;
            $display("[tb] first fetch after reset at %08h", dut.i_addr);
        end
    end

    // Statistics: retired instructions, port traffic, SRAM contention.
    integer instret, i_acc, d_acc, sram_conflict;
    initial begin instret = 0; i_acc = 0; d_acc = 0; sram_conflict = 0; end
    always @(posedge clk) if (rst_n && !cpu_halt) begin
        if (dut.u_cpu.retire_valid) instret = instret + 1;
        if (dut.i_req && dut.i_ready) i_acc = i_acc + 1;
        if (dut.d_req && dut.d_ready) d_acc = d_acc + 1;
        // I-port read and D-port access aimed at the SRAM in the same cycle
        if (dut.mx_arvalid[1] && dut.u_fabric.u_xbar.ar_hit[3] &&
            ((dut.mx_arvalid[0] && dut.u_fabric.u_xbar.ar_hit[0]) || (dut.mx_awvalid[0] && dut.u_fabric.u_xbar.aw_hit[0])))
            sram_conflict = sram_conflict + 1;
    end
    function integer axi_violations;
        input dummy;
        axi_violations = chk_d.errors + chk_i.errors + chk_sram.errors + chk_apb.errors + chk_acc.errors;
    endfunction
`endif

`ifndef GATE_SIM
    // +HALT<k>_CAUSE=<n> / +HALT<k>_TVAL=<hex>: expected trap of the k-th halt
    // that is followed by a reboot (k = 0, 1, ...).
    integer halt_errors;
    initial halt_errors = 0;
    task check_halt;
        input integer k;
        reg [8*32:1] fmt;
        integer exp_cause;
        reg [31:0] exp_tval;
        begin
            $display("[tb] halt %0d: trap cause=%0d pc=%08h tval=%08h", k,
                     dut.u_cpu.trap_cause, dut.u_cpu.trap_pc, dut.u_cpu.trap_tval);
            $sformat(fmt, "HALT%0d_CAUSE=%%d", k);
            if ($value$plusargs(fmt, exp_cause) && dut.u_cpu.trap_cause != exp_cause) begin
                halt_errors = halt_errors + 1;
                $display("[tb] halt %0d: expected trap cause %0d", k, exp_cause);
            end
            $sformat(fmt, "HALT%0d_TVAL=%%h", k);
            if ($value$plusargs(fmt, exp_tval) && dut.u_cpu.trap_tval !== exp_tval) begin
                halt_errors = halt_errors + 1;
                $display("[tb] halt %0d: expected trap tval %08h", k, exp_tval);
            end
        end
    endtask
`endif

    task finish_test;
        reg ok;
        begin
            ok = (cpu_halt === 1'b1) && !fail_seen;
            $display("");
`ifndef GATE_SIM
            $display("[tb] trap cause=%0d pc=%08h tval=%08h",
                     dut.u_cpu.trap_cause, dut.u_cpu.trap_pc, dut.u_cpu.trap_tval);
            if (dut.u_cpu.trap_cause != expect_cause) begin
                ok = 0; $display("[tb] expected trap cause %0d", expect_cause);
            end
            if (check_tval && dut.u_cpu.trap_tval !== expect_tval) begin
                ok = 0; $display("[tb] expected trap tval %08h", expect_tval);
            end
            if (sync_releases != nresets + 1 || reboot_errors != 0) begin
                ok = 0; $display("[tb] %0d internal reset releases for %0d pulses, %0d bad reboots",
                                 sync_releases, nresets, reboot_errors);
            end
            if (halt_errors != 0) begin
                ok = 0; $display("[tb] %0d wrong traps before a reboot", halt_errors);
            end
            if (axi_violations(0) != 0) begin
                ok = 0; $display("[tb] %0d AXI4-Lite protocol violations", axi_violations(0));
            end
            if (expect_cause == 11) ok = ok && pass_seen;
            $display("[tb] STATS cycles=%0d instret=%0d CPI=%0.3f ifetch=%0d dmem=%0d sram_conflicts=%0d",
                     halt_cycle, instret, (instret > 0) ? (1.0 * halt_cycle / instret) : 0.0,
                     i_acc, d_acc, sram_conflict);
`else
            ok = ok && pass_seen;
            $display("[tb] STATS cycles=%0d", halt_cycle);
`endif
            if (nresets != reset_count + reboot_done) begin
                ok = 0; $display("[tb] program halted after %0d of %0d resets", nresets - reboot_done, reset_count);
            end
            if (ok) $display("TEST PASSED");
            else $display("TEST FAILED (halt=%0b pass=%0b fail=%0b)", cpu_halt, pass_seen, fail_seen);
            $finish;
        end
    endtask

    // +REBOOT_AFTER_HALT=N: after the program halts, reset the SoC and run it
    // again, N times, so the trap registers and the PC also return to 0.
    initial begin
        if (!$value$plusargs("REBOOT_AFTER_HALT=%d", reboots)) reboots = 0;
        reboot_done = 0;
        cycles = 0;
        running = 1'b1;
        wait (rst_n === 1'b1);
        while (running) begin
            while (cpu_halt !== 1'b1 && cycles < timeout) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            // Let the last UART character (already sent by firmware) be decoded.
            repeat (12 * uart_div + 20) @(posedge clk);
            if (cpu_halt !== 1'b1 || reboot_done >= reboots) running = 1'b0;
            else begin
`ifndef GATE_SIM
                check_halt(reboot_done);
`endif
                #7 rst_n = 1'b0;
                nresets = nresets + 1;
                reboot_done = reboot_done + 1;
                repeat (3) @(posedge clk);
                #3 rst_n = 1'b1;
                $display("[tb] reboot %0d after halt", reboot_done);
            end
        end
        halt_cycle = cycles;
        if (cpu_halt !== 1'b1) $display("[tb] TIMEOUT after %0d cycles", cycles);
        finish_test;
    end
endmodule
