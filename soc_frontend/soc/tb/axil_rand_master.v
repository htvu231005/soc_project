`timescale 1ns/1ps
// Random AXI4-Lite master for slave unit tests (simulation only).
// Random AW/W/AR start delays (W may lead AW) and random RREADY/BREADY.
//  phase 1: sequential writes give every writable word a known value
//  phase 2: concurrent read and write streams; reads target words that phase
//           2 never writes, so responses are predictable in any order
//  phase 3: sequential read-back of every writable word
// KIND 0: memory of WORDS words; ERR_WORD (if >= 0) answers SLVERR, no effect.
// KIND 1: soc_accel register bank: A/B rows (words 4..11) read-write; ID,
//         CTRL, idle STATUS and the never-computed C (words 16..31) constant;
//         words 3 and 12..15 answer SLVERR.
// Plusargs: +SEED=<n> (combined with the SEED parameter), +TXN=<n>.
module axil_rand_master #(
    parameter [8*16-1:0] NAME = "master",
    parameter integer KIND = 0,
    parameter [31:0] BASE = 32'h0,
    parameter integer WORDS = 64,
    parameter integer ERR_WORD = -1,
    parameter integer SEED = 1
) (
    input wire clk, rst_n,
    output reg [31:0] awaddr, output reg awvalid, input wire awready,
    output reg [31:0] wdata, output reg [3:0] wstrb, output reg wvalid, input wire wready,
    input wire [1:0] bresp, input wire bvalid, output reg bready,
    output reg [31:0] araddr, output reg arvalid, input wire arready,
    input wire [31:0] rdata, input wire [1:0] rresp, input wire rvalid, output reg rready,
    output reg done
);
    localparam [1:0] OKAY = 2'b00, SLVERR = 2'b10;
    integer seed_r, seed_w, errors, ntxn, plus_seed, k, reads, writes;
    reg [31:0] refmem [0:WORDS-1];
    // reader stream
    integer r_word, r_n, ard, r_cnt;
    reg [31:0] r_val, r_data;
    reg [1:0] r_exp, r_resp;
    reg ar_ok, got_r;
    // writer stream
    integer w_word, w_n, awd, wd, w_cnt;
    reg [31:0] w_val;
    reg [3:0] w_strb;
    reg [1:0] w_exp, w_resp;
    reg aw_ok, w_ok, got_b;

    task fail;
        input [8*48-1:0] msg;
        input integer at_word;
        begin
            errors = errors + 1;
            if (errors <= 10) $display("[%0s] FAIL at %0t ns: %0s (word %0d)", NAME, $time, msg, at_word);
        end
    endtask

    function [31:0] merge;
        input [31:0] old_value, new_value;
        input [3:0] s;
        integer b;
        begin
            merge = old_value;
            for (b = 0; b < 4; b = b + 1)
                if (s[b]) merge[8*b +: 8] = new_value[8*b +: 8];
        end
    endfunction

    // Writer-only task: uses only writer variables.
    task axi_write;
        input [31:0] addr, data;
        input [3:0] s;
        output [1:0] resp;
        begin
            awd = $random(seed_w) & 3; wd = $random(seed_w) & 3;
            aw_ok = 0; w_ok = 0; got_b = 0; w_cnt = 0; resp = 2'bxx;
            while (!got_b) begin
                @(negedge clk);
                if (!aw_ok && awd > 0) awd = awd - 1;
                if (!w_ok && wd > 0) wd = wd - 1;
                awvalid = !aw_ok && awd == 0;
                if (awvalid) awaddr = addr;
                wvalid = !w_ok && wd == 0;
                if (wvalid) begin wdata = data; wstrb = s; end
                bready = $random(seed_w);
                @(posedge clk);
                if (awvalid && awready) aw_ok = 1;
                if (wvalid && wready) w_ok = 1;
                if (bvalid && bready) begin resp = bresp; got_b = 1; end
                w_cnt = w_cnt + 1;
                if (w_cnt > 500) begin fail("write timeout", addr[7:2]); got_b = 1; end
            end
            @(negedge clk);
            awvalid = 0; wvalid = 0; bready = 0;
        end
    endtask

    // Reader-only task: uses only reader variables.
    task axi_read;
        input [31:0] addr;
        output [31:0] data;
        output [1:0] resp;
        begin
            ard = $random(seed_r) & 3;
            ar_ok = 0; got_r = 0; r_cnt = 0; resp = 2'bxx; data = 32'bx;
            while (!got_r) begin
                @(negedge clk);
                if (!ar_ok && ard > 0) ard = ard - 1;
                arvalid = !ar_ok && ard == 0;
                if (arvalid) araddr = addr;
                rready = $random(seed_r);
                @(posedge clk);
                if (arvalid && arready) ar_ok = 1;
                if (rvalid && rready) begin data = rdata; resp = rresp; got_r = 1; end
                r_cnt = r_cnt + 1;
                if (r_cnt > 500) begin fail("read timeout", addr[7:2]); got_r = 1; end
            end
            @(negedge clk);
            arvalid = 0; rready = 0;
        end
    endtask

    // Expected value and response of a word phase 2 never writes.
    task expect_static;
        input integer w;
        output [31:0] v;
        output [1:0] r;
        begin
            r = OKAY; v = 32'b0;
            if (KIND == 0) begin
                if (w == ERR_WORD) r = SLVERR; else v = refmem[w];
            end else begin
                if (w == 0) v = 32'hACC0_0002;
                else if (w == 1 || w == 2 || (w >= 16 && w <= 31)) v = 32'b0;
                else if (w >= 4 && w <= 11) v = refmem[w];
                else r = SLVERR;
            end
        end
    endtask

    initial begin
        if (!$value$plusargs("SEED=%d", plus_seed)) plus_seed = 1;
        if (!$value$plusargs("TXN=%d", ntxn)) ntxn = 2000;
        seed_r = plus_seed * 7919 + SEED * 31; seed_w = plus_seed * 104729 + SEED * 37;
        errors = 0; done = 0; reads = 0; writes = 0;
        awaddr = 0; awvalid = 0; wdata = 0; wstrb = 0; wvalid = 0; bready = 0;
        araddr = 0; arvalid = 0; rready = 0;
        for (k = 0; k < WORDS; k = k + 1) refmem[k] = 32'b0;
        wait (rst_n === 1'b1);
        // phase 1: known contents
        for (w_word = (KIND == 0) ? 0 : 4; w_word < ((KIND == 0) ? WORDS : 12); w_word = w_word + 1) begin
            if (!(KIND == 0 && w_word == ERR_WORD)) begin
                w_val = $random(seed_w);
                axi_write(BASE + w_word * 4, w_val, 4'b1111, w_resp);
                if (w_resp !== OKAY) fail("phase 1 BRESP", w_word);
                refmem[w_word] = w_val;
            end
        end
        // phase 2: concurrent streams
        fork
            for (r_n = 0; r_n < ntxn; r_n = r_n + 1) begin
                k = $random(seed_r) & 15;
                if (KIND == 0) begin
                    r_word = $random(seed_r) & (WORDS/2 - 1);
                    if (ERR_WORD >= 0 && k == 0) r_word = ERR_WORD;
                end else begin
                    // constants 0, 1, 2, C words 16..31; errors 3, 12..15
                    if (k < 3) r_word = k;
                    else if (k < 12) r_word = 16 + ($random(seed_r) & 15);
                    else if (k == 12) r_word = 3;
                    else r_word = 12 + (k - 13);
                end
                expect_static(r_word, r_val, r_exp);
                axi_read(BASE + r_word * 4, r_data, r_resp);
                reads = reads + 1;
                if (r_resp !== r_exp) fail("RRESP", r_word);
                else if (r_exp == OKAY && r_data !== r_val) fail("RDATA", r_word);
            end
            for (w_n = 0; w_n < ntxn; w_n = w_n + 1) begin
                if (KIND == 0) begin
                    w_word = WORDS/2 + ($random(seed_w) & (WORDS/2 - 1));
                    if (ERR_WORD >= 0 && ($random(seed_w) & 15) == 0) w_word = ERR_WORD;
                    w_exp = (w_word == ERR_WORD) ? SLVERR : OKAY;
                end else begin
                    w_cnt = $random(seed_w) & 15;
                    w_word = (w_cnt < 12) ? 4 + (w_cnt & 7) : (w_cnt == 12) ? 3 : 12 + (w_cnt - 13);
                    w_exp = (w_word >= 4 && w_word <= 11) ? OKAY : SLVERR;
                end
                w_val = $random(seed_w);
                w_strb = $random(seed_w);
                axi_write(BASE + w_word * 4, w_val, w_strb, w_resp);
                writes = writes + 1;
                if (w_resp !== w_exp) fail("BRESP", w_word);
                else if (w_exp == OKAY) refmem[w_word] = merge(refmem[w_word], w_val, w_strb);
            end
        join
        // phase 3: read back everything writable
        for (r_word = (KIND == 0) ? 0 : 4; r_word < ((KIND == 0) ? WORDS : 12); r_word = r_word + 1) begin
            if (!(KIND == 0 && r_word == ERR_WORD)) begin
                axi_read(BASE + r_word * 4, r_data, r_resp);
                if (r_resp !== OKAY || r_data !== refmem[r_word]) fail("phase 3 read-back", r_word);
            end
        end
        $display("[%0s] %0d reads, %0d writes, %0d errors", NAME, reads, writes, errors);
        done = 1;
    end
endmodule
