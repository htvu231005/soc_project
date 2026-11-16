`default_nettype none
// RV32I core memory port (RV32I/docs/memory_interface.md) -> AXI4-Lite master.
// Pass-through, no added latency. It is AXI-legal because the core keeps
// req and payload stable until accepted and never derives req from ready.
// A write is accepted on the core side once both AW and W have handshaked,
// in the same cycle or in different cycles. The core has at most one access
// in flight and cannot stall a response, so RREADY and BREADY are tied high;
// SLVERR and DECERR become rsp_error (access-fault trap in the core).
module soc_core2axil #(
    parameter [2:0] PROT = 3'b000   // 3'b100 marks instruction fetches
) (
    input wire clk, rst_n,
    // core side
    input wire req, we,
    input wire [31:0] addr, wdata,
    input wire [3:0] wstrb,
    output wire req_ready,
    output wire rsp_valid,
    output wire [31:0] rsp_rdata,
    output wire rsp_error,
    // AXI4-Lite master
    output wire [31:0] m_axil_awaddr,
    output wire [2:0] m_axil_awprot,
    output wire m_axil_awvalid,
    input wire m_axil_awready,
    output wire [31:0] m_axil_wdata,
    output wire [3:0] m_axil_wstrb,
    output wire m_axil_wvalid,
    input wire m_axil_wready,
    input wire [1:0] m_axil_bresp,
    input wire m_axil_bvalid,
    output wire m_axil_bready,
    output wire [31:0] m_axil_araddr,
    output wire [2:0] m_axil_arprot,
    output wire m_axil_arvalid,
    input wire m_axil_arready,
    input wire [31:0] m_axil_rdata,
    input wire [1:0] m_axil_rresp,
    input wire m_axil_rvalid,
    output wire m_axil_rready
);
    reg aw_done, w_done;                 // channel of the pending write already taken
    wire wr = req && we;
    wire aw_ok = aw_done || m_axil_awready;
    wire w_ok = w_done || m_axil_wready;

    assign m_axil_awaddr = addr;
    assign m_axil_awprot = PROT;
    assign m_axil_awvalid = wr && !aw_done;
    assign m_axil_wdata = wdata;
    assign m_axil_wstrb = wstrb;
    assign m_axil_wvalid = wr && !w_done;
    assign m_axil_araddr = addr;
    assign m_axil_arprot = PROT;
    assign m_axil_arvalid = req && !we;
    assign req_ready = we ? (aw_ok && w_ok) : m_axil_arready;

    assign m_axil_rready = 1'b1;
    assign m_axil_bready = 1'b1;
    assign rsp_valid = m_axil_rvalid || m_axil_bvalid;
    assign rsp_rdata = m_axil_rdata;
    assign rsp_error = m_axil_rvalid ? m_axil_rresp[1] : m_axil_bresp[1];

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_done <= 1'b0; w_done <= 1'b0;
        end else if (wr && aw_ok && w_ok) begin
            aw_done <= 1'b0; w_done <= 1'b0;
        end else if (wr) begin
            if (m_axil_awready) aw_done <= 1'b1;
            if (m_axil_wready) w_done <= 1'b1;
        end
    end
endmodule
`default_nettype wire
