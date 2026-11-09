`timescale 1ns/1ps
// Interfaces of the UVM environment for soc_fabric.

// One AXI4-Lite link. Master links are driven by axil_driver; slave links
// (xbar -> SRAM / APB bridge / accelerator) are only monitored.
interface axil_if (input logic clk);
    logic        rst_n;                 // synchronous reset seen by the fabric
    logic [31:0] awaddr;  logic [2:0] awprot;  logic awvalid, awready;
    logic [31:0] wdata;   logic [3:0] wstrb;   logic wvalid,  wready;
    logic [1:0]  bresp;   logic bvalid,  bready;
    logic [31:0] araddr;  logic [2:0] arprot;  logic arvalid, arready;
    logic [31:0] rdata;   logic [1:0] rresp;   logic rvalid,  rready;
endinterface

// APB between soc_axil2apb/soc_apb_mux and the peripherals (monitor only).
interface apb_if (input logic clk);
    logic        rst_n;
    logic        psel, penable, pwrite, pready, pslverr;
    logic [31:0] paddr, pwdata, prdata;
    logic [3:0]  pstrb;
endinterface

interface rst_if (input logic clk);
    logic rst_n;                        // external asynchronous reset (testbench)
    logic rst_sync_n;                   // synchronized reset from soc_fabric
endinterface

interface uart_if (input logic clk);
    logic tx;                           // soc_fabric uart_tx
    logic rx_drv = 1'b1;                // testbench transmitter
    logic loopback = 1'b0;              // 1: uart_rx = uart_tx
endinterface

interface gpio_if (input logic clk);
    logic [15:0] gin = 16'h0;           // driven by gpio_driver
    logic [15:0] gout, goe;
endinterface

// Pins and internal events used by the reference model for timing only.
// Data values are always checked end to end, never taken from these probes.
interface probe_if (input logic clk);
    logic       timer_irq, accel_irq;
    logic       uart_rx_push, uart_rx_overrun, uart_rx_frame, uart_rx_glitch;
    logic [7:0] uart_rx_byte;
    logic       uart_rx_busy;
endinterface
