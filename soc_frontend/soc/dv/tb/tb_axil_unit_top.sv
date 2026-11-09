`timescale 1ns/1ps
// Module-level UVM harness.  Each leaf slave has a real active AXI-Lite
// master, so the test does not rely on hierarchical forcing into soc_top.
module tb_axil_unit_top;
  import uvm_pkg::*;
  import axil_unit_pkg::*;

  clk_rst_if cr();
  axil_if sram_axil(cr.clk, cr.rst_n);
  axil_if apb_axil(cr.clk, cr.rst_n);
  axil_if accel_axil(cr.clk, cr.rst_n);

  // ---------------- SRAM controller and one 4 KiB macro ----------------
  logic sram_ce;
  logic sram_we;
  logic [9:0] sram_addr;
  logic [31:0] sram_wdata;
  logic [31:0] sram_rdata;
  soc_axil_sram #(.AW(10)) dut_sram (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .s_axil_awaddr(sram_axil.awaddr), .s_axil_awprot(sram_axil.awprot),
    .s_axil_awvalid(sram_axil.awvalid), .s_axil_awready(sram_axil.awready),
    .s_axil_wdata(sram_axil.wdata), .s_axil_wstrb(sram_axil.wstrb),
    .s_axil_wvalid(sram_axil.wvalid), .s_axil_wready(sram_axil.wready),
    .s_axil_bresp(sram_axil.bresp), .s_axil_bvalid(sram_axil.bvalid), .s_axil_bready(sram_axil.bready),
    .s_axil_araddr(sram_axil.araddr), .s_axil_arprot(sram_axil.arprot),
    .s_axil_arvalid(sram_axil.arvalid), .s_axil_arready(sram_axil.arready),
    .s_axil_rdata(sram_axil.rdata), .s_axil_rresp(sram_axil.rresp),
    .s_axil_rvalid(sram_axil.rvalid), .s_axil_rready(sram_axil.rready),
    .sram_ce(sram_ce), .sram_we(sram_we), .sram_addr(sram_addr),
    .sram_wdata(sram_wdata), .sram_rdata(sram_rdata)
  );
  soc_sram_wrap #(.BANKS(1), .AW(10)) sram_mem (
    .clk(cr.clk), .ce(sram_ce), .we(sram_we), .addr(sram_addr),
    .wdata(sram_wdata), .rdata(sram_rdata)
  );

  // ---------------- AXI-Lite to APB bridge and random APB responder ------
  logic [31:0] paddr;
  logic [31:0] pwdata;
  logic [31:0] prdata;
  logic [3:0] pstrb;
  logic pwrite;
  logic psel;
  logic penable;
  logic pready;
  logic pslverr;
  soc_axil2apb dut_apb (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .s_axil_awaddr(apb_axil.awaddr), .s_axil_awprot(apb_axil.awprot),
    .s_axil_awvalid(apb_axil.awvalid), .s_axil_awready(apb_axil.awready),
    .s_axil_wdata(apb_axil.wdata), .s_axil_wstrb(apb_axil.wstrb),
    .s_axil_wvalid(apb_axil.wvalid), .s_axil_wready(apb_axil.wready),
    .s_axil_bresp(apb_axil.bresp), .s_axil_bvalid(apb_axil.bvalid), .s_axil_bready(apb_axil.bready),
    .s_axil_araddr(apb_axil.araddr), .s_axil_arprot(apb_axil.arprot),
    .s_axil_arvalid(apb_axil.arvalid), .s_axil_arready(apb_axil.arready),
    .s_axil_rdata(apb_axil.rdata), .s_axil_rresp(apb_axil.rresp),
    .s_axil_rvalid(apb_axil.rvalid), .s_axil_rready(apb_axil.rready),
    .paddr(paddr), .pwrite(pwrite), .pwdata(pwdata), .pstrb(pstrb),
    .psel(psel), .penable(penable), .prdata(prdata), .pready(pready), .pslverr(pslverr)
  );
  axil_unit_apb_mem #(.WORDS(64), .ERROR_WORD(63)) apb_mem (
    .clk(cr.clk), .rst_n(cr.rst_n), .psel(psel), .penable(penable), .pwrite(pwrite),
    .paddr(paddr), .pwdata(pwdata), .pstrb(pstrb),
    .prdata(prdata), .pready(pready), .pslverr(pslverr)
  );

  // ---------------- Accelerator AXI-Lite wrapper -------------------------
  logic accel_irq;
  soc_accel dut_accel (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .s_axil_awaddr(accel_axil.awaddr), .s_axil_awprot(accel_axil.awprot),
    .s_axil_awvalid(accel_axil.awvalid), .s_axil_awready(accel_axil.awready),
    .s_axil_wdata(accel_axil.wdata), .s_axil_wstrb(accel_axil.wstrb),
    .s_axil_wvalid(accel_axil.wvalid), .s_axil_wready(accel_axil.wready),
    .s_axil_bresp(accel_axil.bresp), .s_axil_bvalid(accel_axil.bvalid), .s_axil_bready(accel_axil.bready),
    .s_axil_araddr(accel_axil.araddr), .s_axil_arprot(accel_axil.arprot),
    .s_axil_arvalid(accel_axil.arvalid), .s_axil_arready(accel_axil.arready),
    .s_axil_rdata(accel_axil.rdata), .s_axil_rresp(accel_axil.rresp),
    .s_axil_rvalid(accel_axil.rvalid), .s_axil_rready(accel_axil.rready),
    .irq(accel_irq)
  );

  // These assertions cover both master driving discipline and slave response
  // stability while the randomized driver applies backpressure.
  axil_sva sram_sva (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .awaddr(sram_axil.awaddr), .awprot(sram_axil.awprot), .awvalid(sram_axil.awvalid), .awready(sram_axil.awready),
    .wdata(sram_axil.wdata), .wstrb(sram_axil.wstrb), .wvalid(sram_axil.wvalid), .wready(sram_axil.wready),
    .bresp(sram_axil.bresp), .bvalid(sram_axil.bvalid), .bready(sram_axil.bready),
    .araddr(sram_axil.araddr), .arprot(sram_axil.arprot), .arvalid(sram_axil.arvalid), .arready(sram_axil.arready),
    .rdata(sram_axil.rdata), .rresp(sram_axil.rresp), .rvalid(sram_axil.rvalid), .rready(sram_axil.rready)
  );
  axil_sva apb_sva (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .awaddr(apb_axil.awaddr), .awprot(apb_axil.awprot), .awvalid(apb_axil.awvalid), .awready(apb_axil.awready),
    .wdata(apb_axil.wdata), .wstrb(apb_axil.wstrb), .wvalid(apb_axil.wvalid), .wready(apb_axil.wready),
    .bresp(apb_axil.bresp), .bvalid(apb_axil.bvalid), .bready(apb_axil.bready),
    .araddr(apb_axil.araddr), .arprot(apb_axil.arprot), .arvalid(apb_axil.arvalid), .arready(apb_axil.arready),
    .rdata(apb_axil.rdata), .rresp(apb_axil.rresp), .rvalid(apb_axil.rvalid), .rready(apb_axil.rready)
  );
  axil_sva accel_sva (
    .clk(cr.clk), .rst_n(cr.rst_n),
    .awaddr(accel_axil.awaddr), .awprot(accel_axil.awprot), .awvalid(accel_axil.awvalid), .awready(accel_axil.awready),
    .wdata(accel_axil.wdata), .wstrb(accel_axil.wstrb), .wvalid(accel_axil.wvalid), .wready(accel_axil.wready),
    .bresp(accel_axil.bresp), .bvalid(accel_axil.bvalid), .bready(accel_axil.bready),
    .araddr(accel_axil.araddr), .arprot(accel_axil.arprot), .arvalid(accel_axil.arvalid), .arready(accel_axil.arready),
    .rdata(accel_axil.rdata), .rresp(accel_axil.rresp), .rvalid(accel_axil.rvalid), .rready(accel_axil.rready)
  );

  initial begin
    uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "sram_vif", sram_axil);
    uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "apb_vif", apb_axil);
    uvm_config_db#(virtual axil_if)::set(null, "uvm_test_top", "accel_vif", accel_axil);
    run_test();
  end
endmodule
