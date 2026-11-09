`timescale 1ns/1ps
// Randomized test of soc_axil_xbar with 3 masters and 3 slaves.
//  Masters: independent read and write engines with random RREADY/BREADY.
//    The read engine may present the next AR while waiting for R. The write
//    engine queues up to two writes and drives each channel with the oldest
//    entry not yet sent on it, so W may lead its AW and the next write's W
//    may appear while the previous AW still waits; the crossbar must hold
//    the second write off (one write in flight per master).
//    Each master reads words nobody writes and writes its own words, so every
//    response is predictable regardless of arbitration order.
//  Slaves: random ARREADY/AWREADY/WREADY, AW and W accepted separately,
//    response latency 1..4 cycles; slave 2 answers SLVERR for word 15.
//  Checks: response code and read data per master, final slave memories
//    against the reference, axil_checker on all six ports, round-robin
//    fairness, coverage goals.
// Plusargs: +SEED=<n> +TXN=<reads and writes per master>
module tb_axil_xbar;
    localparam integer NM = 3, NS = 3;
    // Slave s: 16 words at s * 0x1000_0000. Master 2 may reach slave 0 only.
    localparam [NS*32-1:0] BASE = {32'h2000_0000, 32'h1000_0000, 32'h0000_0000};
    localparam [NS*32-1:0] MASK = {NS{32'hFFFF_FFC0}};
    localparam [NM*NS-1:0] ALLOW = {3'b001, 3'b111, 3'b111};
    localparam [1:0] OKAY = 2'b00, SLVERR = 2'b10, DECERR = 2'b11;

    reg clk = 1'b0;
    always #5 clk = ~clk;
    reg rst_n = 1'b0;

    // master side
    reg [NM*32-1:0] awaddr, wdata, araddr;
    reg [NM*4-1:0] wstrb;
    reg [NM-1:0] awvalid, wvalid, arvalid, bready, rready;
    wire [NM-1:0] awready, wready, arready, bvalid, rvalid;
    wire [NM*2-1:0] bresp, rresp;
    wire [NM*32-1:0] rdata;
    // slave side
    wire [NS*32-1:0] s_awaddr, s_wdata, s_araddr;
    wire [NS*3-1:0] s_awprot, s_arprot;
    wire [NS*4-1:0] s_wstrb;
    wire [NS-1:0] s_awvalid, s_wvalid, s_arvalid, s_bready, s_rready;
    reg [NS-1:0] s_awready, s_wready, s_arready, s_bvalid, s_rvalid;
    reg [NS*2-1:0] s_bresp, s_rresp;
    reg [NS*32-1:0] s_rdata;

    soc_axil_xbar #(.NM(NM), .NS(NS), .S_BASE(BASE), .S_MASK(MASK), .S_ALLOW(ALLOW)) dut (
        .clk(clk), .rst_n(rst_n),
        .s_axil_awaddr(awaddr), .s_axil_awprot({NM{3'b000}}), .s_axil_awvalid(awvalid),
        .s_axil_awready(awready), .s_axil_wdata(wdata), .s_axil_wstrb(wstrb),
        .s_axil_wvalid(wvalid), .s_axil_wready(wready), .s_axil_bresp(bresp),
        .s_axil_bvalid(bvalid), .s_axil_bready(bready), .s_axil_araddr(araddr),
        .s_axil_arprot({NM{3'b000}}), .s_axil_arvalid(arvalid), .s_axil_arready(arready),
        .s_axil_rdata(rdata), .s_axil_rresp(rresp), .s_axil_rvalid(rvalid), .s_axil_rready(rready),
        .m_axil_awaddr(s_awaddr), .m_axil_awprot(s_awprot), .m_axil_awvalid(s_awvalid),
        .m_axil_awready(s_awready), .m_axil_wdata(s_wdata), .m_axil_wstrb(s_wstrb),
        .m_axil_wvalid(s_wvalid), .m_axil_wready(s_wready), .m_axil_bresp(s_bresp),
        .m_axil_bvalid(s_bvalid), .m_axil_bready(s_bready), .m_axil_araddr(s_araddr),
        .m_axil_arprot(s_arprot), .m_axil_arvalid(s_arvalid), .m_axil_arready(s_arready),
        .m_axil_rdata(s_rdata), .m_axil_rresp(s_rresp), .m_axil_rvalid(s_rvalid), .m_axil_rready(s_rready)
    );

    // Protocol checkers on every port.
    genvar gi;
    generate
        for (gi = 0; gi < NM; gi = gi + 1) begin : g_mchk
            axil_checker #(.NAME("xbar_mport"), .MAX_OUT(1)) chk (
                .clk(clk), .rst_n(rst_n),
                .awaddr(awaddr[gi*32 +: 32]), .awprot(3'b000), .awvalid(awvalid[gi]), .awready(awready[gi]),
                .wdata(wdata[gi*32 +: 32]), .wstrb(wstrb[gi*4 +: 4]), .wvalid(wvalid[gi]), .wready(wready[gi]),
                .bresp(bresp[gi*2 +: 2]), .bvalid(bvalid[gi]), .bready(bready[gi]),
                .araddr(araddr[gi*32 +: 32]), .arprot(3'b000), .arvalid(arvalid[gi]), .arready(arready[gi]),
                .rdata(rdata[gi*32 +: 32]), .rresp(rresp[gi*2 +: 2]), .rvalid(rvalid[gi]), .rready(rready[gi])
            );
        end
        for (gi = 0; gi < NS; gi = gi + 1) begin : g_schk
            axil_checker #(.NAME("xbar_sport"), .MAX_OUT(1)) chk (
                .clk(clk), .rst_n(rst_n),
                .awaddr(s_awaddr[gi*32 +: 32]), .awprot(s_awprot[gi*3 +: 3]), .awvalid(s_awvalid[gi]), .awready(s_awready[gi]),
                .wdata(s_wdata[gi*32 +: 32]), .wstrb(s_wstrb[gi*4 +: 4]), .wvalid(s_wvalid[gi]), .wready(s_wready[gi]),
                .bresp(s_bresp[gi*2 +: 2]), .bvalid(s_bvalid[gi]), .bready(s_bready[gi]),
                .araddr(s_araddr[gi*32 +: 32]), .arprot(s_arprot[gi*3 +: 3]), .arvalid(s_arvalid[gi]), .arready(s_arready[gi]),
                .rdata(s_rdata[gi*32 +: 32]), .rresp(s_rresp[gi*2 +: 2]), .rvalid(s_rvalid[gi]), .rready(s_rready[gi])
            );
        end
    endgenerate

    integer seed, seed0, ntxn, cycle, errors, m, s, t, k, idx, lat, mode, e0, e1;
    // ---- read engines ----
    integer r_state [0:NM-1];          // 0 idle, 1 AR presented, 2 waiting R
    reg r_pre [0:NM-1];                // next AR presented while waiting R
    integer r_done [0:NM-1], r_wait [0:NM-1];
    reg [1:0] r_exp_resp [0:NM-1];
    reg [31:0] r_exp_data [0:NM-1];
    // ---- write engines: two-entry queue per master, entry index m*2+{0,1} ----
    reg wq_v [0:NM*2-1], wq_aws [0:NM*2-1], wq_ws [0:NM*2-1];   // valid, AW sent, W sent
    reg [31:0] wq_addr [0:NM*2-1], wq_data [0:NM*2-1];
    reg [3:0] wq_strb [0:NM*2-1];
    reg [1:0] wq_exp [0:NM*2-1];
    integer wq_slv [0:NM*2-1], wq_word [0:NM*2-1], wq_awd [0:NM*2-1], wq_wd [0:NM*2-1];
    integer w_head [0:NM-1], w_made [0:NM-1], w_done [0:NM-1], b_wait [0:NM-1];
    integer aw_ent [0:NM-1], w_ent [0:NM-1];      // entry shown on the AW / W bus
    // ---- memories ----
    reg [31:0] rmem [0:NS*16-1];       // reference, updated when B returns OKAY
    reg [31:0] smem [0:NS*16-1];       // slave storage
    // ---- slave models ----
    reg sr_busy [0:NS-1], sr_wait [0:NS-1];
    reg sw_aw [0:NS-1], sw_w [0:NS-1], sw_busy [0:NS-1], sw_wait [0:NS-1];
    integer sr_cnt [0:NS-1], sw_cnt [0:NS-1];
    reg [31:0] sw_addr [0:NS-1], sw_data [0:NS-1];
    reg [3:0] sw_strb [0:NS-1];
    reg [1:0] sr_resp_q [0:NS-1], sw_resp_q [0:NS-1];
    reg [31:0] sr_data_q [0:NS-1];
    // ---- coverage and fairness ----
    integer cov_ar_contend, cov_aw_contend, cov_r_b2b, cov_w_b2b, cov_w_first, cov_w_ahead;
    integer cov_decerr, cov_slverr, cov_rbp, cov_bbp, cov_concurrent, cov_pre;
    integer n_req, low, fair_r_tot, fair_r_low, fair_w_tot, fair_w_low, total_viol;
    // Saturation phase: every master keeps hitting slave 0 back to back.
    // Round-robin bounds each master's wait; fixed priority starves one.
    reg sat;
    integer r_starve [0:NM-1], w_starve [0:NM-1], max_starve;
    reg all_done;

    task fail;
        input [8*64-1:0] msg;
        begin
            $display("FAIL cycle %0d: %0s", cycle, msg);
            errors = errors + 1;
            if (errors > 10) begin $display("TEST FAILED"); $finish; end
        end
    endtask

    // Reference decode, written independently of the RTL: slave = addr[31:28].
    function integer decode;
        input integer master;
        input [31:0] a;
        begin
            decode = -1;
            if (a[31:28] < NS && a[27:6] == 0 && ALLOW[master*NS + a[31:28]])
                decode = a[31:28];
        end
    endfunction

    function [1:0] expect_resp;
        input integer master;
        input [31:0] a;
        integer d;
        begin
            d = decode(master, a);
            if (d < 0) expect_resp = DECERR;
            else if (d == 2 && a[5:2] == 15) expect_resp = SLVERR;
            else expect_resp = OKAY;
        end
    endfunction

    function [31:0] merge;
        input [31:0] old_value, new_value;
        input [3:0] strb;
        integer b;
        begin
            merge = old_value;
            for (b = 0; b < 4; b = b + 1)
                if (strb[b]) merge[8*b +: 8] = new_value[8*b +: 8];
        end
    endfunction

    // Random address. Reads: own read words m*4+2..3, shared 12..15.
    // Writes: own write words m*4+0..1; word 15 of slave 2 tests SLVERR.
    function [31:0] pick_addr;
        input integer master, is_write;
        integer kind, slv, word;
        begin
            kind = $random(seed) & 15;
            if (sat) kind = kind & 1;                // slave 0, mapped
            slv = (kind >> 1) % 3;
            if (is_write) word = ((kind & 1) == 0) ? master*4 : master*4 + 1;
            else word = ((kind & 1) == 0) ? master*4 + 2 + (($random(seed) >> 3) & 1)
                                          : 12 + (($random(seed) >> 3) & 3);
            if (is_write && slv == 2 && (($random(seed) & 7) == 0)) word = 15;
            if (kind == 14) pick_addr = 32'h3000_0000 + word * 4;                     // unmapped
            else if (kind == 15) pick_addr = BASE[slv*32 +: 32] + 32'h40 + word * 4;  // outside window
            else pick_addr = BASE[slv*32 +: 32] + word * 4;
        end
    endfunction

    task new_write;
        input integer master, e;
        begin
            wq_v[e] = 1; wq_aws[e] = 0; wq_ws[e] = 0;
            wq_addr[e] = pick_addr(master, 1);
            wq_data[e] = $random(seed); wq_strb[e] = $random(seed);
            wq_awd[e] = $random(seed) & 3; wq_wd[e] = $random(seed) & 3;
            wq_exp[e] = expect_resp(master, wq_addr[e]);
            wq_slv[e] = decode(master, wq_addr[e]); wq_word[e] = wq_addr[e][5:2];
            w_made[master] = w_made[master] + 1;
        end
    endtask

    initial begin
        if (!$value$plusargs("SEED=%d", seed)) seed = 1;
        seed0 = seed;
        if (!$value$plusargs("TXN=%d", ntxn)) ntxn = 3000;
        errors = 0; cycle = 0;
        cov_ar_contend = 0; cov_aw_contend = 0; cov_r_b2b = 0; cov_w_b2b = 0; cov_w_first = 0;
        cov_w_ahead = 0; cov_decerr = 0; cov_slverr = 0; cov_rbp = 0; cov_bbp = 0;
        cov_concurrent = 0; cov_pre = 0;
        fair_r_tot = 0; fair_r_low = 0; fair_w_tot = 0; fair_w_low = 0; max_starve = 0; sat = 0;
        awaddr = 0; wdata = 0; araddr = 0; wstrb = 0;
        awvalid = 0; wvalid = 0; arvalid = 0; bready = 0; rready = 0;
        s_awready = 0; s_wready = 0; s_arready = 0; s_bvalid = 0; s_rvalid = 0;
        s_bresp = 0; s_rresp = 0; s_rdata = 0;
        for (m = 0; m < NM; m = m + 1) begin
            r_state[m] = 0; r_pre[m] = 0; r_done[m] = 0; r_wait[m] = 0;
            w_head[m] = 0; w_made[m] = 0; w_done[m] = 0; b_wait[m] = 0;
            aw_ent[m] = -1; w_ent[m] = -1; r_starve[m] = 0; w_starve[m] = 0;
        end
        for (t = 0; t < NM*2; t = t + 1) begin wq_v[t] = 0; wq_aws[t] = 0; wq_ws[t] = 0; end
        for (s = 0; s < NS; s = s + 1) begin
            sr_busy[s] = 0; sr_wait[s] = 0; sw_aw[s] = 0; sw_w[s] = 0;
            sw_busy[s] = 0; sw_wait[s] = 0; sr_cnt[s] = 0; sw_cnt[s] = 0;
        end
        for (t = 0; t < NS*16; t = t + 1) begin
            rmem[t] = $random(seed); smem[t] = rmem[t];
        end
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
    end

    // ---------------- stimulus on the falling edge ----------------
    always @(negedge clk) if (rst_n) begin
        // phases of 1000 cycles: 0 always ready, 1-2 random, 3 heavy backpressure, 4 saturation
        sat = ((cycle / 1000) % 5) == 4;
        mode = sat ? 0 : (cycle / 1000) % 5;
        for (s = 0; s < NS; s = s + 1) begin
            s_arready[s] = (mode == 0) ? 1'b1 : (mode == 3) ? (($random(seed) & 3) == 0) : $random(seed);
            s_awready[s] = (mode == 0) ? 1'b1 : (mode == 3) ? (($random(seed) & 3) == 0) : $random(seed);
            s_wready[s] = (mode == 0) ? 1'b1 : (mode == 3) ? (($random(seed) & 3) == 0) : $random(seed);
        end
        for (m = 0; m < NM; m = m + 1) begin
            rready[m] = (mode == 0) ? 1'b1 : $random(seed);
            bready[m] = (mode == 0) ? 1'b1 : $random(seed);
            // read engine
            if (r_state[m] == 0 && r_done[m] < ntxn && (($random(seed) & 1) || sat)) begin
                araddr[m*32 +: 32] = pick_addr(m, 0);
                arvalid[m] = 1'b1; r_state[m] = 1;
            end else if (r_state[m] == 2 && !r_pre[m] && r_done[m] + 1 < ntxn &&
                         (($random(seed) & 7) == 0)) begin
                araddr[m*32 +: 32] = pick_addr(m, 0);
                arvalid[m] = 1'b1; r_pre[m] = 1; cov_pre = cov_pre + 1;
            end
            // write engine: create, then drive AW and W from the oldest unsent entry
            e0 = m*2 + w_head[m]; e1 = m*2 + 1 - w_head[m];
            if (w_made[m] < ntxn) begin
                if (!wq_v[e0]) begin
                    if (($random(seed) & 1) || sat) new_write(m, e0);
                end else if (!wq_v[e1] && (($random(seed) & 7) == 0)) begin
                    new_write(m, e1); cov_pre = cov_pre + 1;
                end
            end
            if (!awvalid[m]) begin
                k = (wq_v[e0] && !wq_aws[e0]) ? e0 : (wq_v[e1] && !wq_aws[e1]) ? e1 : -1;
                if (k >= 0) begin
                    if (wq_awd[k] == 0) begin
                        awaddr[m*32 +: 32] = wq_addr[k]; awvalid[m] = 1'b1; aw_ent[m] = k;
                    end else wq_awd[k] = wq_awd[k] - 1;
                end
            end
            if (!wvalid[m]) begin
                k = (wq_v[e0] && !wq_ws[e0]) ? e0 : (wq_v[e1] && !wq_ws[e1]) ? e1 : -1;
                if (k >= 0) begin
                    if (wq_wd[k] == 0) begin
                        wdata[m*32 +: 32] = wq_data[k]; wstrb[m*4 +: 4] = wq_strb[k];
                        wvalid[m] = 1'b1; w_ent[m] = k;
                    end else wq_wd[k] = wq_wd[k] - 1;
                end
            end
        end
    end

    // ---------------- checks and slave models on the rising edge ----------------
    always @(posedge clk) if (rst_n) begin
        cycle = cycle + 1;
        if (cycle > 400000) begin fail("timeout"); $display("TEST FAILED"); $finish; end

        // Coverage and fairness on the master ports. A request is eligible
        // when the master has nothing of that kind in flight.
        for (s = 0; s < NS; s = s + 1) begin
            n_req = 0; low = -1;
            for (m = 0; m < NM; m = m + 1)
                if (arvalid[m] && r_state[m] == 1 && decode(m, araddr[m*32 +: 32]) == s) begin
                    n_req = n_req + 1; if (low < 0) low = m;
                end
            if (n_req > 1) begin
                cov_ar_contend = cov_ar_contend + 1;
                for (m = 0; m < NM; m = m + 1)
                    if (arvalid[m] && arready[m] && r_state[m] == 1) begin
                        fair_r_tot = fair_r_tot + 1;
                        if (m == low) fair_r_low = fair_r_low + 1;
                    end
            end
            n_req = 0; low = -1;
            for (m = 0; m < NM; m = m + 1)
                if (awvalid[m] && aw_ent[m] == m*2 + w_head[m] && decode(m, awaddr[m*32 +: 32]) == s) begin
                    n_req = n_req + 1; if (low < 0) low = m;
                end
            if (n_req > 1) begin
                cov_aw_contend = cov_aw_contend + 1;
                for (m = 0; m < NM; m = m + 1)
                    if (awvalid[m] && awready[m]) begin
                        fair_w_tot = fair_w_tot + 1;
                        if (m == low) fair_w_low = fair_w_low + 1;
                    end
            end
            if (s_rvalid[s] && s_rready[s] && s_arvalid[s] && s_arready[s]) cov_r_b2b = cov_r_b2b + 1;
            if (s_bvalid[s] && s_bready[s] && s_awvalid[s] && s_awready[s]) cov_w_b2b = cov_w_b2b + 1;
            if (sr_busy[s] && sw_busy[s]) cov_concurrent = cov_concurrent + 1;
        end
        for (m = 0; m < NM; m = m + 1) begin
            e0 = m*2 + w_head[m]; e1 = m*2 + 1 - w_head[m];
            if (wvalid[m] && w_ent[m] == e0 && !wq_aws[e0]) cov_w_first = cov_w_first + 1;
            if (wvalid[m] && w_ent[m] == e1 && !wq_aws[e0]) cov_w_ahead = cov_w_ahead + 1;
            if (rvalid[m] && !rready[m]) cov_rbp = cov_rbp + 1;
            if (arvalid[m] && r_state[m] == 1 && !arready[m]) r_starve[m] = r_starve[m] + 1;
            else r_starve[m] = 0;
            if (awvalid[m] && aw_ent[m] == e0 && !awready[m]) w_starve[m] = w_starve[m] + 1;
            else w_starve[m] = 0;
            if (r_starve[m] > max_starve) max_starve = r_starve[m];
            if (w_starve[m] > max_starve) max_starve = w_starve[m];
            if (r_starve[m] == 200 || w_starve[m] == 200) fail("master starved for 200 cycles");
            if (bvalid[m] && !bready[m]) cov_bbp = cov_bbp + 1;
        end

        // ---- master read engines ----
        for (m = 0; m < NM; m = m + 1) begin
            if (rvalid[m] && rready[m]) begin
                if (r_state[m] != 2) fail("R without request");
                else if (rresp[m*2 +: 2] !== r_exp_resp[m]) fail("wrong RRESP");
                else if (r_exp_resp[m] == OKAY && rdata[m*32 +: 32] !== r_exp_data[m]) fail("wrong RDATA");
                r_state[m] = r_pre[m] ? 1 : 0; r_pre[m] = 0;
                r_done[m] = r_done[m] + 1; r_wait[m] = 0;
            end else if (r_state[m] == 2) begin
                r_wait[m] = r_wait[m] + 1;
                if (r_wait[m] > 300) fail("R never arrived");
            end
            if (arvalid[m] && arready[m]) begin
                if (r_state[m] != 1) fail("AR accepted while a read is in flight");
                arvalid[m] <= 1'b0; r_state[m] = 2;
                r_exp_resp[m] = expect_resp(m, araddr[m*32 +: 32]);
                t = decode(m, araddr[m*32 +: 32]); idx = araddr[m*32+2 +: 4];
                if (r_exp_resp[m] == DECERR) cov_decerr = cov_decerr + 1;
                else if (r_exp_resp[m] == SLVERR) cov_slverr = cov_slverr + 1;
                else r_exp_data[m] = rmem[t*16+idx];
            end
        end

        // ---- master write engines ----
        for (m = 0; m < NM; m = m + 1) begin
            e0 = m*2 + w_head[m];
            if (bvalid[m] && bready[m]) begin
                if (!wq_v[e0] || !wq_aws[e0] || !wq_ws[e0]) fail("B before AW and W done");
                else begin
                    if (bresp[m*2 +: 2] !== wq_exp[e0]) fail("wrong BRESP");
                    else if (wq_exp[e0] == OKAY)
                        rmem[wq_slv[e0]*16 + wq_word[e0]] =
                            merge(rmem[wq_slv[e0]*16 + wq_word[e0]], wq_data[e0], wq_strb[e0]);
                    if (wq_exp[e0] == DECERR) cov_decerr = cov_decerr + 1;
                    if (wq_exp[e0] == SLVERR) cov_slverr = cov_slverr + 1;
                end
                wq_v[e0] = 0; w_head[m] = 1 - w_head[m]; w_done[m] = w_done[m] + 1; b_wait[m] = 0;
            end else if (wq_v[e0] && wq_aws[e0] && wq_ws[e0]) begin
                b_wait[m] = b_wait[m] + 1;
                if (b_wait[m] > 300) fail("B never arrived");
            end
            if (awvalid[m] && awready[m]) begin wq_aws[aw_ent[m]] = 1; awvalid[m] <= 1'b0; end
            if (wvalid[m] && wready[m]) begin wq_ws[w_ent[m]] = 1; wvalid[m] <= 1'b0; end
        end

        // ---- slave models ----
        // sr_busy: AR taken, R not yet accepted. sw_aw/sw_w: halves of the
        // current write taken; sw_busy: write done, B not yet accepted.
        // Latency 0 here means RVALID/BVALID in the cycle after the handshake.
        for (s = 0; s < NS; s = s + 1) begin
            // read
            if (s_rvalid[s] && s_rready[s]) begin s_rvalid[s] <= 1'b0; sr_busy[s] = 0; end
            if (sr_wait[s]) begin
                if (sr_cnt[s] == 0) begin
                    s_rvalid[s] <= 1'b1; sr_wait[s] = 0;
                    s_rdata[s*32 +: 32] <= sr_data_q[s]; s_rresp[s*2 +: 2] <= sr_resp_q[s];
                end else sr_cnt[s] = sr_cnt[s] - 1;
            end
            if (s_arvalid[s] && s_arready[s]) begin
                if (sr_busy[s]) fail("slave got a second read while one is outstanding");
                idx = s_araddr[s*32+2 +: 4];
                sr_busy[s] = 1;
                sr_resp_q[s] = (s == 2 && idx == 15) ? SLVERR : OKAY;
                sr_data_q[s] = smem[s*16+idx];
                lat = $random(seed) & 3;
                if (lat == 0) begin
                    s_rvalid[s] <= 1'b1;
                    s_rdata[s*32 +: 32] <= sr_data_q[s]; s_rresp[s*2 +: 2] <= sr_resp_q[s];
                end else begin
                    sr_wait[s] = 1; sr_cnt[s] = lat - 1;
                end
            end
            // write: AW and W may be taken in different cycles, either first
            if (s_bvalid[s] && s_bready[s]) begin s_bvalid[s] <= 1'b0; sw_busy[s] = 0; end
            if (sw_wait[s]) begin
                if (sw_cnt[s] == 0) begin
                    s_bvalid[s] <= 1'b1; sw_wait[s] = 0; s_bresp[s*2 +: 2] <= sw_resp_q[s];
                end else sw_cnt[s] = sw_cnt[s] - 1;
            end
            if (s_awvalid[s] && s_awready[s]) begin
                if (sw_aw[s] || sw_busy[s]) fail("slave got a second AW");
                sw_aw[s] = 1; sw_addr[s] = s_awaddr[s*32 +: 32];
            end
            if (s_wvalid[s] && s_wready[s]) begin
                if (sw_w[s] || sw_busy[s]) fail("slave got a second W");
                sw_w[s] = 1; sw_data[s] = s_wdata[s*32 +: 32]; sw_strb[s] = s_wstrb[s*4 +: 4];
            end
            if (sw_aw[s] && sw_w[s]) begin
                sw_aw[s] = 0; sw_w[s] = 0; sw_busy[s] = 1;
                idx = sw_addr[s][5:2];
                sw_resp_q[s] = (s == 2 && idx == 15) ? SLVERR : OKAY;
                if (sw_resp_q[s] == OKAY) smem[s*16+idx] = merge(smem[s*16+idx], sw_data[s], sw_strb[s]);
                lat = $random(seed) & 3;
                if (lat == 0) begin
                    s_bvalid[s] <= 1'b1; s_bresp[s*2 +: 2] <= sw_resp_q[s];
                end else begin
                    sw_wait[s] = 1; sw_cnt[s] = lat - 1;
                end
            end
        end

        // ---- completion ----
        all_done = 1'b1;
        for (m = 0; m < NM; m = m + 1)
            if (r_done[m] < ntxn || w_done[m] < ntxn || r_state[m] != 0 ||
                wq_v[m*2] || wq_v[m*2+1]) all_done = 1'b0;
        if (all_done) begin
            for (t = 0; t < NS*16; t = t + 1)
                if (smem[t] !== rmem[t]) fail("final slave memory differs from reference");
            total_viol = g_mchk[0].chk.errors + g_mchk[1].chk.errors + g_mchk[2].chk.errors +
                         g_schk[0].chk.errors + g_schk[1].chk.errors + g_schk[2].chk.errors;
            if (total_viol != 0) fail("AXI protocol violations");
            $display("axil_xbar: %0d reads + %0d writes per master, %0d cycles, seed %0d",
                     ntxn, ntxn, cycle, seed0);
            $display("coverage: ar_contend=%0d aw_contend=%0d r_back2back=%0d w_back2back=%0d",
                     cov_ar_contend, cov_aw_contend, cov_r_b2b, cov_w_b2b);
            $display("          w_before_aw=%0d next_w_ahead=%0d prearmed=%0d rw_concurrent=%0d",
                     cov_w_first, cov_w_ahead, cov_pre, cov_concurrent);
            $display("          decerr=%0d slverr=%0d r_backpressure=%0d b_backpressure=%0d",
                     cov_decerr, cov_slverr, cov_rbp, cov_bbp);
            $display("fairness: lowest-index requester won %0d/%0d contended reads, %0d/%0d writes",
                     fair_r_low, fair_r_tot, fair_w_low, fair_w_tot);
            $display("          longest wait of an eligible AR/AW: %0d cycles", max_starve);
            if (cov_ar_contend == 0 || cov_aw_contend == 0 || cov_r_b2b == 0 || cov_w_b2b == 0 ||
                cov_w_first == 0 || cov_w_ahead == 0 || cov_pre == 0 || cov_decerr == 0 ||
                cov_slverr == 0 || cov_rbp == 0 || cov_bbp == 0 || cov_concurrent == 0)
                fail("coverage goal missed");
            if (errors == 0) $display("TEST PASSED");
            else $display("TEST FAILED");
            $finish;
        end
    end
endmodule
