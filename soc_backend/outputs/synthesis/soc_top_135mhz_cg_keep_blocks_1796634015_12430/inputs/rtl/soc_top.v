`default_nettype none
// RV32I SoC top: the core, its two AXI4-Lite adapters and soc_fabric.
//
//   core D-port -> soc_core2axil (m0) --+                  +-- s0 SRAM   0x0000_0000  SRAM_BANKS x 4 KiB
//                                       +-- soc_axil_xbar -+-- s1 APB    0x1000_0000  64 KiB
//   core I-port -> soc_core2axil (m1) --+                  +-- s2 ACCEL  0x2000_0000  64 KiB
//
//   APB slots (4 KiB): 0x1000_0000 timer, 0x1000_1000 UART, 0x1000_2000 GPIO.
// The I-port reaches only the SRAM: fetches never touch side-effect registers;
// fetching elsewhere gets DECERR, an instruction access fault in the core.
module soc_top #(
    parameter integer SRAM_BANKS = 4,        // sram_2k_macro banks (4 KiB each): 1, 2 or 4
    parameter integer GPIO_W = 16,
    parameter [15:0] UART_DIV = 16'd434      // reset baud divisor: 50 MHz / 115200
) (
    input wire clk,
    input wire rst_n,                        // asynchronous, active low
    output wire uart_tx,
    input wire uart_rx,
    input wire [GPIO_W-1:0] gpio_in,
    output wire [GPIO_W-1:0] gpio_out,
    output wire [GPIO_W-1:0] gpio_oe,
    output wire cpu_halt                     // core stopped on a trap (ECALL ends a program)
);
    localparam [31:0] SRAM_BASE = 32'h0000_0000;
    localparam integer NM = 2;

    wire rst_sync_n;                         // from soc_fabric's reset synchronizer

    // ---------------- CPU ----------------
    wire i_req, i_ready, i_rsp_valid, i_rsp_error;
    wire [31:0] i_addr, i_rdata;
    wire d_req, d_we, d_ready, d_rsp_valid, d_rsp_error;
    wire [31:0] d_addr, d_wdata, d_rdata;
    wire [3:0] d_wstrb;
    wire trap_valid;
    wire [31:0] trap_cause, trap_pc, trap_tval;
    wire retire_valid, retire_we;
    wire [31:0] retire_pc, retire_instr, retire_wdata;
    wire [4:0] retire_rd;
    rv32i_core #(.RESET_VECTOR(SRAM_BASE)) u_cpu (
        .clk(clk), .rst_n(rst_sync_n),
        .imem_req(i_req), .imem_addr(i_addr), .imem_req_ready(i_ready),
        .imem_rsp_valid(i_rsp_valid), .imem_rsp_data(i_rdata), .imem_rsp_error(i_rsp_error),
        .dmem_req(d_req), .dmem_we(d_we), .dmem_addr(d_addr), .dmem_wdata(d_wdata),
        .dmem_wstrb(d_wstrb), .dmem_req_ready(d_ready), .dmem_rsp_valid(d_rsp_valid),
        .dmem_rsp_data(d_rdata), .dmem_rsp_error(d_rsp_error),
        .trap_valid(trap_valid), .trap_cause(trap_cause), .trap_pc(trap_pc), .trap_tval(trap_tval),
        .retire_valid(retire_valid), .retire_pc(retire_pc), .retire_instr(retire_instr),
        .retire_we(retire_we), .retire_rd(retire_rd), .retire_wdata(retire_wdata)
    );
    assign cpu_halt = trap_valid;

    // ---------------- AXI4-Lite masters (index 0 = D-port, 1 = I-port) ----------------
    wire [NM*32-1:0] mx_awaddr, mx_wdata, mx_araddr, mx_rdata;
    wire [NM*3-1:0] mx_awprot, mx_arprot;
    wire [NM*4-1:0] mx_wstrb;
    wire [NM*2-1:0] mx_bresp, mx_rresp;
    wire [NM-1:0] mx_awvalid, mx_awready, mx_wvalid, mx_wready, mx_bvalid, mx_bready;
    wire [NM-1:0] mx_arvalid, mx_arready, mx_rvalid, mx_rready;

    soc_core2axil #(.PROT(3'b000)) u_d2axi (
        .clk(clk), .rst_n(rst_sync_n),
        .req(d_req), .we(d_we), .addr(d_addr), .wdata(d_wdata), .wstrb(d_wstrb),
        .req_ready(d_ready), .rsp_valid(d_rsp_valid), .rsp_rdata(d_rdata), .rsp_error(d_rsp_error),
        .m_axil_awaddr(mx_awaddr[31:0]), .m_axil_awprot(mx_awprot[2:0]),
        .m_axil_awvalid(mx_awvalid[0]), .m_axil_awready(mx_awready[0]),
        .m_axil_wdata(mx_wdata[31:0]), .m_axil_wstrb(mx_wstrb[3:0]),
        .m_axil_wvalid(mx_wvalid[0]), .m_axil_wready(mx_wready[0]),
        .m_axil_bresp(mx_bresp[1:0]), .m_axil_bvalid(mx_bvalid[0]), .m_axil_bready(mx_bready[0]),
        .m_axil_araddr(mx_araddr[31:0]), .m_axil_arprot(mx_arprot[2:0]),
        .m_axil_arvalid(mx_arvalid[0]), .m_axil_arready(mx_arready[0]),
        .m_axil_rdata(mx_rdata[31:0]), .m_axil_rresp(mx_rresp[1:0]),
        .m_axil_rvalid(mx_rvalid[0]), .m_axil_rready(mx_rready[0])
    );
    // Instruction port: read-only, ARPROT marks instruction accesses.
    soc_core2axil #(.PROT(3'b100)) u_i2axi (
        .clk(clk), .rst_n(rst_sync_n),
        .req(i_req), .we(1'b0), .addr(i_addr), .wdata(32'b0), .wstrb(4'b0000),
        .req_ready(i_ready), .rsp_valid(i_rsp_valid), .rsp_rdata(i_rdata), .rsp_error(i_rsp_error),
        .m_axil_awaddr(mx_awaddr[63:32]), .m_axil_awprot(mx_awprot[5:3]),
        .m_axil_awvalid(mx_awvalid[1]), .m_axil_awready(mx_awready[1]),
        .m_axil_wdata(mx_wdata[63:32]), .m_axil_wstrb(mx_wstrb[7:4]),
        .m_axil_wvalid(mx_wvalid[1]), .m_axil_wready(mx_wready[1]),
        .m_axil_bresp(mx_bresp[3:2]), .m_axil_bvalid(mx_bvalid[1]), .m_axil_bready(mx_bready[1]),
        .m_axil_araddr(mx_araddr[63:32]), .m_axil_arprot(mx_arprot[5:3]),
        .m_axil_arvalid(mx_arvalid[1]), .m_axil_arready(mx_arready[1]),
        .m_axil_rdata(mx_rdata[63:32]), .m_axil_rresp(mx_rresp[3:2]),
        .m_axil_rvalid(mx_rvalid[1]), .m_axil_rready(mx_rready[1])
    );

    // ---------------- uncore ----------------
    wire timer_irq, accel_irq;               // not used by the core yet (no interrupts)
    soc_fabric #(.SRAM_BANKS(SRAM_BANKS), .GPIO_W(GPIO_W), .UART_DIV(UART_DIV)) u_fabric (
        .clk(clk), .rst_n(rst_n), .rst_sync_n(rst_sync_n),
        .mx_awaddr(mx_awaddr), .mx_awprot(mx_awprot), .mx_awvalid(mx_awvalid), .mx_awready(mx_awready),
        .mx_wdata(mx_wdata), .mx_wstrb(mx_wstrb), .mx_wvalid(mx_wvalid), .mx_wready(mx_wready),
        .mx_bresp(mx_bresp), .mx_bvalid(mx_bvalid), .mx_bready(mx_bready),
        .mx_araddr(mx_araddr), .mx_arprot(mx_arprot), .mx_arvalid(mx_arvalid), .mx_arready(mx_arready),
        .mx_rdata(mx_rdata), .mx_rresp(mx_rresp), .mx_rvalid(mx_rvalid), .mx_rready(mx_rready),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_oe(gpio_oe),
        .timer_irq(timer_irq), .accel_irq(accel_irq)
    );
endmodule
`default_nettype wire
