// Cycle-accurate reference model of soc_fabric, written from soc_spec.md.
// Every rising edge:
//   1. compare DUT outputs with the model state before the edge: SRAM read
//      data (SRAM link), APB read data/PSLVERR (timer, UART, GPIO, holes),
//      AXI->APB bridge mapping, accelerator read data and response, pins
//      uart_tx, gpio_out, gpio_oe, timer_irq, accel_irq;
//   2. advance the model across the edge: synchronous reset, timer count,
//      UART TX shifter and FIFOs, GPIO synchronizer, accelerator timing, then
//      the register writes accepted at this edge, with the priorities the
//      spec gives (a write wins over the count; new flags win over W1C).
// The UART receiver is checked end to end: every frame the uart_driver puts
// on uart_rx must come out as exactly one push/overrun (good frame) or one
// framing error (bad stop bit), in order and with the same byte. Probe
// events only tell the model when the receiver reached the stop bit.

class sram_rd_exp extends uvm_object;
    int        word;
    bit [31:0] vals[$];             // legal values (more than one only after a reset cut a write)
    function new(string name = "sram_rd_exp");
        super.new(name);
    endfunction
endclass

class apb_acc extends uvm_object;   // transaction accepted by the AXI->APB bridge
    bit        wr;
    bit [31:0] addr, data;
    bit [3:0]  strb;
    bit [31:0] prdata;
    bit        pslverr;
    function new(string name = "apb_acc");
        super.new(name);
    endfunction
endclass

class accel_rd_exp extends uvm_object;
    bit [31:0] val;
    bit [1:0]  resp;
    bit        check_data;
    function new(string name = "accel_rd_exp");
        super.new(name);
    endfunction
endclass

