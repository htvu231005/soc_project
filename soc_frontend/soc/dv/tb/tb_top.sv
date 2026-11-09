`timescale 1ns/1ps
// UVM testbench top: soc_fabric with both AXI4-Lite master ports driven by
// UVM agents (m0 = data port, m1 = instruction port).
module tb_top;
    import uvm_pkg::*;
    import soc_dv_pkg::*;

    bit clk = 1'b0;
    always #10 clk = ~clk;                      // 50 MHz

    rst_if   rif (clk);
    axil_if  m0 (clk), m1 (clk);                // driven
    axil_if  s0 (clk), s1 (clk), s2 (clk);      // xbar -> SRAM / APB bridge / accelerator
    apb_if   apb (clk);
    uart_if  uif (clk);
    gpio_if  gif (clk);
    probe_if pif (clk);

    wire uart_tx, uart_rx;
    wire timer_irq, accel_irq;
    assign uart_rx = uif.loopback ? uart_tx : uif.rx_drv;
    assign uif.tx = uart_tx;

    wire [1:0] awready, wready, bvalid, arready, rvalid;
    wire [3:0] bresp, rresp;
    wire [63:0] rdata;
    soc_fabric #(.SRAM_BANKS(4), .GPIO_W(16), .UART_DIV(16'd434)) dut (
        .clk(clk), .rst_n(rif.rst_n), .rst_sync_n(rif.rst_sync_n),
        .mx_awaddr({m1.awaddr, m0.awaddr}), .mx_awprot({m1.awprot, m0.awprot}),
        .mx_awvalid({m1.awvalid, m0.awvalid}), .mx_awready(awready),
        .mx_wdata({m1.wdata, m0.wdata}), .mx_wstrb({m1.wstrb, m0.wstrb}),
        .mx_wvalid({m1.wvalid, m0.wvalid}), .mx_wready(wready),
        .mx_bresp(bresp), .mx_bvalid(bvalid), .mx_bready({m1.bready, m0.bready}),
        .mx_araddr({m1.araddr, m0.araddr}), .mx_arprot({m1.arprot, m0.arprot}),
        .mx_arvalid({m1.arvalid, m0.arvalid}), .mx_arready(arready),
        .mx_rdata(rdata), .mx_rresp(rresp), .mx_rvalid(rvalid), .mx_rready({m1.rready, m0.rready}),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .gpio_in(gif.gin), .gpio_out(gif.gout), .gpio_oe(gif.goe),
        .timer_irq(timer_irq), .accel_irq(accel_irq)
    );
    assign {m1.awready, m0.awready} = awready;
    assign {m1.wready, m0.wready} = wready;
    assign {m1.bresp, m0.bresp} = bresp;
    assign {m1.bvalid, m0.bvalid} = bvalid;
    assign {m1.arready, m0.arready} = arready;
    assign {m1.rdata, m0.rdata} = rdata;
    assign {m1.rresp, m0.rresp} = rresp;
    assign {m1.rvalid, m0.rvalid} = rvalid;

    // Reset seen by every interface: the fabric's synchronized reset.
    assign m0.rst_n = rif.rst_sync_n;
    assign m1.rst_n = rif.rst_sync_n;
    assign s0.rst_n = rif.rst_sync_n;
    assign s1.rst_n = rif.rst_sync_n;
    assign s2.rst_n = rif.rst_sync_n;
    assign apb.rst_n = rif.rst_sync_n;

    // Slave links, monitored inside the fabric.
`define SLAVE_LINK(IF, LO, LO3, LO4, LO2, IDX) \
    assign IF.awaddr = dut.sx_awaddr[LO +: 32];  assign IF.awprot = dut.sx_awprot[LO3 +: 3]; \
    assign IF.awvalid = dut.sx_awvalid[IDX];     assign IF.awready = dut.sx_awready[IDX]; \
    assign IF.wdata = dut.sx_wdata[LO +: 32];    assign IF.wstrb = dut.sx_wstrb[LO4 +: 4]; \
    assign IF.wvalid = dut.sx_wvalid[IDX];       assign IF.wready = dut.sx_wready[IDX]; \
    assign IF.bresp = dut.sx_bresp[LO2 +: 2];    assign IF.bvalid = dut.sx_bvalid[IDX]; \
    assign IF.bready = dut.sx_bready[IDX]; \
    assign IF.araddr = dut.sx_araddr[LO +: 32];  assign IF.arprot = dut.sx_arprot[LO3 +: 3]; \
    assign IF.arvalid = dut.sx_arvalid[IDX];     assign IF.arready = dut.sx_arready[IDX]; \
    assign IF.rdata = dut.sx_rdata[LO +: 32];    assign IF.rresp = dut.sx_rresp[LO2 +: 2]; \
    assign IF.rvalid = dut.sx_rvalid[IDX];       assign IF.rready = dut.sx_rready[IDX];
    `SLAVE_LINK(s0, 0, 0, 0, 0, 0)
    `SLAVE_LINK(s1, 32, 3, 4, 2, 1)
    `SLAVE_LINK(s2, 64, 6, 8, 4, 2)
`undef SLAVE_LINK

    assign apb.psel = dut.psel;       assign apb.penable = dut.penable;
    assign apb.pwrite = dut.pwrite;   assign apb.pready = dut.pready;
    assign apb.pslverr = dut.pslverr; assign apb.paddr = dut.paddr;
    assign apb.pwdata = dut.pwdata;   assign apb.prdata = dut.prdata;
    assign apb.pstrb = dut.pstrb;

    assign pif.timer_irq = timer_irq;
    assign pif.accel_irq = accel_irq;
    assign pif.uart_rx_push = dut.u_uart.rx_push;
    assign pif.uart_rx_byte = dut.u_uart.rx_shift;
    assign pif.uart_rx_overrun = dut.u_uart.rx_stop_ok && dut.u_uart.rxf_full;
    assign pif.uart_rx_frame = dut.u_uart.rx_sample && dut.u_uart.rx_bits == 4'd9 && !dut.u_uart.rx_sync;
    assign pif.uart_rx_glitch = dut.u_uart.rx_sample && dut.u_uart.rx_bits == 4'd0 && dut.u_uart.rx_sync;
    assign pif.uart_rx_busy = dut.u_uart.rx_busy;

    // Protocol assertions.
