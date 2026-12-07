`default_nettype none
// AXI4-Lite crossbar: NM slave ports (one per master) x NS master ports
// (one per slave). Slave s owns the window (addr & S_MASK[s]) == S_BASE[s];
// bit m*NS+s of S_ALLOW lets master m reach slave s.
//
// Reads and writes use independent paths. Per slave and per path:
//  - round-robin arbitration, one transaction in flight; the next one may be
//    forwarded in the cycle the previous response completes;
//  - once AR/AW/W are forwarded they stay asserted with stable payload until
//    accepted (the grant is locked), as AXI requires.
// Each master may have one read and one write in flight, so responses are
// trivially in order without AXI IDs. W is accepted only after its AW has
// been routed (allowed: a slave may wait for AWVALID before WREADY).
// Requests outside every window a master may use are answered by an
// internal responder with DECERR; they never reach a slave.
module soc_axil_xbar #(
    parameter integer NM = 2,
    parameter integer NS = 3,
    parameter [NS*32-1:0] S_BASE = {NS{32'h00000000}},
    parameter [NS*32-1:0] S_MASK = {NS{32'hffffffff}},
    parameter [NM*NS-1:0] S_ALLOW = {NM*NS{1'b1}}
) (
    input wire clk, rst_n,
    // slave ports, connect to masters
    input wire [NM*32-1:0] s_axil_awaddr,
    input wire [NM*3-1:0] s_axil_awprot,
    input wire [NM-1:0] s_axil_awvalid,
    output reg [NM-1:0] s_axil_awready,
    input wire [NM*32-1:0] s_axil_wdata,
    input wire [NM*4-1:0] s_axil_wstrb,
    input wire [NM-1:0] s_axil_wvalid,
    output reg [NM-1:0] s_axil_wready,
    output reg [NM*2-1:0] s_axil_bresp,
    output reg [NM-1:0] s_axil_bvalid,
    input wire [NM-1:0] s_axil_bready,
    input wire [NM*32-1:0] s_axil_araddr,
    input wire [NM*3-1:0] s_axil_arprot,
    input wire [NM-1:0] s_axil_arvalid,
    output reg [NM-1:0] s_axil_arready,
    output reg [NM*32-1:0] s_axil_rdata,
    output reg [NM*2-1:0] s_axil_rresp,
    output reg [NM-1:0] s_axil_rvalid,
    input wire [NM-1:0] s_axil_rready,
    // master ports, connect to slaves
    output reg [NS*32-1:0] m_axil_awaddr,
    output reg [NS*3-1:0] m_axil_awprot,
    output reg [NS-1:0] m_axil_awvalid,
    input wire [NS-1:0] m_axil_awready,
    output reg [NS*32-1:0] m_axil_wdata,
    output reg [NS*4-1:0] m_axil_wstrb,
    output reg [NS-1:0] m_axil_wvalid,
    input wire [NS-1:0] m_axil_wready,
    input wire [NS*2-1:0] m_axil_bresp,
    input wire [NS-1:0] m_axil_bvalid,
    output reg [NS-1:0] m_axil_bready,
    output reg [NS*32-1:0] m_axil_araddr,
    output reg [NS*3-1:0] m_axil_arprot,
    output reg [NS-1:0] m_axil_arvalid,
    input wire [NS-1:0] m_axil_arready,
    input wire [NS*32-1:0] m_axil_rdata,
    input wire [NS*2-1:0] m_axil_rresp,
    input wire [NS-1:0] m_axil_rvalid,
    output reg [NS-1:0] m_axil_rready
);
    localparam [1:0] DECERR = 2'b11;
    function integer clog2;
        input integer value;
        begin
            clog2 = 0;
            while ((1 << clog2) < value) clog2 = clog2 + 1;
        end
    endfunction
    localparam integer IW = (NM > 1) ? clog2(NM) : 1;

    // hit[m*NS+s]: master m addresses slave s and may reach it.
    wire [NM*NS-1:0] ar_hit, aw_hit;
    genvar gm, gs;
    generate
        for (gm = 0; gm < NM; gm = gm + 1) begin : g_master
            for (gs = 0; gs < NS; gs = gs + 1) begin : g_slave
                assign ar_hit[gm*NS+gs] = S_ALLOW[gm*NS+gs] &&
                    ((s_axil_araddr[gm*32 +: 32] & S_MASK[gs*32 +: 32]) == S_BASE[gs*32 +: 32]);
                assign aw_hit[gm*NS+gs] = S_ALLOW[gm*NS+gs] &&
                    ((s_axil_awaddr[gm*32 +: 32] & S_MASK[gs*32 +: 32]) == S_BASE[gs*32 +: 32]);
            end
        end
    endgenerate

    // Read path: r_lock = AR forwarded, not yet accepted; r_busy = R pending.
    // r_own (one-hot per slave) is the master of whichever phase is active.
    reg [NS-1:0] r_busy, r_lock;
    reg [NM*NS-1:0] r_own;
    reg [NS*IW-1:0] r_rr;
    // Write path: w_lock = AW/W phase in progress (aw_done/wd_done record the
    // channels already accepted); w_busy = B pending.
    reg [NS-1:0] w_busy, w_lock, aw_done, wd_done;
    reg [NM*NS-1:0] w_own;
    reg [NS*IW-1:0] w_rr;
    // Per master: transaction in flight, and the internal DECERR responder.
    reg [NM-1:0] r_pend, w_pend, r_err, w_err_data, w_err_resp;

    reg [NM*NS-1:0] r_grant, w_grant;
    reg [NS*IW-1:0] r_gidx, w_gidx;
    reg [NS-1:0] r_open, w_open, w_active, aw_hs, wd_hs, w_both;
    reg [NM-1:0] r_miss, w_miss;
    reg found;
    integer m, s, k, idx;

    always @* begin
        r_grant = 0; w_grant = 0; r_gidx = 0; w_gidx = 0;
        r_open = 0; w_open = 0; w_active = 0; aw_hs = 0; wd_hs = 0; w_both = 0;
        s_axil_awready = 0; s_axil_wready = 0; s_axil_arready = 0;
        s_axil_bresp = 0; s_axil_bvalid = 0;
        s_axil_rdata = 0; s_axil_rresp = 0; s_axil_rvalid = 0;
        m_axil_awaddr = 0; m_axil_awprot = 0; m_axil_awvalid = 0;
        m_axil_wdata = 0; m_axil_wstrb = 0; m_axil_wvalid = 0; m_axil_bready = 0;
        m_axil_araddr = 0; m_axil_arprot = 0; m_axil_arvalid = 0; m_axil_rready = 0;
        for (m = 0; m < NM; m = m + 1) begin
            r_miss[m] = s_axil_arvalid[m] && !r_pend[m] && !(|ar_hit[m*NS +: NS]);
            w_miss[m] = s_axil_awvalid[m] && !w_pend[m] && !(|aw_hit[m*NS +: NS]);
        end
        for (s = 0; s < NS; s = s + 1) begin
            // ---------------- read path ----------------
            for (m = 0; m < NM; m = m + 1) begin
                if (r_busy[s] && r_own[m*NS+s]) begin
                    m_axil_rready[s] = s_axil_rready[m];
                    s_axil_rvalid[m] = m_axil_rvalid[s];
                    s_axil_rdata[m*32 +: 32] = m_axil_rdata[s*32 +: 32];
                    s_axil_rresp[m*2 +: 2] = m_axil_rresp[s*2 +: 2];
                end
            end
            r_open[s] = !r_busy[s] || (m_axil_rvalid[s] && m_axil_rready[s]);
            if (r_lock[s]) begin
                for (m = 0; m < NM; m = m + 1)
                    if (r_own[m*NS+s]) begin
                        r_grant[m*NS+s] = 1'b1; r_gidx[s*IW +: IW] = m;
                    end
            end else if (r_open[s]) begin
                found = 0;
                for (k = 0; k < NM; k = k + 1) begin
                    idx = r_rr[s*IW +: IW] + k;
                    if (idx >= NM) idx = idx - NM;
                    if (!found && s_axil_arvalid[idx] && !r_pend[idx] && ar_hit[idx*NS+s]) begin
                        found = 1; r_grant[idx*NS+s] = 1'b1; r_gidx[s*IW +: IW] = idx;
                    end
                end
            end
            for (m = 0; m < NM; m = m + 1) begin
                if (r_grant[m*NS+s]) begin
                    m_axil_arvalid[s] = s_axil_arvalid[m];
                    m_axil_araddr[s*32 +: 32] = s_axil_araddr[m*32 +: 32];
                    m_axil_arprot[s*3 +: 3] = s_axil_arprot[m*3 +: 3];
                    s_axil_arready[m] = m_axil_arready[s];
                end
            end
            // ---------------- write path ----------------
            for (m = 0; m < NM; m = m + 1) begin
                if (w_busy[s] && w_own[m*NS+s]) begin
                    m_axil_bready[s] = s_axil_bready[m];
                    s_axil_bvalid[m] = m_axil_bvalid[s];
                    s_axil_bresp[m*2 +: 2] = m_axil_bresp[s*2 +: 2];
                end
            end
            w_open[s] = !w_busy[s] || (m_axil_bvalid[s] && m_axil_bready[s]);
            if (w_lock[s]) begin
                for (m = 0; m < NM; m = m + 1)
                    if (w_own[m*NS+s]) begin
                        w_grant[m*NS+s] = 1'b1; w_gidx[s*IW +: IW] = m;
                    end
            end else if (w_open[s]) begin
                found = 0;
                for (k = 0; k < NM; k = k + 1) begin
                    idx = w_rr[s*IW +: IW] + k;
                    if (idx >= NM) idx = idx - NM;
                    if (!found && s_axil_awvalid[idx] && !w_pend[idx] && aw_hit[idx*NS+s]) begin
                        found = 1; w_grant[idx*NS+s] = 1'b1; w_gidx[s*IW +: IW] = idx;
                    end
                end
            end
            for (m = 0; m < NM; m = m + 1) begin
                if (w_grant[m*NS+s]) begin
                    w_active[s] = 1'b1;
                    m_axil_awvalid[s] = !aw_done[s] && s_axil_awvalid[m];
                    m_axil_awaddr[s*32 +: 32] = s_axil_awaddr[m*32 +: 32];
                    m_axil_awprot[s*3 +: 3] = s_axil_awprot[m*3 +: 3];
                    m_axil_wvalid[s] = !wd_done[s] && s_axil_wvalid[m];
                    m_axil_wdata[s*32 +: 32] = s_axil_wdata[m*32 +: 32];
                    m_axil_wstrb[s*4 +: 4] = s_axil_wstrb[m*4 +: 4];
                    s_axil_awready[m] = !aw_done[s] && m_axil_awready[s];
                    s_axil_wready[m] = !wd_done[s] && m_axil_wready[s];
                end
            end
            aw_hs[s] = m_axil_awvalid[s] && m_axil_awready[s];
            wd_hs[s] = m_axil_wvalid[s] && m_axil_wready[s];
            w_both[s] = (aw_done[s] || aw_hs[s]) && (wd_done[s] || wd_hs[s]);
        end
        // ---------------- internal DECERR responder ----------------
        for (m = 0; m < NM; m = m + 1) begin
            if (r_miss[m]) s_axil_arready[m] = 1'b1;
            if (r_err[m]) begin
                s_axil_rvalid[m] = 1'b1; s_axil_rresp[m*2 +: 2] = DECERR;
                s_axil_rdata[m*32 +: 32] = 32'b0;
            end
            if (w_miss[m]) s_axil_awready[m] = 1'b1;
            if (w_err_data[m]) s_axil_wready[m] = 1'b1;
            if (w_err_resp[m]) begin
                s_axil_bvalid[m] = 1'b1; s_axil_bresp[m*2 +: 2] = DECERR;
            end
        end
    end

    integer sm, ss;
    always @(posedge clk) begin
        if (!rst_n) begin
            r_busy <= 0; r_lock <= 0; r_own <= 0; r_rr <= 0;
            w_busy <= 0; w_lock <= 0; aw_done <= 0; wd_done <= 0; w_own <= 0; w_rr <= 0;
            r_pend <= 0; w_pend <= 0; r_err <= 0; w_err_data <= 0; w_err_resp <= 0;
        end else begin
            for (sm = 0; sm < NM; sm = sm + 1) begin
                if (s_axil_arvalid[sm] && s_axil_arready[sm]) r_pend[sm] <= 1'b1;
                if (s_axil_rvalid[sm] && s_axil_rready[sm]) r_pend[sm] <= 1'b0;
                if (s_axil_awvalid[sm] && s_axil_awready[sm]) w_pend[sm] <= 1'b1;
                if (s_axil_bvalid[sm] && s_axil_bready[sm]) w_pend[sm] <= 1'b0;
                if (r_miss[sm]) r_err[sm] <= 1'b1;
                else if (r_err[sm] && s_axil_rready[sm]) r_err[sm] <= 1'b0;
                if (w_miss[sm]) w_err_data[sm] <= 1'b1;
                else if (w_err_data[sm] && s_axil_wvalid[sm]) begin
                    w_err_data[sm] <= 1'b0; w_err_resp[sm] <= 1'b1;
                end
                if (w_err_resp[sm] && s_axil_bready[sm]) w_err_resp[sm] <= 1'b0;
            end
            for (ss = 0; ss < NS; ss = ss + 1) begin
                // read path
                if (m_axil_arvalid[ss] && m_axil_arready[ss]) begin
                    r_busy[ss] <= 1'b1; r_lock[ss] <= 1'b0;
                    for (sm = 0; sm < NM; sm = sm + 1) r_own[sm*NS+ss] <= r_grant[sm*NS+ss];
                    r_rr[ss*IW +: IW] <= (r_gidx[ss*IW +: IW] == NM-1) ? {IW{1'b0}} :
                                         r_gidx[ss*IW +: IW] + 1'b1;
                end else begin
                    if (r_busy[ss] && m_axil_rvalid[ss] && m_axil_rready[ss]) r_busy[ss] <= 1'b0;
                    r_lock[ss] <= m_axil_arvalid[ss];
                    if (m_axil_arvalid[ss])
                        for (sm = 0; sm < NM; sm = sm + 1) r_own[sm*NS+ss] <= r_grant[sm*NS+ss];
                end
                // write path
                if (w_active[ss]) begin
                    for (sm = 0; sm < NM; sm = sm + 1) w_own[sm*NS+ss] <= w_grant[sm*NS+ss];
                    if (w_both[ss]) begin
                        w_busy[ss] <= 1'b1; w_lock[ss] <= 1'b0;
                        aw_done[ss] <= 1'b0; wd_done[ss] <= 1'b0;
                        w_rr[ss*IW +: IW] <= (w_gidx[ss*IW +: IW] == NM-1) ? {IW{1'b0}} :
                                             w_gidx[ss*IW +: IW] + 1'b1;
                    end else begin
                        w_lock[ss] <= 1'b1;
                        if (aw_hs[ss]) aw_done[ss] <= 1'b1;
                        if (wd_hs[ss]) wd_done[ss] <= 1'b1;
                        if (w_busy[ss] && m_axil_bvalid[ss] && m_axil_bready[ss]) w_busy[ss] <= 1'b0;
                    end
                end else if (w_busy[ss] && m_axil_bvalid[ss] && m_axil_bready[ss]) begin
                    w_busy[ss] <= 1'b0;
                end
            end
        end
    end
endmodule
`default_nettype wire