class soc_checker extends uvm_component;
    `uvm_component_utils(soc_checker)

    virtual axil_if  s0, s1, s2, m0, m1;
    virtual apb_if   apb;
    virtual uart_if  uif;
    virtual gpio_if  gif;
    virtual probe_if pif;
    virtual rst_if   rif;
    soc_dv_cfg cfg;
    soc_cov    cov;

    longint cycle, n_checks, n_errors;
    bit     reset_seen_low;
    bit     known;                  // first reset edge done
    // independent model of soc_reset_sync: async assert, release after two edges
    bit [1:0] rs_sync;
    bit       rs_fell;               // rst_n went low since the previous edge
    int       n_reset_entries;

    // ---------------- SRAM ----------------
    bit [31:0] mem [SRAM_WORDS];
    bit [31:0] alt [int][$];
    sram_rd_exp sram_rd_q[$];
    bit        rmw_pend;
    int        rmw_word;
    bit [31:0] rmw_val;
    bit [31:0] rmw_alt[$];
    bit        rmw_prev_edge;       // a read-modify-write committed at the previous edge

    // ---------------- AXI -> APB bridge ----------------
    apb_acc bridge_acc_q[$];        // accepted on the APB link, waiting for the APB transfer
    apb_acc bridge_rsp_q[$];        // APB transfer done, waiting for R/B on the link

    // ---------------- timer ----------------
    bit [1:0]  t_ctrl;
    bit [15:0] t_pre, t_pcnt;
    bit [63:0] t_mtime, t_cmp;

    // ---------------- UART ----------------
    bit [15:0] u_div;
    bit [7:0]  u_txf[$], u_rxf[$];
    bit [9:0]  u_shift;
    bit [3:0]  u_bits;
    bit [15:0] u_cnt;
    bit        u_busy;
    bit        u_ovr, u_ferr, u_txovf;
    longint    u_rx_ignore_until;
    bit        u_rx_quiet;
    longint    u_pop_cycle;

    // ---------------- GPIO ----------------
    bit [15:0] g_meta, g_sync, g_dout, g_dir;

    // ---------------- accelerator ----------------
    bit [31:0] a_row[4], b_row[4];
    int        c_mat[4][4], c_next[4][4];
    bit        c_known, c_next_known;
    int        busy_rem;
    bit        acc_done, acc_done_q, done_flag;
    accel_rd_exp accel_rd_q[$];
    bit [1:0]  accel_wr_resp_q[$];
    bit        acc_accum;

    // ---------------- per-master outstanding (for coverage) ----------------
    int rd_out[2], wr_out[2];
    int apb_busy;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void err(string id, string msg);
        n_errors++;
        `uvm_error(id, $sformatf("cycle %0d: %s", cycle, msg))
    endfunction

    function void chk(bit ok, string id, string msg);
        n_checks++;
        if (!ok) err(id, msg);
    endfunction

    // ======================================================================
    function void reset_models(bit keep_sram);
        // SRAM contents survive a reset; only transaction state is lost
        sram_rd_q.delete();
        rmw_pend = 0;
        bridge_acc_q.delete(); bridge_rsp_q.delete();
        t_ctrl = 0; t_pre = 0; t_pcnt = 0; t_mtime = 0; t_cmp = '1;
        u_div = UART_RESET_DIV; u_txf.delete(); u_rxf.delete();
        u_shift = 10'h3ff; u_bits = 0; u_cnt = 0; u_busy = 0;
        u_ovr = 0; u_ferr = 0; u_txovf = 0;
        g_meta = 0; g_sync = 0; g_dout = 0; g_dir = 0;
        foreach (a_row[i]) begin a_row[i] = 0; b_row[i] = 0; end
        foreach (c_mat[i, j]) c_mat[i][j] = 0;
        c_known = 1; busy_rem = 0; acc_done = 0; acc_done_q = 0; done_flag = 0;
        accel_rd_q.delete();
        rd_out = '{0, 0}; wr_out = '{0, 0}; apb_busy = 0;
        cfg.uart_div = u_div; uart_item::max_ppm = (u_div <= 4) ? 270 : 300;
    endfunction

    task run_phase(uvm_phase phase);
        foreach (mem[i]) mem[i] = 0;
        reset_models(1);
        fork
            forever begin @(negedge rif.rst_n); rs_fell = 1; end
        join_none
        forever begin
            @(posedge s0.clk);
            cycle++;
            check_reset_sync();
            step();
        end
    endtask

    // ======================================================================
    function void step();
        bit rst_ok = (rif.rst_sync_n === 1'b1);
        bit apb_xfer, apb_wr;
        int slot, word;
        bit [31:0] exp_rd;
        bit exp_err;
        // pending updates collected in phase 1, applied in phase 2
        bit t_wr, u_wr, g_wr, u_rd_rx;
        bit [31:0] p_wdata;
        bit [3:0]  p_strb;
        int p_word;
        bit acc_wr;
        int acc_word;
        bit [31:0] acc_data;
        bit [3:0]  acc_strb;

        // ---------------- pins (compared every edge after the first reset edge) ----------------
        if (known) begin
        chk(pif.timer_irq === (t_ctrl[1] && (t_mtime >= t_cmp)), "TIMER_IRQ",
            $sformatf("timer_irq=%b, model expects %b", pif.timer_irq, t_ctrl[1] && (t_mtime >= t_cmp)));
        chk(pif.accel_irq === done_flag, "ACCEL_IRQ",
            $sformatf("accel_irq=%b, model expects %b", pif.accel_irq, done_flag));
        chk(gif.gout === g_dout && gif.goe === g_dir, "GPIO_PIN",
            $sformatf("gpio_out=%h oe=%h, model %h %h", gif.gout, gif.goe, g_dout, g_dir));
        chk(uif.tx === u_shift[0], "UART_TX_LINE",
            $sformatf("uart_tx=%b, model expects %b", uif.tx, u_shift[0]));
        end

        if (!rst_ok) begin
            reset_edge();
            return;
        end
        if (reset_seen_low) begin
            reset_seen_low = 0;
        end

        coverage_cycle();
        sram_edge();
        accel_capture(acc_wr, acc_word, acc_data, acc_strb);
        bridge_link_edge();

        // ---------------- APB transfer ----------------
        t_wr = 0; u_wr = 0; g_wr = 0; u_rd_rx = 0;
        apb_xfer = apb.psel && apb.penable;
        if (apb_xfer) begin
            chk(apb.pready === 1'b1, "APB", "peripherals are zero-wait, PREADY must be 1");
            apb_wr = apb.pwrite;
            slot = apb.paddr[15:12];
            word = apb.paddr[11:2];
            p_wdata = apb.pwdata; p_strb = apb.pstrb; p_word = word;
            exp_rd = 0; exp_err = 0;
            case (slot)
                0: begin timer_read(word, exp_rd, exp_err); t_wr = apb_wr && !exp_err;
                         cov.cg_timer_reg.sample(exp_err ? TR_INVALID : timer_reg_e'(word), apb_wr, apb.pstrb != 4'hF); end
                1: begin uart_read(word, exp_rd, exp_err);
                         u_wr = apb_wr && !exp_err; u_rd_rx = !apb_wr && word == 1 && !exp_err;
                         cov.cg_uart_reg.sample(exp_err ? UR_INVALID : uart_reg_e'(word), apb_wr, apb.pstrb != 4'hF); end
                2: begin gpio_read(word, exp_rd, exp_err); g_wr = apb_wr && !exp_err;
                         cov.cg_gpio.sample(exp_err ? GR_INVALID : gpio_reg_e'(word), apb_wr, apb.pstrb != 4'hF, g_dir); end
                default: exp_err = 1;
            endcase
            chk(apb.pslverr === exp_err, "APB_RESP",
                $sformatf("paddr=%08h %s pslverr=%b, model %b", apb.paddr, apb_wr ? "WR" : "RD", apb.pslverr, exp_err));
            if (!apb_wr && !exp_err)
                chk(apb.prdata === exp_rd, "APB_RDATA",
                    $sformatf("paddr=%08h prdata=%08h, model %08h", apb.paddr, apb.prdata, exp_rd));
            bridge_apb_edge(apb_wr);
        end

        // ================== phase 2: advance the model ==================
        timer_update(t_wr, p_word, p_wdata, p_strb);
        uart_update(u_wr, u_rd_rx, p_word, p_wdata, p_strb);
        gpio_update(g_wr, p_word, p_wdata, p_strb);
        accel_update(acc_wr, acc_word, acc_data, acc_strb);
    endfunction

    // ======================================================================
    function void check_reset_sync();
        // before the edge: output low while the input is low, else sync[1]
        if (cycle > 1) begin
            if (rif.rst_n === 1'b0 || rs_fell)
                chk(rif.rst_sync_n === 1'b0, "RESET_SYNC", "rst_sync_n must go low as soon as rst_n does");
            else
                chk(rif.rst_sync_n === rs_sync[1], "RESET_SYNC",
                    $sformatf("rst_sync_n=%b, expected %b (two-edge release)", rif.rst_sync_n, rs_sync[1]));
        end
        // across the edge: cleared while rst_n is low; after a pulse that ended
        // before this edge the cleared flops shift in a 1 at this very edge
        if (rif.rst_n !== 1'b1) rs_sync = 2'b00;
        else if (rs_fell) rs_sync = 2'b01;
        else rs_sync = {rs_sync[0], 1'b1};
        rs_fell = 0;                    // re-armed by the next falling edge of rst_n
    endfunction

    // reset: the fabric's flops reset at every edge while rst_sync_n is low
    function void reset_edge();
        bit m0r = rd_out[0] > 0, m0w = wr_out[0] > 0, m1r = rd_out[1] > 0, m1w = wr_out[1] > 0;
        if (!reset_seen_low) begin
            cov.cg_reset.sample(cfg.last_pulse_short, m0r, m0w, m1r, m1w,
                                apb_busy > 0 || bridge_acc_q.size() > 0, rmw_pend, busy_rem > 0,
                                u_busy || u_txf.size() > 0, pif.uart_rx_busy,
                                !(m0r || m0w || m1r || m1w || apb_busy > 0 || rmw_pend || busy_rem > 0 ||
                                  u_busy || u_txf.size() > 0 || pif.uart_rx_busy));
            reset_seen_low = 1;
            n_reset_entries++;
            // a frame cut by the reset leaves garbage on the receiver: ignore its events
            u_rx_ignore_until = cycle + 16 * (u_div + 2) + 40;
            u_rx_quiet = 1;
            cfg.uart_q.delete();
        end
        // the macro still acts on what is presented during the first reset edge
        if (rmw_pend) begin mem[rmw_word] = rmw_val; set_alt(rmw_word, rmw_alt); rmw_pend = 0; end
        if (s0.awvalid && s0.awready && s0.wvalid && s0.wready && s0.wstrb == 4'hF)
            add_alt(s0.awaddr[13:2], s0.wdata);
        reset_models(1);
        known = 1;                      // DUT flops are defined after this edge
    endfunction

    function void set_alt(int w, bit [31:0] vals[$]);
        alt.delete(w);
        foreach (vals[i]) if (vals[i] != mem[w]) alt[w].push_back(vals[i]);
    endfunction

    function void add_alt(int w, bit [31:0] v);
        if (v != mem[w]) alt[w].push_back(v);
    endfunction

    function void legal_values(int w, ref bit [31:0] q[$]);
        q.delete();
        q.push_back(mem[w]);
        if (alt.exists(w)) foreach (alt[w][i]) q.push_back(alt[w][i]);
    endfunction

    // ======================================================================
    function void sram_edge();
        sram_rd_exp e;
        bit [31:0] q[$];
        bit ok;
        int w;
        bit aw_hs = s0.awvalid && s0.awready, w_hs = s0.wvalid && s0.wready;
        bit ar_hs = s0.arvalid && s0.arready;
        bit rmw_now;
        rmw_now = 0;
        if (s0.rvalid && s0.rready) begin
            if (sram_rd_q.size() == 0) err("SRAM", "R on the SRAM link without a read");
            else begin
                e = sram_rd_q.pop_front();
                ok = 0;
                foreach (e.vals[i]) if (s0.rdata === e.vals[i]) ok = 1;
                chk(ok, "SRAM_RDATA", $sformatf("word %0d read %08h, model %08h (%0d legal values)",
                                               e.word, s0.rdata, e.vals[0], e.vals.size()));
                chk(s0.rresp === OKAY, "SRAM_RESP", "RRESP must be OKAY");
            end
        end
        if (s0.bvalid && s0.bready) chk(s0.bresp === OKAY, "SRAM_RESP", "BRESP must be OKAY");
        if (rmw_pend) begin
            chk(!ar_hs && !aw_hs && !w_hs, "SRAM_RMW", "the SRAM accepted an access during a read-modify-write");
            mem[rmw_word] = rmw_val;
            set_alt(rmw_word, rmw_alt);
            rmw_pend = 0;
            rmw_now = 1;
        end
        chk(aw_hs == w_hs, "SRAM_AWW", "the SRAM controller must accept AW and W together");
        chk(!(ar_hs && aw_hs), "SRAM_PORT", "single-port SRAM accepted a read and a write together");
        if (ar_hs) begin
            w = s0.araddr[13:2];
            e = new();
            e.word = w;
            legal_values(w, e.vals);
            sram_rd_q.push_back(e);
            cov.cg_sram.sample(w / 1024, 0, rmw_prev_edge, 0);
        end
        if (aw_hs && w_hs) begin
            w = s0.awaddr[13:2];
            if (s0.wstrb == 4'hF) begin
                mem[w] = s0.wdata;
                alt.delete(w);
                cov.cg_sram.sample(w / 1024, 1, 0, 0);
            end else begin
                legal_values(w, q);
                rmw_pend = 1; rmw_word = w;
                rmw_val = merge32(mem[w], s0.wdata, s0.wstrb);
                rmw_alt.delete();
                foreach (q[i]) if (i > 0) rmw_alt.push_back(merge32(q[i], s0.wdata, s0.wstrb));
                cov.cg_sram.sample(w / 1024, 2, 0, s0.rvalid && !s0.rready);
            end
        end
        rmw_prev_edge = rmw_now;
    endfunction

    // ======================================================================
    // Bridge: the order of transactions accepted on the APB link equals the
    // order of APB transfers, and each response carries the APB result.
    function void bridge_link_edge();
        apb_acc a;
        if (s1.rvalid && s1.rready) begin
            if (bridge_rsp_q.size() == 0 || bridge_rsp_q[0].wr) err("BRIDGE", "R without a finished APB read");
            else begin
                a = bridge_rsp_q.pop_front();
                chk(s1.rdata === a.prdata && s1.rresp === (a.pslverr ? SLVERR : OKAY), "BRIDGE_R",
                    $sformatf("R %08h/%b, APB gave %08h/%b", s1.rdata, s1.rresp, a.prdata, a.pslverr));
                apb_busy--;
            end
        end
        if (s1.bvalid && s1.bready) begin
            if (bridge_rsp_q.size() == 0 || !bridge_rsp_q[0].wr) err("BRIDGE", "B without a finished APB write");
            else begin
                a = bridge_rsp_q.pop_front();
                chk(s1.bresp === (a.pslverr ? SLVERR : OKAY), "BRIDGE_B",
                    $sformatf("BRESP %b, APB PSLVERR %b", s1.bresp, a.pslverr));
                apb_busy--;
            end
        end
        if ((s1.awvalid && s1.awready) != (s1.wvalid && s1.wready))
            err("BRIDGE_AWW", "the bridge must accept AW and W together");
        if (s1.arvalid && s1.arready) begin
            a = new(); a.wr = 0; a.addr = s1.araddr; a.strb = 0;
            bridge_acc_q.push_back(a); apb_busy++;
        end
        if (s1.awvalid && s1.awready && s1.wvalid && s1.wready) begin
            a = new(); a.wr = 1; a.addr = s1.awaddr; a.data = s1.wdata; a.strb = s1.wstrb;
            bridge_acc_q.push_back(a); apb_busy++;
        end
        chk(bridge_acc_q.size() + bridge_rsp_q.size() <= 1, "BRIDGE", "more than one transaction in the bridge");
    endfunction

    function void bridge_apb_edge(bit wr);
        apb_acc a;
        if (bridge_acc_q.size() == 0) begin err("BRIDGE", "APB transfer without an accepted AXI transaction"); return; end
        a = bridge_acc_q.pop_front();
        chk(apb.paddr === a.addr && apb.pwrite === a.wr, "BRIDGE_APB",
            $sformatf("APB %s %08h, AXI %s %08h", wr ? "WR" : "RD", apb.paddr, a.wr ? "WR" : "RD", a.addr));
        if (a.wr) chk(apb.pwdata === a.data && apb.pstrb === a.strb, "BRIDGE_APB",
                      $sformatf("PWDATA %08h/%b, AXI %08h/%b", apb.pwdata, apb.pstrb, a.data, a.strb));
        a.prdata = apb.prdata; a.pslverr = apb.pslverr;
        bridge_rsp_q.push_back(a);
    endfunction

    // ======================================================================
    function void timer_read(int word, output bit [31:0] d, output bit e);
        e = 0; d = 0;
        case (word)
            0: d = {30'b0, t_ctrl};
            1: d = {16'b0, t_pre};
            2: d = t_mtime[31:0];
            3: d = t_mtime[63:32];
            4: d = t_cmp[31:0];
            5: d = t_cmp[63:32];
            6: d = {31'b0, t_mtime >= t_cmp};
            default: e = 1;
        endcase
    endfunction

    function void timer_update(bit wr, int word, bit [31:0] d, bit [3:0] s);
        bit [63:0] old = t_mtime;
        bit [31:0] p;
        bit match0 = (t_mtime >= t_cmp), irq0 = t_ctrl[1] && match0, match1, irq1;
        if (t_ctrl[0]) begin
            if (t_pcnt >= t_pre) begin
                t_pcnt = 0; t_mtime = old + 1;
                if (old[31:0] == 32'hFFFF_FFFF) cov.cg_timer_ev.sample(4);
                if (t_pre != 0) cov.cg_timer_ev.sample(12);
            end else t_pcnt++;
        end else if (wr == 0) cov.cg_timer_ev.sample(11);
        if (wr) begin
            case (word)
                0: if (s[0]) t_ctrl = d[1:0];
                1: begin
                    p = merge32({16'b0, t_pre}, d, s); t_pre = p[15:0]; t_pcnt = 0;
                    if (t_pre == 0) cov.cg_timer_ev.sample(7);
                    else if (t_pre == 1) cov.cg_timer_ev.sample(8);
                    else if (t_pre < 16) cov.cg_timer_ev.sample(9);
                    else cov.cg_timer_ev.sample(10);
                end
                2: begin t_mtime[31:0] = merge32(old[31:0], d, s); if (t_ctrl[0]) cov.cg_timer_ev.sample(5); end
                3: begin t_mtime[63:32] = merge32(old[63:32], d, s); if (t_ctrl[0]) cov.cg_timer_ev.sample(6); end
                4: t_cmp[31:0] = merge32(t_cmp[31:0], d, s);
                5: t_cmp[63:32] = merge32(t_cmp[63:32], d, s);
                default: ;
            endcase
        end
        match1 = (t_mtime >= t_cmp); irq1 = t_ctrl[1] && match1;
        if (!match0 && match1) cov.cg_timer_ev.sample(0);
        if (match0 && !match1) cov.cg_timer_ev.sample(1);
        if (!irq0 && irq1) cov.cg_timer_ev.sample(2);
        if (irq0 && !irq1) cov.cg_timer_ev.sample(3);
    endfunction

    // ======================================================================
    function void uart_read(int word, output bit [31:0] d, output bit e);
        bit rx_empty = (u_rxf.size() == 0);
        e = 0; d = 0;
        case (word)
            0: d = {u_txf.size() == 4, 31'b0};
            1: d = {rx_empty, 23'b0, rx_empty ? 8'h00 : u_rxf[0]};
            2: d = {24'b0, u_txovf, u_ferr, u_ovr, u_rxf.size() == 4, !rx_empty,
                    u_txf.size() == 0 && !u_busy, u_txf.size() == 0, u_txf.size() == 4};
            3: d = {16'b0, u_div};
            default: e = 1;
        endcase
    endfunction

    function void uart_update(bit wr, bit rd_rx, int word, bit [31:0] d, bit [3:0] s);
        bit tx_full0 = (u_txf.size() == 4), rx_empty0 = (u_rxf.size() == 0);
        bit push = wr && word == 0 && s[0];
        uart_sent f;
        bit ignore;
        // after a reset, receiver events are garbage until the receiver and the
        // driver are both idle again (the driver sends nothing meanwhile)
        if (u_rx_quiet && cycle >= u_rx_ignore_until && !pif.uart_rx_busy && !cfg.uart_rx_line_busy)
            u_rx_quiet = 0;
        ignore = u_rx_quiet;
        // TX engine (uses the divisor before this edge)
        if (!u_busy && u_txf.size() > 0) begin
            u_shift = {1'b1, u_txf[0], 1'b0}; u_bits = 9; u_cnt = u_div - 1; u_busy = 1;
            cov.cg_uart_frame.sample(1, u_txf[0], u_div, 0);
            if (uif.loopback) begin
                f = new(); f.good = 1; f.data = u_txf[0]; cfg.uart_q.push_back(f);
                cov.cg_uart_ev.sample(30);
            end
            void'(u_txf.pop_front());
            u_pop_cycle = cycle;
        end else if (u_busy) begin
            if (u_cnt != 0) u_cnt--;
            else if (u_bits == 0) begin
                u_busy = 0;
                if (u_txf.size() > 0) cov.cg_uart_ev.sample(31);
            end else begin u_shift = {1'b1, u_shift[9:1]}; u_bits--; u_cnt = u_div - 1; end
        end
        if (push) begin
            cov.cg_uart_ev.sample(10 + u_txf.size());
            if (!tx_full0) u_txf.push_back(d[7:0]);
        end
        // RX FIFO: pop on a RXDATA read, push at the receiver's stop bit
        if (rd_rx) begin
            if (rx_empty0) cov.cg_uart_ev.sample(7);
            else begin cov.cg_uart_ev.sample(20 + u_rxf.size()); void'(u_rxf.pop_front()); end
        end
        if (pif.uart_rx_push || pif.uart_rx_overrun || pif.uart_rx_frame) begin
            `uvm_info("UART_RX", $sformatf("cycle %0d: rx event push=%b ovr=%b frame=%b byte=%02h queued=%0d",
                      cycle, pif.uart_rx_push, pif.uart_rx_overrun, pif.uart_rx_frame, pif.uart_rx_byte,
                      cfg.uart_q.size()), UVM_HIGH)
            if (ignore) begin
                // dropped: produced by a frame cut by the reset
            end else if (cfg.uart_q.size() == 0) begin
                err("UART_RX", "receiver event without a frame on uart_rx");
            end else begin
                f = cfg.uart_q.pop_front();
                if (pif.uart_rx_frame)
                    chk(!f.good, "UART_RX", $sformatf("framing error on a good frame %02h", f.data));
                else
                    chk(f.good && pif.uart_rx_byte === f.data, "UART_RX",
                        $sformatf("received %02h, sent %02h (%s frame)", pif.uart_rx_byte, f.data, f.good ? "good" : "bad"));
            end
        end
        if (pif.uart_rx_push) begin
            if (u_rxf.size() >= 4) err("UART_RX", "push into a full RX FIFO");
            else u_rxf.push_back(pif.uart_rx_byte);
        end
        if (pif.uart_rx_glitch) cov.cg_uart_ev.sample(3);
        // registers
        if (wr && word == 3) begin
            if (s[0]) u_div[7:0] = d[7:0];
            if (s[1]) u_div[15:8] = d[15:8];
            cfg.uart_div = u_div; uart_item::max_ppm = (u_div <= 4) ? 270 : 300;
        end
        if (wr && word == 2 && s[0]) begin
            if (d[5] && u_ovr) cov.cg_uart_ev.sample(4);
            if (d[6] && u_ferr) cov.cg_uart_ev.sample(5);
            if (d[7] && u_txovf) cov.cg_uart_ev.sample(6);
            if (d[5]) u_ovr = 0;
            if (d[6]) u_ferr = 0;
            if (d[7]) u_txovf = 0;
        end
        if (pif.uart_rx_overrun) begin u_ovr = 1; cov.cg_uart_ev.sample(1); end
        if (pif.uart_rx_frame) begin u_ferr = 1; cov.cg_uart_ev.sample(2); end
        if (push && tx_full0) begin u_txovf = 1; cov.cg_uart_ev.sample(0); end
        cfg.uart_tx_idle = (u_txf.size() == 0 && !u_busy);
        cfg.rx_quiet = u_rx_quiet;
        cfg.uart_rx_busy = pif.uart_rx_busy;
    endfunction

    // ======================================================================
    function void gpio_read(int word, output bit [31:0] d, output bit e);
        e = 0; d = 0;
        case (word)
            0: d = {16'b0, g_sync};
            1: d = {16'b0, g_dout};
            2: d = {16'b0, g_dir};
            3, 4, 5: d = 0;
            default: e = 1;
        endcase
    endfunction

    function void gpio_update(bit wr, int word, bit [31:0] d, bit [3:0] s);
        bit [31:0] m32 = byte_mask(s);
        bit [15:0] m = m32[15:0], v = d[15:0] & m32[15:0];
        bit [15:0] dout0 = g_dout;
        if (g_sync != g_meta) cov.cg_gpio_in.sample(1, 0);
        g_sync = g_meta;
        g_meta = gif.gin;
        if (wr) case (word)
            1: g_dout = (g_dout & ~m) | v;
            2: g_dir = (g_dir & ~m) | v;
            3: g_dout = g_dout | v;
            4: g_dout = g_dout & ~v;
            5: g_dout = g_dout ^ v;
            default: ;
        endcase
        if (g_dout != dout0) cov.cg_gpio_in.sample(0, 1);
    endfunction

    // ======================================================================
    function bit [31:0] accel_value(int word);
        int i, j;
        case (word)
            0: return 32'hACC0_0002;
            1: return 0;
            2: return {30'b0, done_flag, busy_rem > 0};
            default: begin
                if (word >= 4 && word <= 7) return a_row[word - 4];
                if (word >= 8 && word <= 11) return b_row[word - 8];
                i = (word - 16) / 4; j = (word - 16) % 4;
                return c_mat[i][j];
            end
        endcase
    endfunction

    function accel_reg_e accel_class(int w);
        if (!accel_word_ok(w)) return AR_INVALID;
        if (w == 0) return AR_ID;
        if (w == 1) return AR_CTRL;
        if (w == 2) return AR_STATUS;
        if (w <= 7) return AR_A;
        if (w <= 11) return AR_B;
        return AR_C;
    endfunction

    // reads are answered from the state at the AR handshake edge
    function void accel_capture(output bit wr, output int word, output bit [31:0] data, output bit [3:0] strb);
        accel_rd_exp e;
        int w;
        bit aw_hs = s2.awvalid && s2.awready, w_hs = s2.wvalid && s2.wready;
        wr = 0; word = 0; data = 0; strb = 0;
        if (s2.rvalid && s2.rready) begin
            if (accel_rd_q.size() == 0) err("ACCEL", "R without a read");
            else begin
                e = accel_rd_q.pop_front();
                chk(s2.rresp === e.resp, "ACCEL_RESP", $sformatf("RRESP %b, model %b", s2.rresp, e.resp));
                if (e.check_data)
                    chk(s2.rdata === e.val, "ACCEL_RDATA", $sformatf("read %08h, model %08h", s2.rdata, e.val));
            end
        end
        chk(aw_hs == w_hs, "ACCEL_AWW", "the register interface must accept AW and W together");
        if (s2.arvalid && s2.arready) begin
            w = s2.araddr[15:2];
            e = new();
            e.resp = accel_word_ok(w) ? OKAY : SLVERR;
            e.val = e.resp == OKAY ? accel_value(w) : 0;
            e.check_data = (e.resp == OKAY);
            if (w >= 16 && w <= 31) begin
                if (busy_rem > 0) begin e.check_data = 0; cov.cg_accel_ev.sample(4, 0); end
                else if (!c_known) e.check_data = 0;
                else cov.cg_accel_ev.sample(5, w - 16);
            end
            if (w == 2) begin
                if (busy_rem > 0) cov.cg_accel_ev.sample(1, 0);
                if (done_flag) cov.cg_accel_ev.sample(2, 0);
            end
            accel_rd_q.push_back(e);
            cov.cg_accel_reg.sample(accel_class(w), 0, 0);
        end
        if (s2.bvalid && s2.bready) begin
            // checked against the address captured when the write was accepted
        end
        if (aw_hs && w_hs) begin
            wr = 1; word = s2.awaddr[15:2]; data = s2.wdata; strb = s2.wstrb;
            cov.cg_accel_reg.sample(accel_class(word), 1, strb != 4'hF);
            accel_wr_resp_q.push_back(accel_word_ok(word) ? OKAY : SLVERR);
        end
    endfunction


    function int operand_class();
        bit has_neg = 0, has_pos = 0, all_zero = 1;
        bit [7:0] v;
        foreach (a_row[i]) for (int k = 0; k < 4; k++) begin
            v = a_row[i][8*k +: 8]; if (v != 0) all_zero = 0;
            if (v == 8'h80) has_neg = 1; if (v == 8'h7F) has_pos = 1;
            v = b_row[i][8*k +: 8]; if (v != 0) all_zero = 0;
            if (v == 8'h80) has_neg = 1; if (v == 8'h7F) has_pos = 1;
        end
        if (all_zero) return 0;
        if (has_neg) return 1;
        if (has_pos) return 2;
        return 3;
    endfunction

    function void accel_update(bit wr, int word, bit [31:0] d, bit [3:0] s);
        bit busy0 = (busy_rem > 0);
        bit done_rise = acc_done && !acc_done_q;
        bit start = wr && word == 1 && s[0] && d[0] && !busy0;
        bit wrapped = 0;
        longint sum;
        bit done0 = done_flag;
        if (s2.bvalid && s2.bready) begin
            if (accel_wr_resp_q.size() == 0) err("ACCEL", "B without a write");
            else chk(s2.bresp === accel_wr_resp_q.pop_front(), "ACCEL_RESP", "BRESP does not match the address map");
        end
        if (wr && word == 1 && s[0] && d[0] && busy0) cov.cg_accel_ev.sample(0, 0);
        // array timing
        acc_done_q = acc_done;
        if (busy_rem > 0) begin
            busy_rem--;
            if (busy_rem == 0) begin c_mat = c_next; c_known = c_next_known; acc_done = 1; end
        end
        if (start) begin
            acc_accum = d[1];
            foreach (c_next[i, j]) begin
                sum = d[1] ? c_mat[i][j] : 0;
                for (int k = 0; k < 4; k++)
                    sum += $signed(a_row[i][8*k +: 8]) * $signed(b_row[k][8*j +: 8]);
                if (sum > 524287 || sum < -524288) wrapped = 1;
                c_next[i][j] = wrap20(sum);
            end
            c_next_known = d[1] ? c_known : 1;
            cov.cg_accel_op.sample(d[1], operand_class(), wrapped);
            busy_rem = 10; acc_done = 0;
        end
        // registers
        if (wr && word >= 4 && word <= 7) begin
            a_row[word - 4] = merge32(a_row[word - 4], d, s);
            if (busy0) begin c_next_known = 0; end
        end
        if (wr && word >= 8 && word <= 11) begin
            b_row[word - 8] = merge32(b_row[word - 8], d, s);
            if (busy0) begin c_next_known = 0; end
        end
        if (wr && word == 2 && s[0] && d[1]) begin
            if (done_flag) cov.cg_accel_ev.sample(3, 0);
            done_flag = 0;
        end
        if (start) begin
            if (done_flag) cov.cg_accel_ev.sample(8, 0);
            done_flag = 0;
        end
        if (done_rise) done_flag = 1;
        if (!done0 && done_flag) cov.cg_accel_ev.sample(6, 0);
        if (done0 && !done_flag) cov.cg_accel_ev.sample(7, 0);
    endfunction

    // ======================================================================
    function void coverage_cycle();
        bit ar0_sram = m0.arvalid && region_of(m0.araddr) == R_SRAM;
        bit ar1_sram = m1.arvalid && region_of(m1.araddr) == R_SRAM;
        bit aw0_sram = m0.awvalid && region_of(m0.awaddr) == R_SRAM;
        bit aw1_sram = m1.awvalid && region_of(m1.awaddr) == R_SRAM;
        cov.cg_xbar.sample(ar0_sram && ar1_sram, aw0_sram && aw1_sram,
                           m0.arvalid && rd_out[0] > 0, m1.arvalid && rd_out[1] > 0,
                           m0.awvalid && wr_out[0] > 0, m1.awvalid && wr_out[1] > 0,
                           s0.arvalid && s0.arready && s0.rvalid && s0.rready,
                           s2.arvalid && s2.arready && s2.rvalid && s2.rready,
                           s0.arvalid && s0.awvalid && s0.wvalid,
                           s1.arvalid && s1.awvalid && s1.wvalid,
                           s2.arvalid && s2.awvalid && s2.wvalid,
                           m0.wvalid && !m0.wready && wr_out[0] == 0,
                           m1.wvalid && !m1.wready && wr_out[1] == 0);
        // outstanding transactions accepted by the crossbar, per master
        rd_out[0] += (m0.arvalid && m0.arready) - (m0.rvalid && m0.rready);
        rd_out[1] += (m1.arvalid && m1.arready) - (m1.rvalid && m1.rready);
        wr_out[0] += (m0.awvalid && m0.awready) - (m0.bvalid && m0.bready);
        wr_out[1] += (m1.awvalid && m1.awready) - (m1.bvalid && m1.bready);
    endfunction

    function void check_phase(uvm_phase phase);
        // power-on plus one entry per pulse from rst_ctrl
        chk(n_reset_entries == cfg.resets + 1, "RESET_SYNC",
            $sformatf("%0d reset entries for %0d pulses + power-on", n_reset_entries, cfg.resets));
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("CHECKER", $sformatf("%0d cycles, %0d checks, %0d mismatches", cycle, n_checks, n_errors), UVM_LOW)
    endfunction
endclass
