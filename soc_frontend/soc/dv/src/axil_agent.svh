// AXI4-Lite master agent: item, cycle-based driver, passive monitor.

class axil_item extends uvm_sequence_item;
    rand bit          is_write;
    rand bit [31:0]   addr;
    rand bit [31:0]   data;
    rand bit [3:0]    strb;
    rand bit [2:0]    prot;
    rand int unsigned addr_delay;   // cycles before AWVALID/ARVALID once at the head
    rand int unsigned data_delay;   // cycles before WVALID once at the head
    rand int unsigned resp_delay;   // cycles RREADY/BREADY stay low after VALID
    constraint c_delay {
        addr_delay dist {0 := 60, [1:3] := 30, [4:10] := 10};
        data_delay dist {0 := 60, [1:3] := 30, [4:10] := 10};
        resp_delay dist {0 := 70, [1:3] := 25, [4:8] := 5};
    }
    constraint c_strb { !is_write -> strb == 4'b0000; }
    // results, filled by the driver
    bit [31:0] rdata;
    bit [1:0]  resp;
    bit        aborted;              // cut by a reset
    bit        done;

    `uvm_object_utils(axil_item)
    function new(string name = "axil_item");
        super.new(name);
    endfunction
    function string convert2string();
        return $sformatf("%s addr=%08h data=%08h strb=%b resp=%b rdata=%08h%s",
                         is_write ? "WR" : "RD", addr, data, strb, resp, rdata, aborted ? " (aborted)" : "");
    endfunction
endclass

// Completed transaction seen on a link.
class axil_txn extends uvm_object;
    bit        is_write;
    bit [31:0] addr, data;           // data = WDATA or RDATA
    bit [3:0]  strb;
    bit [2:0]  prot;
    bit [1:0]  resp;
    longint    t_addr, t_data, t_resp;   // handshake cycles (t_data: W, writes only)
    int        addr_wait, data_wait, resp_wait;   // cycles VALID waited for READY
    int        order;                // writes: 0 AWVALID first, 1 WVALID first, 2 same cycle
    int        link;                 // 0/1 master, 10/11/12 slave link
    `uvm_object_utils(axil_txn)
    function new(string name = "axil_txn");
        super.new(name);
    endfunction
    function string key();
        return $sformatf("%0d_%08h_%08h_%0h_%0d_%0d", is_write, addr, data, is_write ? strb : 4'h0, resp, prot);
    endfunction
    function string convert2string();
        return $sformatf("link%0d %s addr=%08h data=%08h strb=%b resp=%b", link,
                         is_write ? "WR" : "RD", addr, data, strb, resp);
    endfunction
endclass

class axil_driver extends uvm_driver #(axil_item);
    `uvm_component_utils(axil_driver)
    virtual axil_if vif;
    int unsigned max_rd = 2, max_wr = 2;     // items held per direction (xbar accepts one)
    bit idle_ready_random = 1;               // RREADY/BREADY random while nothing is due
    axil_item pend;                          // fetched item waiting for room
    axil_item ar_q[$], r_q[$], aw_q[$], w_q[$], b_q[$];
    axil_item ar_head, aw_head, w_head;
    int ar_cnt, aw_cnt, w_cnt, r_wait, b_wait;
    bit ar_on, aw_on, w_on;
    longint n_items, n_aborted;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        idle(1'b1);
        forever begin
            @(posedge vif.clk);
            if (vif.rst_n !== 1'b1) begin
                abort_all();
                idle(1'b0);
                continue;
            end
            handshakes();
            fetch();
            drive();
        end
    endtask

    function void finish(axil_item it, bit aborted);
        it.aborted = aborted;
        it.done = 1'b1;
        if (aborted) n_aborted++;
    endfunction

    function void abort_all();
        foreach (r_q[i]) finish(r_q[i], 1);
        foreach (ar_q[i]) finish(ar_q[i], 1);
        foreach (b_q[i]) finish(b_q[i], 1);
        if (pend != null) begin finish(pend, 1); pend = null; end
        ar_q.delete(); r_q.delete(); aw_q.delete(); w_q.delete(); b_q.delete();
        ar_head = null; aw_head = null; w_head = null;
        ar_on = 0; aw_on = 0; w_on = 0; r_wait = 0; b_wait = 0;
    endfunction

    task idle(bit first);
        vif.arvalid <= 1'b0; vif.awvalid <= 1'b0; vif.wvalid <= 1'b0;
        vif.rready <= 1'b0;  vif.bready <= 1'b0;
        if (first) begin
            vif.araddr <= '0; vif.arprot <= '0; vif.awaddr <= '0; vif.awprot <= '0;
            vif.wdata <= '0;  vif.wstrb <= '0;
        end
    endtask

    function void handshakes();
        axil_item it;
        if (vif.arvalid && vif.arready) begin
            if (ar_q.size() == 0) `uvm_fatal("AXIL_DRV", $sformatf("AR handshake with nothing queued (arvalid=%b ar_on=%b)", vif.arvalid, ar_on))
            it = ar_q.pop_front(); r_q.push_back(it); ar_on = 0; ar_head = null;
        end
        if (vif.rvalid && vif.rready) begin
            if (r_q.size() == 0) `uvm_error("AXIL_DRV", "R handshake without an outstanding read")
            else begin
                it = r_q.pop_front(); it.rdata = vif.rdata; it.resp = vif.rresp; finish(it, 0);
            end
            r_wait = 0;
        end else if (vif.rvalid) r_wait++;
        if (vif.awvalid && vif.awready) begin void'(aw_q.pop_front()); aw_on = 0; aw_head = null; end
        if (vif.wvalid && vif.wready) begin void'(w_q.pop_front()); w_on = 0; w_head = null; end
        if (vif.bvalid && vif.bready) begin
            if (b_q.size() == 0) `uvm_error("AXIL_DRV", "B handshake without an outstanding write")
            else begin
                it = b_q.pop_front(); it.resp = vif.bresp; finish(it, 0);
            end
            b_wait = 0;
        end else if (vif.bvalid) b_wait++;
    endfunction

    function bit has_room(axil_item it);
        return it.is_write ? (b_q.size() < max_wr) : (ar_q.size() + r_q.size() < max_rd);
    endfunction

    task fetch();
        axil_item it;
        forever begin
            if (pend == null) begin
                seq_item_port.try_next_item(it);
                if (it == null) return;
                seq_item_port.item_done();
                pend = it;
                n_items++;
            end
            if (!has_room(pend)) return;
            if (pend.is_write) begin aw_q.push_back(pend); w_q.push_back(pend); b_q.push_back(pend); end
            else ar_q.push_back(pend);
            pend = null;
        end
    endtask

    task drive();
        // AR / AW / W: the oldest entry not yet accepted on each channel
        if (ar_q.size() && ar_head != ar_q[0]) begin ar_head = ar_q[0]; ar_cnt = ar_head.addr_delay; end
        if (aw_q.size() && aw_head != aw_q[0]) begin aw_head = aw_q[0]; aw_cnt = aw_head.addr_delay; end
        if (w_q.size() && w_head != w_q[0]) begin w_head = w_q[0]; w_cnt = w_head.data_delay; end
        if (ar_head != null && !ar_on) begin if (ar_cnt == 0) ar_on = 1; else ar_cnt--; end
        if (aw_head != null && !aw_on) begin if (aw_cnt == 0) aw_on = 1; else aw_cnt--; end
        if (w_head != null && !w_on) begin if (w_cnt == 0) w_on = 1; else w_cnt--; end
        vif.arvalid <= ar_on;
        if (ar_on) begin vif.araddr <= ar_head.addr; vif.arprot <= ar_head.prot; end
        vif.awvalid <= aw_on;
        if (aw_on) begin vif.awaddr <= aw_head.addr; vif.awprot <= aw_head.prot; end
        vif.wvalid <= w_on;
        if (w_on) begin vif.wdata <= w_head.data; vif.wstrb <= w_head.strb; end
        // RREADY / BREADY: low for resp_delay cycles after VALID appears
        if (r_q.size()) vif.rready <= (r_wait >= r_q[0].resp_delay);
        else vif.rready <= idle_ready_random ? $urandom_range(0, 1) : 1'b0;
        if (b_q.size()) vif.bready <= (b_wait >= b_q[0].resp_delay);
        else vif.bready <= idle_ready_random ? $urandom_range(0, 1) : 1'b0;
    endtask
endclass

class axil_monitor extends uvm_monitor;
    `uvm_component_utils(axil_monitor)
    virtual axil_if vif;
    int link;
    uvm_analysis_port #(axil_txn) ap;
    axil_txn ar_q[$], aw_q[$], w_q[$];
    int ar_wait, aw_wait, w_wait, r_wait, b_wait;
    longint cycle;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    task run_phase(uvm_phase phase);
        axil_txn t, d;
        forever begin
            @(posedge vif.clk);
            cycle++;
            if (vif.rst_n !== 1'b1) begin
                ar_q.delete(); aw_q.delete(); w_q.delete();
                ar_wait = 0; aw_wait = 0; w_wait = 0; r_wait = 0; b_wait = 0;
                continue;
            end
            if (vif.arvalid && !vif.arready) ar_wait++;
            if (vif.awvalid && !vif.awready) aw_wait++;
            if (vif.wvalid && !vif.wready) w_wait++;
            if (vif.rvalid && !vif.rready) r_wait++;
            if (vif.bvalid && !vif.bready) b_wait++;
            if (vif.rvalid && vif.rready && ar_q.size()) begin
                t = ar_q.pop_front();
                t.data = vif.rdata; t.resp = vif.rresp; t.t_resp = cycle; t.resp_wait = r_wait;
                ap.write(t);
                r_wait = 0;
            end
            if (vif.bvalid && vif.bready && aw_q.size() && w_q.size()) begin
                t = aw_q.pop_front(); d = w_q.pop_front();
                t.data = d.data; t.strb = d.strb; t.t_data = d.t_data; t.data_wait = d.data_wait;
                t.resp = vif.bresp; t.t_resp = cycle; t.resp_wait = b_wait;
                // VALID stays high until the handshake, so start = handshake - wait
                if (t.t_addr - t.addr_wait < t.t_data - t.data_wait) t.order = 0;
                else if (t.t_addr - t.addr_wait > t.t_data - t.data_wait) t.order = 1;
                else t.order = 2;
                ap.write(t);
                b_wait = 0;
            end
            if (vif.arvalid && vif.arready) begin
                t = axil_txn::type_id::create("t");
                t.link = link; t.is_write = 0; t.addr = vif.araddr; t.prot = vif.arprot;
                t.t_addr = cycle; t.addr_wait = ar_wait;
                ar_q.push_back(t);
                ar_wait = 0;
            end
            if (vif.awvalid && vif.awready) begin
                t = axil_txn::type_id::create("t");
                t.link = link; t.is_write = 1; t.addr = vif.awaddr; t.prot = vif.awprot;
                t.t_addr = cycle; t.addr_wait = aw_wait;
                aw_q.push_back(t);
                aw_wait = 0;
            end
            if (vif.wvalid && vif.wready) begin
                d = axil_txn::type_id::create("d");
                d.data = vif.wdata; d.strb = vif.wstrb; d.t_data = cycle; d.data_wait = w_wait;
                w_q.push_back(d);
                w_wait = 0;
            end
        end
    endtask
endclass

class axil_agent extends uvm_agent;
    `uvm_component_utils(axil_agent)
    virtual axil_if vif;
    uvm_sequencer #(axil_item) sqr;
    axil_driver drv;
    axil_monitor mon;
    int link;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);           // reads is_active from the config DB
        mon = axil_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sqr = uvm_sequencer #(axil_item)::type_id::create("sqr", this);
            drv = axil_driver::type_id::create("drv", this);
        end
    endfunction
    function void connect_phase(uvm_phase phase);
        mon.vif = vif; mon.link = link;
        if (get_is_active() == UVM_ACTIVE) begin
            drv.vif = vif;
            drv.seq_item_port.connect(sqr.seq_item_export);
        end
    endfunction
endclass
