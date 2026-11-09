// Master-side scoreboard, environment and virtual sequencer.

`uvm_analysis_imp_decl(_m0)
`uvm_analysis_imp_decl(_m1)
`uvm_analysis_imp_decl(_slv)

class soc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(soc_scoreboard)
    uvm_analysis_imp_m0  #(axil_txn, soc_scoreboard) m0_imp;
    uvm_analysis_imp_m1  #(axil_txn, soc_scoreboard) m1_imp;
    uvm_analysis_imp_slv #(axil_txn, soc_scoreboard) slv_imp;
    soc_cov cov;
    int route[3][string];             // +1 seen on the slave link, -1 seen at the master
    longint n_txn[2], n_err, n_resp[2][4];

    function new(string name, uvm_component parent);
        super.new(name, parent);
        m0_imp = new("m0_imp", this);
        m1_imp = new("m1_imp", this);
        slv_imp = new("slv_imp", this);
    endfunction

    function void check_master(int m, axil_txn t);
        bit [1:0] exp = expected_resp(m, t.addr);
        region_e r = region_of(t.addr);
        int s;
        n_txn[m]++;
        n_resp[m][t.resp]++;
        if (t.resp !== exp) begin
            n_err++;
            `uvm_error("SB_RESP", $sformatf("master %0d %s: expected resp %b", m, t.convert2string(), exp))
        end
        s = slave_of(r);
        if (exp != DECERR && s >= 0) count_route(s, t.key(), -1);
        if (m == 0)
            cov.cg_m0.sample(r, t.is_write, t.resp, t.strb, t.order, t.addr_wait, t.resp_wait, t.prot);
        else
            cov.cg_m1.sample(r == R_SRAM, t.is_write, t.resp, t.order, t.resp_wait);
    endfunction

    function void write_m0(axil_txn t); check_master(0, t); endfunction
    function void write_m1(axil_txn t); check_master(1, t); endfunction
    function void write_slv(axil_txn t); count_route(t.link - 10, t.key(), 1); endfunction

    // master-side and slave-side sightings of a transaction cancel out
    function void count_route(int s, string k, int inc);
        int v = route[s].exists(k) ? route[s][k] + inc : inc;
        if (v == 0) route[s].delete(k); else route[s][k] = v;
    endfunction

    function void check_phase(uvm_phase phase);
        int bad = 0;
        foreach (route[s]) foreach (route[s][k]) if (route[s][k] != 0) begin
            bad++;
            if (bad <= 10)
                `uvm_error("SB_ROUTE", $sformatf("slave %0d transaction %s: master/slave count %0d", s, k, route[s][k]))
        end
        if (bad) n_err += bad;
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SB", $sformatf("m0 %0d txns (OKAY %0d SLVERR %0d DECERR %0d), m1 %0d txns (OKAY %0d DECERR %0d), %0d errors",
                  n_txn[0], n_resp[0][0], n_resp[0][2], n_resp[0][3], n_txn[1], n_resp[1][0], n_resp[1][3], n_err), UVM_LOW)
    endfunction
endclass

class soc_env extends uvm_env;
    `uvm_component_utils(soc_env)
    soc_dv_cfg     cfg;
    axil_agent     m0, m1, s0, s1, s2;
    uvm_sequencer #(uart_item) uart_sqr;
    uart_driver    uart_drv;
    uvm_sequencer #(gpio_item) gpio_sqr;
    gpio_driver    gpio_drv;
    rst_ctrl       rst;
    soc_cov        cov;
    soc_checker    chk;
    soc_scoreboard sb;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if (!uvm_config_db #(soc_dv_cfg)::get(this, "", "cfg", cfg)) `uvm_fatal("ENV", "no cfg")
        m0 = axil_agent::type_id::create("m0", this);
        m1 = axil_agent::type_id::create("m1", this);
        s0 = axil_agent::type_id::create("s0", this);
        s1 = axil_agent::type_id::create("s1", this);
        s2 = axil_agent::type_id::create("s2", this);
        uvm_config_db #(uvm_active_passive_enum)::set(this, "s0", "is_active", UVM_PASSIVE);
        uvm_config_db #(uvm_active_passive_enum)::set(this, "s1", "is_active", UVM_PASSIVE);
        uvm_config_db #(uvm_active_passive_enum)::set(this, "s2", "is_active", UVM_PASSIVE);
        uart_sqr = uvm_sequencer #(uart_item)::type_id::create("uart_sqr", this);
        uart_drv = uart_driver::type_id::create("uart_drv", this);
        gpio_sqr = uvm_sequencer #(gpio_item)::type_id::create("gpio_sqr", this);
        gpio_drv = gpio_driver::type_id::create("gpio_drv", this);
        rst = rst_ctrl::type_id::create("rst", this);
        cov = soc_cov::type_id::create("cov", this);
        chk = soc_checker::type_id::create("chk", this);
        sb = soc_scoreboard::type_id::create("sb", this);
        if (!uvm_config_db #(virtual axil_if)::get(this, "", "m0_vif", m0.vif)) `uvm_fatal("ENV", "m0_vif")
        if (!uvm_config_db #(virtual axil_if)::get(this, "", "m1_vif", m1.vif)) `uvm_fatal("ENV", "m1_vif")
        if (!uvm_config_db #(virtual axil_if)::get(this, "", "s0_vif", s0.vif)) `uvm_fatal("ENV", "s0_vif")
        if (!uvm_config_db #(virtual axil_if)::get(this, "", "s1_vif", s1.vif)) `uvm_fatal("ENV", "s1_vif")
        if (!uvm_config_db #(virtual axil_if)::get(this, "", "s2_vif", s2.vif)) `uvm_fatal("ENV", "s2_vif")
        m0.link = 0; m1.link = 1; s0.link = 10; s1.link = 11; s2.link = 12;
    endfunction

    function void connect_phase(uvm_phase phase);
        virtual axil_if v;
        uart_drv.seq_item_port.connect(uart_sqr.seq_item_export);
        gpio_drv.seq_item_port.connect(gpio_sqr.seq_item_export);
        void'(uvm_config_db #(virtual uart_if)::get(this, "", "uart_vif", uart_drv.vif));
        void'(uvm_config_db #(virtual gpio_if)::get(this, "", "gpio_vif", gpio_drv.vif));
        void'(uvm_config_db #(virtual rst_if)::get(this, "", "rst_vif", rst.vif));
        uart_drv.cfg = cfg; uart_drv.cov = cov; rst.cfg = cfg;
        chk.cfg = cfg; chk.cov = cov; sb.cov = cov;
        chk.s0 = s0.vif; chk.s1 = s1.vif; chk.s2 = s2.vif; chk.m0 = m0.vif; chk.m1 = m1.vif;
        void'(uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", chk.apb));
        void'(uvm_config_db #(virtual uart_if)::get(this, "", "uart_vif", chk.uif));
        void'(uvm_config_db #(virtual gpio_if)::get(this, "", "gpio_vif", chk.gif));
        void'(uvm_config_db #(virtual probe_if)::get(this, "", "probe_vif", chk.pif));
        void'(uvm_config_db #(virtual rst_if)::get(this, "", "rst_vif", chk.rif));
        m0.mon.ap.connect(sb.m0_imp);
        m1.mon.ap.connect(sb.m1_imp);
        s0.mon.ap.connect(sb.slv_imp);
        s1.mon.ap.connect(sb.slv_imp);
        s2.mon.ap.connect(sb.slv_imp);
    endfunction
endclass
