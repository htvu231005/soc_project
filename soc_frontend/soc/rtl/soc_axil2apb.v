`default_nettype none
// AXI4-Lite slave -> APB master (APB4 signals without PPROT).
// One transfer at a time: accept AR, or AW and W together (reads and writes
// alternate when both wait), run SETUP and ACCESS until PREADY, then hold
// RVALID/BVALID until accepted. PSLVERR becomes SLVERR.
module soc_axil2apb (
    input wire clk, rst_n,
    input wire [31:0] s_axil_awaddr,
    input wire [2:0] s_axil_awprot,
    input wire s_axil_awvalid,
    output wire s_axil_awready,
    input wire [31:0] s_axil_wdata,
    input wire [3:0] s_axil_wstrb,
    input wire s_axil_wvalid,
    output wire s_axil_wready,
    output reg [1:0] s_axil_bresp,
    output wire s_axil_bvalid,
    input wire s_axil_bready,
    input wire [31:0] s_axil_araddr,
    input wire [2:0] s_axil_arprot,
    input wire s_axil_arvalid,
    output wire s_axil_arready,
    output reg [31:0] s_axil_rdata,
    output reg [1:0] s_axil_rresp,
    output wire s_axil_rvalid,
    input wire s_axil_rready,
    output reg [31:0] paddr,
    output reg pwrite,
    output reg [31:0] pwdata,
    output reg [3:0] pstrb,
    output wire psel, penable,
    input wire [31:0] prdata,
    input wire pready, pslverr
);
    localparam [2:0] IDLE = 3'd0, SETUP = 3'd1, ACCESS = 3'd2, RRESP = 3'd3, BRESP = 3'd4;
    reg [2:0] state;
    reg prefer_wr;
    wire idle = (state == IDLE);
    wire want_wr = s_axil_awvalid && s_axil_wvalid;
    wire do_wr = idle && want_wr && (!s_axil_arvalid || prefer_wr);
    wire do_rd = idle && s_axil_arvalid && !do_wr;

    assign s_axil_arready = do_rd;
    assign s_axil_awready = do_wr;
    assign s_axil_wready = do_wr;
    assign s_axil_rvalid = (state == RRESP);
    assign s_axil_bvalid = (state == BRESP);
    assign psel = (state == SETUP) || (state == ACCESS);
    assign penable = (state == ACCESS);

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= IDLE; prefer_wr <= 1'b0;
            paddr <= 32'b0; pwrite <= 1'b0; pwdata <= 32'b0; pstrb <= 4'b0;
            s_axil_rdata <= 32'b0; s_axil_rresp <= 2'b00; s_axil_bresp <= 2'b00;
        end else begin
            case (state)
                IDLE: begin
                    if (want_wr && s_axil_arvalid) prefer_wr <= !prefer_wr;
                    if (do_wr) begin
                        paddr <= s_axil_awaddr; pwrite <= 1'b1;
                        pwdata <= s_axil_wdata; pstrb <= s_axil_wstrb;
                        state <= SETUP;
                    end else if (do_rd) begin
                        paddr <= s_axil_araddr; pwrite <= 1'b0;
                        pstrb <= 4'b0000;            // APB4: PSTRB is zero on reads
                        state <= SETUP;
                    end
                end
                SETUP: state <= ACCESS;
                ACCESS: if (pready) begin
                    if (pwrite) begin
                        s_axil_bresp <= pslverr ? 2'b10 : 2'b00;
                        state <= BRESP;
                    end else begin
                        s_axil_rdata <= prdata;
                        s_axil_rresp <= pslverr ? 2'b10 : 2'b00;
                        state <= RRESP;
                    end
                end
                RRESP: if (s_axil_rready) state <= IDLE;
                BRESP: if (s_axil_bready) state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
`default_nettype wire
