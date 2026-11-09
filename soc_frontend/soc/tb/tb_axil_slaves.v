`timescale 1ns/1ps
// Unit test of the three AXI4-Lite slaves under random backpressure, which
// the SoC itself never applies (the core keeps RREADY/BREADY high):
//   soc_axil_sram + soc_sram_wrap (one sram_2k_macro; random WSTRB exercises
//   the read-modify-write path), soc_axil2apb + apb_mem_model, soc_accel.
// Each is driven by its own axil_rand_master and watched by axil_checker.
// Plusargs: +SEED=<n> +TXN=<n>
module tb_axil_slaves;
    reg clk = 1'b0;
    always #5 clk = ~clk;
    reg rst_n = 1'b0;
    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
    end

    // One AXI4-Lite link per DUT: index 0 SRAM, 1 APB bridge, 2 accelerator.
    wire [31:0] awaddr [0:2], wdata [0:2], araddr [0:2], rdata [0:2];
    wire [3:0] wstrb [0:2];
    wire [1:0] bresp [0:2], rresp [0:2];
    wire awvalid [0:2], awready [0:2], wvalid [0:2], wready [0:2], bvalid [0:2], bready [0:2];
    wire arvalid [0:2], arready [0:2], rvalid [0:2], rready [0:2];
    wire done [0:2];

    axil_rand_master #(.NAME("sram"), .KIND(0), .BASE(32'h0000_0000), .WORDS(64), .ERR_WORD(-1), .SEED(1)) m_sram (
        .clk(clk), .rst_n(rst_n),
        .awaddr(awaddr[0]), .awvalid(awvalid[0]), .awready(awready[0]),
        .wdata(wdata[0]), .wstrb(wstrb[0]), .wvalid(wvalid[0]), .wready(wready[0]),
        .bresp(bresp[0]), .bvalid(bvalid[0]), .bready(bready[0]),
        .araddr(araddr[0]), .arvalid(arvalid[0]), .arready(arready[0]),
        .rdata(rdata[0]), .rresp(rresp[0]), .rvalid(rvalid[0]), .rready(rready[0]), .done(done[0]));
    axil_rand_master #(.NAME("apb"), .KIND(0), .BASE(32'h1000_0000), .WORDS(64), .ERR_WORD(63), .SEED(2)) m_apb (
        .clk(clk), .rst_n(rst_n),
        .awaddr(awaddr[1]), .awvalid(awvalid[1]), .awready(awready[1]),
        .wdata(wdata[1]), .wstrb(wstrb[1]), .wvalid(wvalid[1]), .wready(wready[1]),
        .bresp(bresp[1]), .bvalid(bvalid[1]), .bready(bready[1]),
        .araddr(araddr[1]), .arvalid(arvalid[1]), .arready(arready[1]),
        .rdata(rdata[1]), .rresp(rresp[1]), .rvalid(rvalid[1]), .rready(rready[1]), .done(done[1]));
    axil_rand_master #(.NAME("accel"), .KIND(1), .BASE(32'h2000_0000), .WORDS(32), .SEED(3)) m_acc (
        .clk(clk), .rst_n(rst_n),
        .awaddr(awaddr[2]), .awvalid(awvalid[2]), .awready(awready[2]),
        .wdata(wdata[2]), .wstrb(wstrb[2]), .wvalid(wvalid[2]), .wready(wready[2]),
        .bresp(bresp[2]), .bvalid(bvalid[2]), .bready(bready[2]),
        .araddr(araddr[2]), .arvalid(arvalid[2]), .arready(arready[2]),
        .rdata(rdata[2]), .rresp(rresp[2]), .rvalid(rvalid[2]), .rready(rready[2]), .done(done[2]));

    // ---------------- DUT 0: SRAM controller + one macro (64 words used) ----------------
    wire sram_ce, sram_we;
    wire [9:0] sram_addr;
    wire [31:0] sram_wdata, sram_rdata;
    soc_axil_sram #(.AW(10)) dut_sram (
        .clk(clk), .rst_n(rst_n),
        .s_axil_awaddr(awaddr[0]), .s_axil_awprot(3'b000), .s_axil_awvalid(awvalid[0]), .s_axil_awready(awready[0]),
        .s_axil_wdata(wdata[0]), .s_axil_wstrb(wstrb[0]), .s_axil_wvalid(wvalid[0]), .s_axil_wready(wready[0]),
        .s_axil_bresp(bresp[0]), .s_axil_bvalid(bvalid[0]), .s_axil_bready(bready[0]),
        .s_axil_araddr(araddr[0]), .s_axil_arprot(3'b000), .s_axil_arvalid(arvalid[0]), .s_axil_arready(arready[0]),
        .s_axil_rdata(rdata[0]), .s_axil_rresp(rresp[0]), .s_axil_rvalid(rvalid[0]), .s_axil_rready(rready[0]),
        .sram_ce(sram_ce), .sram_we(sram_we), .sram_addr(sram_addr),
        .sram_wdata(sram_wdata), .sram_rdata(sram_rdata));
    soc_sram_wrap #(.BANKS(1), .AW(10)) mem (
        .clk(clk), .ce(sram_ce), .we(sram_we), .addr(sram_addr),
        .wdata(sram_wdata), .rdata(sram_rdata));

    // ---------------- DUT 1: AXI4-Lite to APB bridge + APB memory ----------------
    wire [31:0] paddr, pwdata, prdata;
    wire [3:0] pstrb;
    wire pwrite, psel, penable, pready, pslverr;
    soc_axil2apb dut_apb (
        .clk(clk), .rst_n(rst_n),
        .s_axil_awaddr(awaddr[1]), .s_axil_awprot(3'b000), .s_axil_awvalid(awvalid[1]), .s_axil_awready(awready[1]),
        .s_axil_wdata(wdata[1]), .s_axil_wstrb(wstrb[1]), .s_axil_wvalid(wvalid[1]), .s_axil_wready(wready[1]),
        .s_axil_bresp(bresp[1]), .s_axil_bvalid(bvalid[1]), .s_axil_bready(bready[1]),
        .s_axil_araddr(araddr[1]), .s_axil_arprot(3'b000), .s_axil_arvalid(arvalid[1]), .s_axil_arready(arready[1]),
        .s_axil_rdata(rdata[1]), .s_axil_rresp(rresp[1]), .s_axil_rvalid(rvalid[1]), .s_axil_rready(rready[1]),
        .paddr(paddr), .pwrite(pwrite), .pwdata(pwdata), .pstrb(pstrb),
        .psel(psel), .penable(penable), .prdata(prdata), .pready(pready), .pslverr(pslverr));
    apb_mem_model #(.WORDS(64), .ERR_WORD(63)) apb_mem (
        .clk(clk), .rst_n(rst_n), .psel(psel), .penable(penable), .pwrite(pwrite),
        .paddr(paddr), .pwdata(pwdata), .pstrb(pstrb),
        .prdata(prdata), .pready(pready), .pslverr(pslverr));

    // ---------------- DUT 2: accelerator register bank ----------------
    wire accel_irq;
    soc_accel dut_acc (
        .clk(clk), .rst_n(rst_n),
        .s_axil_awaddr(awaddr[2]), .s_axil_awprot(3'b000), .s_axil_awvalid(awvalid[2]), .s_axil_awready(awready[2]),
        .s_axil_wdata(wdata[2]), .s_axil_wstrb(wstrb[2]), .s_axil_wvalid(wvalid[2]), .s_axil_wready(wready[2]),
        .s_axil_bresp(bresp[2]), .s_axil_bvalid(bvalid[2]), .s_axil_bready(bready[2]),
        .s_axil_araddr(araddr[2]), .s_axil_arprot(3'b000), .s_axil_arvalid(arvalid[2]), .s_axil_arready(arready[2]),
        .s_axil_rdata(rdata[2]), .s_axil_rresp(rresp[2]), .s_axil_rvalid(rvalid[2]), .s_axil_rready(rready[2]),
        .irq(accel_irq));

    genvar gi;
    generate
        for (gi = 0; gi < 3; gi = gi + 1) begin : g_chk
            axil_checker #(.NAME("slave_link"), .MAX_OUT(1)) chk (
                .clk(clk), .rst_n(rst_n),
                .awaddr(awaddr[gi]), .awprot(3'b000), .awvalid(awvalid[gi]), .awready(awready[gi]),
                .wdata(wdata[gi]), .wstrb(wstrb[gi]), .wvalid(wvalid[gi]), .wready(wready[gi]),
                .bresp(bresp[gi]), .bvalid(bvalid[gi]), .bready(bready[gi]),
                .araddr(araddr[gi]), .arprot(3'b000), .arvalid(arvalid[gi]), .arready(arready[gi]),
                .rdata(rdata[gi]), .rresp(rresp[gi]), .rvalid(rvalid[gi]), .rready(rready[gi]));
        end
    endgenerate

    integer cycles, total;
    initial begin
        cycles = 0;
        wait (rst_n === 1'b1);
        while (!(done[0] && done[1] && done[2]) && cycles < 2000000) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        total = m_sram.errors + m_apb.errors + m_acc.errors + apb_mem.errors +
                g_chk[0].chk.errors + g_chk[1].chk.errors + g_chk[2].chk.errors;
        $display("axil_slaves: %0d cycles, %0d APB transfers, %0d problems",
                 cycles, apb_mem.transfers, total);
        if (!(done[0] && done[1] && done[2])) $display("TEST FAILED (timeout)");
        else if (total == 0) $display("TEST PASSED");
        else $display("TEST FAILED");
        $finish;
    end
endmodule
