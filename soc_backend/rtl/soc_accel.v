`default_nettype none
// Accelerator slot: AXI4-Lite wrapper around the Lab 2 accelerator_top, a 4x4
// systolic array computing C = A x B (or C += A x B) on signed 8-bit
// matrices with 20-bit accumulators. Window 0x2000_0000, 64 KiB.
//  0x00        ID      R   32'hACC0_0002
//  0x04        CTRL    W   [0] start; [1] accumulate (keep C, add A x B);
//                          ignored while busy; reads as zero
//  0x08        STATUS  R   [0] busy [1] done (sticky)
//                      W   write 1 to bit 1 to clear done; start also clears it
//  0x10..0x1C  A_ROWi  RW  A[i][j] in byte j (signed)
//  0x20..0x2C  B_ROWk  RW  B[k][j] in byte j (signed)
//  0x40..0x7C  C[i][j] R   at 0x40 + (4*i + j)*4, sign-extended to 32 bit
// Other offsets answer SLVERR. A and B must not change while busy.
//
// The array needs A row i delayed by i cycles and B column j delayed by j
// cycles: during busy cycle t (0..9) row input i is A[i][t-i] and column input
// j is B[t-j][j], zero outside 0..3. PE(i,j) then sees A[i][k] and B[k][j]
// together at t = i+j+k; the array's 10-cycle busy window covers k = 0..3.
module soc_accel (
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
    output wire s_axil_bvalid,
    input wire s_axil_bready,
    input wire [31:0] s_axil_araddr,
    input wire [2:0] s_axil_arprot,
    input wire s_axil_arvalid,
    output wire s_axil_arready,
    output wire [31:0] s_axil_rdata,
    output wire [1:0] s_axil_rresp,
    output wire s_axil_rvalid,
    input wire s_axil_rready,
    output wire irq                 // done, for a future interrupt controller
);
    localparam [31:0] ACCEL_ID = 32'hACC0_0002;

    wire reg_we, reg_re, reg_err;
    wire [31:0] reg_addr, reg_wdata;
    wire [3:0] reg_wstrb;
    reg [31:0] reg_rdata;
    reg mapped;
    soc_axil_regif u_if (
        .clk(clk), .rst_n(rst_n),
        .s_axil_awaddr(s_axil_awaddr), .s_axil_awprot(s_axil_awprot),
        .s_axil_awvalid(s_axil_awvalid), .s_axil_awready(s_axil_awready),
        .s_axil_wdata(s_axil_wdata), .s_axil_wstrb(s_axil_wstrb),
        .s_axil_wvalid(s_axil_wvalid), .s_axil_wready(s_axil_wready),
        .s_axil_bresp(s_axil_bresp), .s_axil_bvalid(s_axil_bvalid), .s_axil_bready(s_axil_bready),
        .s_axil_araddr(s_axil_araddr), .s_axil_arprot(s_axil_arprot),
        .s_axil_arvalid(s_axil_arvalid), .s_axil_arready(s_axil_arready),
        .s_axil_rdata(s_axil_rdata), .s_axil_rresp(s_axil_rresp),
        .s_axil_rvalid(s_axil_rvalid), .s_axil_rready(s_axil_rready),
        .reg_we(reg_we), .reg_re(reg_re), .reg_addr(reg_addr), .reg_wdata(reg_wdata),
        .reg_wstrb(reg_wstrb), .reg_rdata(reg_rdata), .reg_err(reg_err)
    );

    wire [13:0] word = reg_addr[15:2];
    wire [31:0] bmask = {{8{reg_wstrb[3]}}, {8{reg_wstrb[2]}}, {8{reg_wstrb[1]}}, {8{reg_wstrb[0]}}};
    reg [31:0] a_row [0:3];
    reg [31:0] b_row [0:3];
    reg done_flag, acc_done_q;
    reg [3:0] t;                    // busy-cycle index, holds >= 10 when idle
    wire busy, acc_done;
    wire start = reg_we && (word == 14'd1) && reg_wstrb[0] && reg_wdata[0] && !busy;
    wire clear = start && !reg_wdata[1];
    assign irq = done_flag;
    assign reg_err = !mapped;

    // Skewed operand feed.
    function [7:0] a_feed;
        input integer i;
        input [3:0] tt;
        reg [31:0] row;
        begin
            row = a_row[i];
            a_feed = (tt >= i && tt - i < 4) ? row[8*(tt - i) +: 8] : 8'd0;
        end
    endfunction
    function [7:0] b_feed;
        input integer j;
        input [3:0] tt;
        reg [31:0] row;
        begin
            row = (tt >= j && tt - j < 4) ? b_row[tt - j] : 32'd0;
            b_feed = row[8*j +: 8];
        end
    endfunction

    // C readout: the row is chosen by the address being read.
    wire [1:0] c_row = reg_addr[5:4];
    wire [1:0] c_col = reg_addr[3:2];
    wire [19:0] res0, res1, res2, res3;
    accelerator_top u_array (
        .clk(clk), .rst_n(rst_n), .start(start), .clear(clear),
        .row_sel(4'b0001 << c_row),
        .a_row0(a_feed(0, t)), .a_row1(a_feed(1, t)), .a_row2(a_feed(2, t)), .a_row3(a_feed(3, t)),
        .b_col0(b_feed(0, t)), .b_col1(b_feed(1, t)), .b_col2(b_feed(2, t)), .b_col3(b_feed(3, t)),
        .res_out0(res0), .res_out1(res1), .res_out2(res2), .res_out3(res3),
        .busy(busy), .done(acc_done)
    );
    reg [19:0] c_sel;
    always @* begin
        case (c_col)
            2'd0: c_sel = res0;
            2'd1: c_sel = res1;
            2'd2: c_sel = res2;
            default: c_sel = res3;
        endcase
    end

    always @* begin
        reg_rdata = 32'b0; mapped = 1'b1;
        if (word == 14'd0) reg_rdata = ACCEL_ID;
        else if (word == 14'd1) reg_rdata = 32'b0;
        else if (word == 14'd2) reg_rdata = {30'b0, done_flag, busy};
        else if (word >= 14'd4 && word <= 14'd7) reg_rdata = a_row[word[1:0]];
        else if (word >= 14'd8 && word <= 14'd11) reg_rdata = b_row[word[1:0]];
        else if (word >= 14'd16 && word <= 14'd31) reg_rdata = {{12{c_sel[19]}}, c_sel};
        else mapped = 1'b0;
    end

    integer n;
    always @(posedge clk) begin
        if (!rst_n) begin
            for (n = 0; n < 4; n = n + 1) begin a_row[n] <= 32'b0; b_row[n] <= 32'b0; end
            done_flag <= 1'b0; acc_done_q <= 1'b0; t <= 4'd15;
        end else begin
            if (reg_we && word >= 14'd4 && word <= 14'd7)
                a_row[word[1:0]] <= (a_row[word[1:0]] & ~bmask) | (reg_wdata & bmask);
            if (reg_we && word >= 14'd8 && word <= 14'd11)
                b_row[word[1:0]] <= (b_row[word[1:0]] & ~bmask) | (reg_wdata & bmask);
            if (start) t <= 4'd0;
            else if (busy) t <= t + 4'd1;
            acc_done_q <= acc_done;
            if (reg_we && word == 14'd2 && reg_wstrb[0] && reg_wdata[1]) done_flag <= 1'b0;
            if (start) done_flag <= 1'b0;
            if (acc_done && !acc_done_q) done_flag <= 1'b1;
        end
    end
endmodule
`default_nettype wire