`define AXIL_SVA(INST, IF, LABEL) \
    axil_sva #(.NAME(LABEL), .MAX_OUT(1)) INST ( \
        .clk(clk), .rst_n(IF.rst_n), \
        .awaddr(IF.awaddr), .awprot(IF.awprot), .awvalid(IF.awvalid), .awready(IF.awready), \
        .wdata(IF.wdata), .wstrb(IF.wstrb), .wvalid(IF.wvalid), .wready(IF.wready), \
        .bresp(IF.bresp), .bvalid(IF.bvalid), .bready(IF.bready), \
        .araddr(IF.araddr), .arprot(IF.arprot), .arvalid(IF.arvalid), .arready(IF.arready), \
        .rdata(IF.rdata), .rresp(IF.rresp), .rvalid(IF.rvalid), .rready(IF.rready));
    `AXIL_SVA(sva_m0, m0, "m0")
    `AXIL_SVA(sva_m1, m1, "m1")
    `AXIL_SVA(sva_s0, s0, "s0_sram")
    `AXIL_SVA(sva_s1, s1, "s1_apb")
    `AXIL_SVA(sva_s2, s2, "s2_accel")
`undef AXIL_SVA
    apb_sva sva_apb (
        .clk(clk), .rst_n(apb.rst_n), .psel(apb.psel), .penable(apb.penable),
        .pwrite(apb.pwrite), .pready(apb.pready), .pslverr(apb.pslverr),
        .paddr(apb.paddr), .pwdata(apb.pwdata), .prdata(apb.prdata), .pstrb(apb.pstrb));

    initial begin
        rif.rst_n = 1'b0;
        uvm_config_db #(virtual axil_if)::set(null, "*", "m0_vif", m0);
        uvm_config_db #(virtual axil_if)::set(null, "*", "m1_vif", m1);
        uvm_config_db #(virtual axil_if)::set(null, "*", "s0_vif", s0);
        uvm_config_db #(virtual axil_if)::set(null, "*", "s1_vif", s1);
        uvm_config_db #(virtual axil_if)::set(null, "*", "s2_vif", s2);
        uvm_config_db #(virtual apb_if)::set(null, "*", "apb_vif", apb);
        uvm_config_db #(virtual rst_if)::set(null, "*", "rst_vif", rif);
        uvm_config_db #(virtual uart_if)::set(null, "*", "uart_vif", uif);
        uvm_config_db #(virtual gpio_if)::set(null, "*", "gpio_vif", gif);
        uvm_config_db #(virtual probe_if)::set(null, "*", "probe_vif", pif);
        run_test();
    end
endmodule
