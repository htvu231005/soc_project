`default_nettype none
// AXI4-Lite slave for single-port synchronous SRAM without byte write mask
// (soc_sram_wrap / sram_2k_macro, read latency 1).
// One SRAM access per cycle: a read when AR is valid, a write when AW and W
// are both valid; if both wait, they alternate. A full-word write takes one
// cycle; a partial write (WSTRB != 4'b1111, i.e. SB/SH) reads the word in the
// accept cycle and writes the merged word in the next cycle. RVALID/BVALID
// follow the last SRAM cycle of the access. A response slot that is still
// held blocks the next access of its kind; full rate needs RREADY/BREADY high
// (true for the core). If RREADY is low the read word is captured, because
// the macro output may change on a later access.
module soc_axil_sram #(
    parameter integer AW = 12   // word address width
) (
    input wire clk, rst_n,
    input wire [31:0] s_axil_awaddr,
    input wire [2:0] s_axil_awprot,
    input wire s_axil_awvalid,
    output wire s_axil_awready,
    input wire [31:0] s_axil_wdata,
    input wire [3:0] s_axil_wstrb,
    input wire s_axil_wvalid,
    output wire s_axil_wready,
    output wire [1:0] s_axil_bresp,
    output reg s_axil_bvalid,
    input wire s_axil_bready,
    input wire [31:0] s_axil_araddr,
    input wire [2:0] s_axil_arprot,
    input wire s_axil_arvalid,
    output wire s_axil_arready,
    output wire [31:0] s_axil_rdata,
    output wire [1:0] s_axil_rresp,
    output reg s_axil_rvalid,
    input wire s_axil_rready,
    // generic active-high SRAM port, see soc_sram_wrap
    output reg sram_ce, sram_we,
    output reg [AW-1:0] sram_addr,
    output reg [31:0] sram_wdata,
    input wire [31:0] sram_rdata
);
    // Second cycle of a partial write: merge and write back.
    reg rmw;
    reg [AW-1:0] rmw_addr;
    reg [31:0] rmw_data;
    reg [3:0] rmw_strb;
    wire [31:0] rmw_mask = {{8{rmw_strb[3]}}, {8{rmw_strb[2]}}, {8{rmw_strb[1]}}, {8{rmw_strb[0]}}};

    wire want_rd = !rmw && s_axil_arvalid && (!s_axil_rvalid || s_axil_rready);
    wire want_wr = !rmw && s_axil_awvalid && s_axil_wvalid && (!s_axil_bvalid || s_axil_bready);
    reg prefer_wr;
    wire do_wr = want_wr && (!want_rd || prefer_wr);
    wire do_rd = want_rd && !do_wr;
    wire partial = s_axil_wstrb != 4'b1111;

    assign s_axil_arready = do_rd;
    assign s_axil_awready = do_wr;
    assign s_axil_wready = do_wr;
    assign s_axil_rresp = 2'b00;
    assign s_axil_bresp = 2'b00;

    always @* begin
        sram_ce = 1'b0; sram_we = 1'b0;
        sram_addr = s_axil_araddr[AW+1:2]; sram_wdata = s_axil_wdata;
        if (rmw) begin
            sram_ce = 1'b1; sram_we = 1'b1; sram_addr = rmw_addr;
            sram_wdata = (sram_rdata & ~rmw_mask) | (rmw_data & rmw_mask);
        end else if (do_wr) begin
            sram_ce = 1'b1; sram_we = !partial;     // partial: read the old word first
            sram_addr = s_axil_awaddr[AW+1:2];
        end else if (do_rd) begin
            sram_ce = 1'b1;
        end
    end

    reg r_first;            // first RVALID cycle: data comes straight from the macro
    reg [31:0] r_hold;
    assign s_axil_rdata = r_first ? sram_rdata : r_hold;

    always @(posedge clk) begin
        if (!rst_n) begin
            s_axil_rvalid <= 1'b0; s_axil_bvalid <= 1'b0;
            r_first <= 1'b0; r_hold <= 32'b0; prefer_wr <= 1'b0;
            rmw <= 1'b0; rmw_addr <= {AW{1'b0}}; rmw_data <= 32'b0; rmw_strb <= 4'b0;
        end else begin
            if (want_rd && want_wr) prefer_wr <= !prefer_wr;
            if (do_rd) begin
                s_axil_rvalid <= 1'b1; r_first <= 1'b1;
            end else if (s_axil_rready) begin
                s_axil_rvalid <= 1'b0; r_first <= 1'b0;
            end else if (s_axil_rvalid) begin
                r_first <= 1'b0;
                if (r_first) r_hold <= sram_rdata;
            end
            rmw <= do_wr && partial;
            if (do_wr) begin
                rmw_addr <= s_axil_awaddr[AW+1:2]; rmw_data <= s_axil_wdata; rmw_strb <= s_axil_wstrb;
            end
            if ((do_wr && !partial) || rmw) s_axil_bvalid <= 1'b1;
            else if (s_axil_bready) s_axil_bvalid <= 1'b0;
        end
    end
endmodule
`default_nettype wire
