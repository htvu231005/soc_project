`default_nettype none
// APB UART: 8 data bits, no parity, 1 stop bit, TX and RX FIFOs of 2**FIFO_AW.
//  0x00 TXDATA  W  [7:0] queue a byte (dropped and TX_OVF set when full)
//               R  [31] TX FIFO full
//  0x04 RXDATA  R  [7:0] oldest byte, [31] RX FIFO empty (byte invalid);
//                  reading a non-empty FIFO removes the byte
//  0x08 STATUS  R  [0] tx_full [1] tx_empty [2] tx_idle (FIFO empty, line idle)
//                  [3] rx_valid [4] rx_full [5] rx_overrun [6] rx_frame_err
//                  [7] tx_overflow; bits 5..7 are sticky
//               W  write 1 to bits 5..7 to clear them
//  0x0C DIV     [15:0] clock cycles per bit, >= 4; reset value DEFAULT_DIV
module soc_uart #(
    parameter [15:0] DEFAULT_DIV = 16'd434,   // 50 MHz / 115200 baud
    parameter integer FIFO_AW = 2
) (
    input wire clk, rst_n,
    input wire psel, penable, pwrite,
    input wire [11:0] paddr,
    input wire [31:0] pwdata,
    input wire [3:0] pstrb,
    output reg [31:0] prdata,
    output wire pready,
    output reg pslverr,
    output wire uart_tx,
    input wire uart_rx
);
    localparam [9:0] TXDATA = 10'd0, RXDATA = 10'd1, STATUS = 10'd2, DIV = 10'd3;
    assign pready = 1'b1;
    wire wr = psel && penable && pwrite;
    wire rd = psel && penable && !pwrite;
    wire [9:0] word = paddr[11:2];

    reg [15:0] div;
    reg rx_overrun, rx_frame_err, tx_overflow;

    // ---------------- transmitter ----------------
    wire txf_full, txf_empty;
    wire [7:0] txf_dout;
    reg [9:0] tx_shift;      // all ones while idle, so uart_tx comes from a flop
    reg [3:0] tx_bits;       // shifts left in the current frame
    reg [15:0] tx_cnt;
    reg tx_busy;
    wire tx_push = wr && (word == TXDATA) && pstrb[0];
    wire tx_pop = !tx_busy && !txf_empty;
    assign uart_tx = tx_shift[0];
    soc_fifo #(.W(8), .AW(FIFO_AW)) u_txf (
        .clk(clk), .rst_n(rst_n), .push(tx_push), .pop(tx_pop), .din(pwdata[7:0]),
        .dout(txf_dout), .full(txf_full), .empty(txf_empty)
    );
    always @(posedge clk) begin
        if (!rst_n) begin
            tx_shift <= 10'h3ff; tx_bits <= 4'd0; tx_cnt <= 16'd0; tx_busy <= 1'b0;
        end else if (tx_pop) begin
            tx_shift <= {1'b1, txf_dout, 1'b0};
            tx_bits <= 4'd9; tx_cnt <= div - 16'd1; tx_busy <= 1'b1;
        end else if (tx_busy) begin
            if (tx_cnt != 16'd0) begin
                tx_cnt <= tx_cnt - 16'd1;
            end else if (tx_bits == 4'd0) begin
                tx_busy <= 1'b0;                 // stop bit has lasted a full bit
            end else begin
                tx_shift <= {1'b1, tx_shift[9:1]};
                tx_bits <= tx_bits - 4'd1; tx_cnt <= div - 16'd1;
            end
        end
    end

    // ---------------- receiver ----------------
    reg rx_meta, rx_sync, rx_prev;   // rx_prev: rx_sync one cycle earlier
    reg [15:0] rx_cnt;
    reg [3:0] rx_bits;       // 0 start check, 1..8 data, 9 stop
    reg [7:0] rx_shift;
    reg rx_busy;
    wire rxf_full, rxf_empty;
    wire [7:0] rxf_dout;
    wire rx_sample = rx_busy && (rx_cnt == 16'd0);
    wire rx_stop_ok = rx_sample && (rx_bits == 4'd9) && rx_sync;
    wire rx_push = rx_stop_ok && !rxf_full;
    wire rx_pop = rd && (word == RXDATA) && !rxf_empty;
    // Delay from the start edge to the first sample. The edge is seen two to
    // three cycles late (rx_meta, rx_sync, then rx_prev && !rx_sync) and the
    // sample uses rx_sync, so bit k is sampled ceil(div/2) - 1 + phase cycles
    // into it, phase in (0, 1]: between one cycle before and half a cycle
    // after the bit centre. Tolerated baud error (stop bit is the last sample):
    //   DIV = 4: -5.0 % / +2.7 %   DIV = 5: -4.0 % / +4.4 %   DIV >= 6: +-3.7 % or better
    // With only four samples per bit and one cycle of edge uncertainty, no
    // whole-cycle offset reaches +-3 % at DIV = 4. (The earlier div/2 - 1 gave
    // -2.5 % / +5.6 % at DIV = 4 and was worse on its weak side at every even DIV.)
    wire [15:0] ceil_half = {1'b0, div[15:1]} + {15'd0, div[0]};
    wire [15:0] half_div = (ceil_half < 16'd2) ? 16'd0 : ceil_half - 16'd2;
    soc_fifo #(.W(8), .AW(FIFO_AW)) u_rxf (
        .clk(clk), .rst_n(rst_n), .push(rx_push), .pop(rx_pop), .din(rx_shift),
        .dout(rxf_dout), .full(rxf_full), .empty(rxf_empty)
    );
    always @(posedge clk) begin
        if (!rst_n) begin
            rx_meta <= 1'b1; rx_sync <= 1'b1; rx_prev <= 1'b1;
            rx_cnt <= 16'd0; rx_bits <= 4'd0; rx_shift <= 8'd0; rx_busy <= 1'b0;
        end else begin
            rx_meta <= uart_rx; rx_sync <= rx_meta; rx_prev <= rx_sync;
            if (!rx_busy) begin
                // Start only on a falling edge: after a framing error the line may
                // still be low (bad stop bit, break) and must return high first.
                if (rx_prev && !rx_sync) begin
                    rx_busy <= 1'b1; rx_bits <= 4'd0; rx_cnt <= half_div;
                end
            end else if (rx_cnt != 16'd0) begin
                rx_cnt <= rx_cnt - 16'd1;
            end else begin
                rx_cnt <= div - 16'd1;
                if (rx_bits == 4'd0) begin
                    if (rx_sync) rx_busy <= 1'b0; // glitch, not a start bit
                    else rx_bits <= 4'd1;
                end else if (rx_bits != 4'd9) begin
                    rx_shift <= {rx_sync, rx_shift[7:1]};
                    rx_bits <= rx_bits + 4'd1;
                end else begin
                    rx_busy <= 1'b0;
                end
            end
        end
    end

    // ---------------- registers ----------------
    always @(posedge clk) begin
        if (!rst_n) begin
            div <= DEFAULT_DIV;
            rx_overrun <= 1'b0; rx_frame_err <= 1'b0; tx_overflow <= 1'b0;
        end else begin
            if (wr && word == DIV) begin
                if (pstrb[0]) div[7:0] <= pwdata[7:0];
                if (pstrb[1]) div[15:8] <= pwdata[15:8];
            end
            if (wr && word == STATUS && pstrb[0]) begin
                if (pwdata[5]) rx_overrun <= 1'b0;
                if (pwdata[6]) rx_frame_err <= 1'b0;
                if (pwdata[7]) tx_overflow <= 1'b0;
            end
            // New events win over a clear in the same cycle.
            if (rx_stop_ok && rxf_full) rx_overrun <= 1'b1;
            if (rx_sample && rx_bits == 4'd9 && !rx_sync) rx_frame_err <= 1'b1;
            if (tx_push && txf_full) tx_overflow <= 1'b1;
        end
    end

    wire tx_idle = txf_empty && !tx_busy;
    always @* begin
        prdata = 32'b0; pslverr = 1'b0;
        case (word)
            TXDATA: prdata = {txf_full, 31'b0};
            RXDATA: prdata = {rxf_empty, 23'b0, rxf_empty ? 8'h00 : rxf_dout};
            STATUS: prdata = {24'b0, tx_overflow, rx_frame_err, rx_overrun,
                              rxf_full, !rxf_empty, tx_idle, txf_empty, txf_full};
            DIV:    prdata = {16'b0, div};
            default: pslverr = psel;
        endcase
    end
endmodule
`default_nettype wire
