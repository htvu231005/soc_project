`default_nettype none
// AXI4-Lite slave -> single-cycle register strobes, for register banks such
// as the accelerator wrapper. One access per cycle (AR, or AW and W together;
// they alternate when both wait). reg_rdata and reg_err are combinational
// on reg_addr and are sampled in the strobe cycle; the response follows one
// cycle later and is held until accepted. reg_err gives SLVERR.
module soc_axil_regif (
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
    output reg s_axil_bvalid,
    input wire s_axil_bready,
    input wire [31:0] s_axil_araddr,
    input wire [2:0] s_axil_arprot,
    input wire s_axil_arvalid,
    output wire s_axil_arready,
    output reg [31:0] s_axil_rdata,
    output reg [1:0] s_axil_rresp,
    output reg s_axil_rvalid,
    input wire s_axil_rready,
    // register side
    output wire reg_we,                  // write strobe: reg_addr, reg_wdata, reg_wstrb
    output wire reg_re,                  // read strobe: reg_rdata sampled this cycle
    output wire [31:0] reg_addr,
    output wire [31:0] reg_wdata,
    output wire [3:0] reg_wstrb,
    input wire [31:0] reg_rdata,
    input wire reg_err
);
    wire want_rd = s_axil_arvalid && (!s_axil_rvalid || s_axil_rready);
    wire want_wr = s_axil_awvalid && s_axil_wvalid && (!s_axil_bvalid || s_axil_bready);
    reg prefer_wr;
    wire do_wr = want_wr && (!want_rd || prefer_wr);
    wire do_rd = want_rd && !do_wr;

    assign s_axil_arready = do_rd;
    assign s_axil_awready = do_wr;
    assign s_axil_wready = do_wr;
    assign reg_we = do_wr;
    assign reg_re = do_rd;
    assign reg_addr = do_wr ? s_axil_awaddr : s_axil_araddr;
    assign reg_wdata = s_axil_wdata;
    assign reg_wstrb = s_axil_wstrb;

    always @(posedge clk) begin
        if (!rst_n) begin
            prefer_wr <= 1'b0;
            s_axil_rvalid <= 1'b0; s_axil_rdata <= 32'b0; s_axil_rresp <= 2'b00;
            s_axil_bvalid <= 1'b0; s_axil_bresp <= 2'b00;
        end else begin
            if (want_rd && want_wr) prefer_wr <= !prefer_wr;
            if (do_rd) begin
                s_axil_rvalid <= 1'b1; s_axil_rdata <= reg_rdata;
                s_axil_rresp <= reg_err ? 2'b10 : 2'b00;
            end else if (s_axil_rready) begin
                s_axil_rvalid <= 1'b0;
            end
            if (do_wr) begin
                s_axil_bvalid <= 1'b1; s_axil_bresp <= reg_err ? 2'b10 : 2'b00;
            end else if (s_axil_bready) begin
                s_axil_bvalid <= 1'b0;
            end
        end
    end
endmodule
`default_nettype wire
