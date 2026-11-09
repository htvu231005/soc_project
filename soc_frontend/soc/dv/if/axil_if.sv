interface axil_if(input logic clk, input logic rst_n);
  logic [31:0] awaddr, wdata, araddr, rdata;
  logic [2:0] awprot, arprot;
  logic [3:0] wstrb;
  logic [1:0] bresp, rresp;
  logic awvalid, awready, wvalid, wready, bvalid, bready;
  logic arvalid, arready, rvalid, rready;

  clocking drv_cb @(posedge clk);
    default input #1step output #1ns;
    output awaddr, awprot, awvalid, wdata, wstrb, wvalid, bready;
    output araddr, arprot, arvalid, rready;
    input awready, wready, bresp, bvalid, arready, rdata, rresp, rvalid;
  endclocking
  clocking mon_cb @(posedge clk);
    default input #1step;
    input awaddr, awprot, awvalid, awready, wdata, wstrb, wvalid, wready;
    input bresp, bvalid, bready, araddr, arprot, arvalid, arready;
    input rdata, rresp, rvalid, rready;
  endclocking
  modport master(clocking drv_cb, input clk, rst_n);
  modport monitor(clocking mon_cb, input clk, rst_n);
endinterface
