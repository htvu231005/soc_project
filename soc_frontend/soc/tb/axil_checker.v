`timescale 1ns/1ps
// AXI4-Lite protocol checker, simulation only. Counts violations of:
//  - VALID dropped, or payload changed, before READY (AW, W, AR, R, B)
//  - RVALID without an outstanding read (also R in the AR handshake cycle)
//  - BVALID before both AW and W of that write have handshaked
//  - X on VALID/READY outside reset
//  - more than MAX_OUT reads or writes outstanding
module axil_checker #(
    parameter [8*16-1:0] NAME = "axil",
    parameter integer MAX_OUT = 1
) (
    input wire clk, rst_n,
    input wire [31:0] awaddr, input wire [2:0] awprot, input wire awvalid, awready,
    input wire [31:0] wdata, input wire [3:0] wstrb, input wire wvalid, wready,
    input wire [1:0] bresp, input wire bvalid, bready,
    input wire [31:0] araddr, input wire [2:0] arprot, input wire arvalid, arready,
    input wire [31:0] rdata, input wire [1:0] rresp, input wire rvalid, rready
);
    integer errors, n_ar, n_r, n_aw, n_w, n_b;
    reg p_aw, p_w, p_ar, p_r, p_b;          // previous cycle: VALID && !READY
    reg [34:0] q_aw, q_ar;
    reg [35:0] q_w;
    reg [33:0] q_r;
    reg [1:0] q_b;
    initial begin
        errors = 0; n_ar = 0; n_r = 0; n_aw = 0; n_w = 0; n_b = 0;
        p_aw = 0; p_w = 0; p_ar = 0; p_r = 0; p_b = 0;
    end
    task violation;
        input [8*56-1:0] msg;
        begin
            errors = errors + 1;
            if (errors <= 10) $display("[%0s] AXI VIOLATION at %0t ns: %0s", NAME, $time, msg);
        end
    endtask
    function integer min2;
        input integer a, b;
        min2 = (a < b) ? a : b;
    endfunction
    always @(posedge clk) begin
        if (!rst_n) begin
            n_ar = 0; n_r = 0; n_aw = 0; n_w = 0; n_b = 0;
            p_aw = 0; p_w = 0; p_ar = 0; p_r = 0; p_b = 0;
        end else begin
            if (^{awvalid, awready, wvalid, wready, bvalid, bready,
                  arvalid, arready, rvalid, rready} === 1'bx)
                violation("X on VALID/READY");
            if (p_aw && (awvalid !== 1'b1 || {awaddr, awprot} !== q_aw)) violation("AW dropped/changed before AWREADY");
            if (p_w && (wvalid !== 1'b1 || {wdata, wstrb} !== q_w)) violation("W dropped/changed before WREADY");
            if (p_ar && (arvalid !== 1'b1 || {araddr, arprot} !== q_ar)) violation("AR dropped/changed before ARREADY");
            if (p_r && (rvalid !== 1'b1 || {rdata, rresp} !== q_r)) violation("R dropped/changed before RREADY");
            if (p_b && (bvalid !== 1'b1 || bresp !== q_b)) violation("B dropped/changed before BREADY");
            if (rvalid && n_ar - n_r <= 0) violation("RVALID without outstanding read");
            if (bvalid && min2(n_aw, n_w) - n_b <= 0) violation("BVALID before AW and W completed");
            if (arvalid && arready) n_ar = n_ar + 1;
            if (rvalid && rready) n_r = n_r + 1;
            if (awvalid && awready) n_aw = n_aw + 1;
            if (wvalid && wready) n_w = n_w + 1;
            if (bvalid && bready) n_b = n_b + 1;
            if (n_ar - n_r > MAX_OUT) violation("too many reads outstanding");
            if (n_aw - n_b > MAX_OUT || n_w - n_b > MAX_OUT) violation("too many writes outstanding");
            p_aw = awvalid && !awready; q_aw = {awaddr, awprot};
            p_w = wvalid && !wready; q_w = {wdata, wstrb};
            p_ar = arvalid && !arready; q_ar = {araddr, arprot};
            p_r = rvalid && !rready; q_r = {rdata, rresp};
            p_b = bvalid && !bready; q_b = bresp;
        end
    end
endmodule
