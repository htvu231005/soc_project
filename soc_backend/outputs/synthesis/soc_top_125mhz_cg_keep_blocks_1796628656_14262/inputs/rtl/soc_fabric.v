`default_nettype none
// SoC uncore: everything except the RV32I core and its two AXI4-Lite adapters.
//
//   m0 (D-port) --+                  +-- s0 SRAM   0x0000_0000  SRAM_BANKS x 4 KiB
//                 +-- soc_axil_xbar -+-- s1 APB    0x1000_0000  64 KiB (timer, UART, GPIO)
//   m1 (I-port) --+                  +-- s2 ACCEL  0x2000_0000  64 KiB
//
// The two AXI4-Lite slave ports (index 0 = data, 1 = instruction) are the
// boundary used by soc_top for the core and by the UVM environment, which
// drives them directly. m1 reaches only the SRAM. rst_n is the asynchronous
// external reset; rst_sync_n (assert async, release after two edges) resets
// this block and is exported for the core.
module soc_fabric #(
    parameter integer SRAM_BANKS = 4,        // sram_2k_macro banks (4 KiB each): 1, 2 or 4
    parameter integer GPIO_W = 16,
    parameter [15:0] UART_DIV = 16'd434      // reset baud divisor: 50 MHz / 115200
) (
    input wire clk,
    input wire rst_n,
    output wire rst_sync_n,
    // AXI4-Lite slave ports, one per master (flattened, index 0 = D, 1 = I)
    input wire [63:0] mx_awaddr,
    input wire [5:0] mx_awprot,
    input wire [1:0] mx_awvalid,
    output wire [1:0] mx_awready,
    input wire [63:0] mx_wdata,
    input wire [7:0] mx_wstrb,
    input wire [1:0] mx_wvalid,
    output wire [1:0] mx_wready,
    output wire [3:0] mx_bresp,
    output wire [1:0] mx_bvalid,
    input wire [1:0] mx_bready,
    input wire [63:0] mx_araddr,
    input wire [5:0] mx_arprot,
    input wire [1:0] mx_arvalid,
    output wire [1:0] mx_arready,
    output wire [63:0] mx_rdata,
    output wire [3:0] mx_rresp,
    output wire [1:0] mx_rvalid,
    input wire [1:0] mx_rready,
    // pins
    output wire uart_tx,
    input wire uart_rx,
    input wire [GPIO_W-1:0] gpio_in,
    output wire [GPIO_W-1:0] gpio_out,
    output wire [GPIO_W-1:0] gpio_oe,
    output wire timer_irq,
    output wire accel_irq
);
    localparam [31:0] SRAM_BASE = 32'h0000_0000;
    localparam [31:0] APB_BASE  = 32'h1000_0000;
    localparam [31:0] ACC_BASE  = 32'h2000_0000;
    localparam integer SRAM_AW = (SRAM_BANKS >= 4) ? 12 : (SRAM_BANKS == 2) ? 11 : 10;
    localparam [31:0] SRAM_MASK = ~((32'd1 << (SRAM_AW + 2)) - 32'd1);
    localparam [31:0] WIN_MASK  = 32'hFFFF_0000;
    localparam integer NM = 2, NS = 3;

    soc_reset_sync u_rst (.clk(clk), .rst_n_in(rst_n), .rst_n_out(rst_sync_n));

    // ---------------- interconnect ----------------
    wire [NS*32-1:0] sx_awaddr, sx_wdata, sx_araddr, sx_rdata;
    wire [NS*3-1:0] sx_awprot, sx_arprot;
    wire [NS*4-1:0] sx_wstrb;
    wire [NS*2-1:0] sx_bresp, sx_rresp;
    wire [NS-1:0] sx_awvalid, sx_awready, sx_wvalid, sx_wready, sx_bvalid, sx_bready;
    wire [NS-1:0] sx_arvalid, sx_arready, sx_rvalid, sx_rready;
    soc_axil_xbar #(
        .NM(NM), .NS(NS),
        .S_BASE({ACC_BASE, APB_BASE, SRAM_BASE}),
        .S_MASK({WIN_MASK, WIN_MASK, SRAM_MASK}),
        // m1 (I-port): SRAM only; m0 (D-port): everything.
        .S_ALLOW({3'b001, 3'b111})
    ) u_xbar (
        .clk(clk), .rst_n(rst_sync_n),
        .s_axil_awaddr(mx_awaddr), .s_axil_awprot(mx_awprot), .s_axil_awvalid(mx_awvalid),
        .s_axil_awready(mx_awready), .s_axil_wdata(mx_wdata), .s_axil_wstrb(mx_wstrb),
        .s_axil_wvalid(mx_wvalid), .s_axil_wready(mx_wready), .s_axil_bresp(mx_bresp),
        .s_axil_bvalid(mx_bvalid), .s_axil_bready(mx_bready), .s_axil_araddr(mx_araddr),
        .s_axil_arprot(mx_arprot), .s_axil_arvalid(mx_arvalid), .s_axil_arready(mx_arready),
        .s_axil_rdata(mx_rdata), .s_axil_rresp(mx_rresp), .s_axil_rvalid(mx_rvalid),
        .s_axil_rready(mx_rready),
        .m_axil_awaddr(sx_awaddr), .m_axil_awprot(sx_awprot), .m_axil_awvalid(sx_awvalid),
        .m_axil_awready(sx_awready), .m_axil_wdata(sx_wdata), .m_axil_wstrb(sx_wstrb),
        .m_axil_wvalid(sx_wvalid), .m_axil_wready(sx_wready), .m_axil_bresp(sx_bresp),
        .m_axil_bvalid(sx_bvalid), .m_axil_bready(sx_bready), .m_axil_araddr(sx_araddr),
        .m_axil_arprot(sx_arprot), .m_axil_arvalid(sx_arvalid), .m_axil_arready(sx_arready),
        .m_axil_rdata(sx_rdata), .m_axil_rresp(sx_rresp), .m_axil_rvalid(sx_rvalid),
        .m_axil_rready(sx_rready)
    );

    // ---------------- s0: SRAM ----------------
    wire sram_ce, sram_we;
    wire [SRAM_AW-1:0] sram_addr;
    wire [31:0] sram_wdata, sram_rdata;
    soc_axil_sram #(.AW(SRAM_AW)) u_sram_ctrl (
        .clk(clk), .rst_n(rst_sync_n),
        .s_axil_awaddr(sx_awaddr[31:0]), .s_axil_awprot(sx_awprot[2:0]),
        .s_axil_awvalid(sx_awvalid[0]), .s_axil_awready(sx_awready[0]),
        .s_axil_wdata(sx_wdata[31:0]), .s_axil_wstrb(sx_wstrb[3:0]),
        .s_axil_wvalid(sx_wvalid[0]), .s_axil_wready(sx_wready[0]),
        .s_axil_bresp(sx_bresp[1:0]), .s_axil_bvalid(sx_bvalid[0]), .s_axil_bready(sx_bready[0]),
        .s_axil_araddr(sx_araddr[31:0]), .s_axil_arprot(sx_arprot[2:0]),
        .s_axil_arvalid(sx_arvalid[0]), .s_axil_arready(sx_arready[0]),
        .s_axil_rdata(sx_rdata[31:0]), .s_axil_rresp(sx_rresp[1:0]),
        .s_axil_rvalid(sx_rvalid[0]), .s_axil_rready(sx_rready[0]),
        .sram_ce(sram_ce), .sram_we(sram_we), .sram_addr(sram_addr),
        .sram_wdata(sram_wdata), .sram_rdata(sram_rdata)
    );
    soc_sram_wrap #(.BANKS(SRAM_BANKS), .AW(SRAM_AW)) u_sram (
        .clk(clk), .ce(sram_ce), .we(sram_we), .addr(sram_addr),
        .wdata(sram_wdata), .rdata(sram_rdata)
    );

    // ---------------- s1: APB peripherals ----------------
    wire [31:0] paddr, pwdata, prdata;
    wire [3:0] pstrb;
    wire pwrite, psel, penable, pready, pslverr;
    soc_axil2apb u_apb (
        .clk(clk), .rst_n(rst_sync_n),
        .s_axil_awaddr(sx_awaddr[63:32]), .s_axil_awprot(sx_awprot[5:3]),
        .s_axil_awvalid(sx_awvalid[1]), .s_axil_awready(sx_awready[1]),
        .s_axil_wdata(sx_wdata[63:32]), .s_axil_wstrb(sx_wstrb[7:4]),
        .s_axil_wvalid(sx_wvalid[1]), .s_axil_wready(sx_wready[1]),
        .s_axil_bresp(sx_bresp[3:2]), .s_axil_bvalid(sx_bvalid[1]), .s_axil_bready(sx_bready[1]),
        .s_axil_araddr(sx_araddr[63:32]), .s_axil_arprot(sx_arprot[5:3]),
        .s_axil_arvalid(sx_arvalid[1]), .s_axil_arready(sx_arready[1]),
        .s_axil_rdata(sx_rdata[63:32]), .s_axil_rresp(sx_rresp[3:2]),
        .s_axil_rvalid(sx_rvalid[1]), .s_axil_rready(sx_rready[1]),
        .paddr(paddr), .pwrite(pwrite), .pwdata(pwdata), .pstrb(pstrb),
        .psel(psel), .penable(penable), .prdata(prdata), .pready(pready), .pslverr(pslverr)
    );
    localparam integer NAPB = 3;
    wire [NAPB-1:0] psel_s, pready_s, pslverr_s;
    wire [NAPB*32-1:0] prdata_s;
    soc_apb_mux #(.NSLV(NAPB)) u_apb_mux (
        .psel(psel), .paddr(paddr), .psel_s(psel_s),
        .prdata_s(prdata_s), .pready_s(pready_s), .pslverr_s(pslverr_s),
        .prdata(prdata), .pready(pready), .pslverr(pslverr)
    );
    soc_timer u_timer (
        .clk(clk), .rst_n(rst_sync_n),
        .psel(psel_s[0]), .penable(penable), .pwrite(pwrite), .paddr(paddr[11:0]),
        .pwdata(pwdata), .pstrb(pstrb), .prdata(prdata_s[31:0]),
        .pready(pready_s[0]), .pslverr(pslverr_s[0]), .irq(timer_irq)
    );
    soc_uart #(.DEFAULT_DIV(UART_DIV)) u_uart (
        .clk(clk), .rst_n(rst_sync_n),
        .psel(psel_s[1]), .penable(penable), .pwrite(pwrite), .paddr(paddr[11:0]),
        .pwdata(pwdata), .pstrb(pstrb), .prdata(prdata_s[63:32]),
        .pready(pready_s[1]), .pslverr(pslverr_s[1]),
        .uart_tx(uart_tx), .uart_rx(uart_rx)
    );
    soc_gpio #(.W(GPIO_W)) u_gpio (
        .clk(clk), .rst_n(rst_sync_n),
        .psel(psel_s[2]), .penable(penable), .pwrite(pwrite), .paddr(paddr[11:0]),
        .pwdata(pwdata), .pstrb(pstrb), .prdata(prdata_s[95:64]),
        .pready(pready_s[2]), .pslverr(pslverr_s[2]),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_oe(gpio_oe)
    );

    // ---------------- s2: accelerator ----------------
    soc_accel u_accel (
        .clk(clk), .rst_n(rst_sync_n),
        .s_axil_awaddr(sx_awaddr[95:64]), .s_axil_awprot(sx_awprot[8:6]),
        .s_axil_awvalid(sx_awvalid[2]), .s_axil_awready(sx_awready[2]),
        .s_axil_wdata(sx_wdata[95:64]), .s_axil_wstrb(sx_wstrb[11:8]),
        .s_axil_wvalid(sx_wvalid[2]), .s_axil_wready(sx_wready[2]),
        .s_axil_bresp(sx_bresp[5:4]), .s_axil_bvalid(sx_bvalid[2]), .s_axil_bready(sx_bready[2]),
        .s_axil_araddr(sx_araddr[95:64]), .s_axil_arprot(sx_arprot[8:6]),
        .s_axil_arvalid(sx_arvalid[2]), .s_axil_arready(sx_arready[2]),
        .s_axil_rdata(sx_rdata[95:64]), .s_axil_rresp(sx_rresp[5:4]),
        .s_axil_rvalid(sx_rvalid[2]), .s_axil_rready(sx_rready[2]),
        .irq(accel_irq)
    );
endmodule
`default_nettype wire
