`timescale 1ns/1ps
// APB4 memory slave for testing the AXI4-Lite to APB bridge (simulation only).
// Random wait states; word ERR_WORD answers PSLVERR and is not written.
// Checks: SETUP precedes ACCESS, payload stable through wait states,
// PSTRB zero on reads.
module apb_mem_model #(
    parameter integer WORDS = 64,
    parameter integer ERR_WORD = 63,
    parameter integer SEED = 5
) (
    input wire clk, rst_n,
    input wire psel, penable, pwrite,
    input wire [31:0] paddr, pwdata,
    input wire [3:0] pstrb,
    output reg [31:0] prdata,
    output reg pready, pslverr
);
    reg [31:0] mem [0:WORDS-1];
    integer seed, errors, waits, k, transfers;
    reg p_sel, p_en, p_wait;
    reg [68:0] p_payload;
    wire [5:0] word = paddr[7:2];

    task violation;
        input [8*48-1:0] msg;
        begin
            errors = errors + 1;
            if (errors <= 10) $display("[apb_mem] APB VIOLATION at %0t ns: %0s", $time, msg);
        end
    endtask

    initial begin
        seed = SEED; errors = 0; waits = 0; transfers = 0;
        p_sel = 0; p_en = 0; p_wait = 0; p_payload = 0;
        pready = 0; pslverr = 0; prdata = 0;
        for (k = 0; k < WORDS; k = k + 1) mem[k] = 32'b0;
    end

    // Drive the response for the current cycle on the falling edge.
    always @(negedge clk) begin
        if (psel && penable) begin
            pready = (waits >= 3) || (($random(seed) & 3) == 0);
            waits = pready ? 0 : waits + 1;
        end else begin
            pready = $random(seed);              // ignored outside ACCESS
            waits = 0;
        end
        pslverr = psel && penable && pready && (word == ERR_WORD);
        prdata = (psel && penable && pready && !pwrite) ? mem[word] : $random(seed);
    end

    always @(posedge clk) begin
        if (rst_n) begin
            if (penable && !psel) violation("PENABLE without PSEL");
            if (psel && penable && !(p_sel && (p_en ? p_wait : 1'b1))) violation("ACCESS without SETUP");
            if (p_wait && !(psel && penable)) violation("transfer abandoned in wait state");
            if (p_wait && {paddr, pwrite, pwdata, pstrb} !== p_payload) violation("payload changed in wait state");
            if (psel && !pwrite && pstrb !== 4'b0000) violation("PSTRB not zero on read");
            if (psel && penable && pready) begin
                transfers = transfers + 1;
                if (pwrite && word != ERR_WORD)
                    for (k = 0; k < 4; k = k + 1)
                        if (pstrb[k]) mem[word][8*k +: 8] = pwdata[8*k +: 8];
            end
            p_sel = psel; p_en = penable;
            p_wait = psel && penable && !pready;
            p_payload = {paddr, pwrite, pwdata, pstrb};
        end
    end
endmodule
