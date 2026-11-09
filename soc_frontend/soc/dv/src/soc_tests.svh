// Tests: one virtual sequence each, after a power-on reset.
// +ITERS=<n> overrides the number of randomized iterations.

class soc_base_test extends uvm_test;
    `uvm_component_utils(soc_base_test)
    soc_env    env;
    soc_dv_cfg cfg;
    soc_base_vseq vseq;
    int unsigned default_iters = 1000;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        cfg = soc_dv_cfg::type_id::create("cfg");
        uvm_config_db #(soc_dv_cfg)::set(this, "env", "cfg", cfg);
        env = soc_env::type_id::create("env", this);
    endfunction

    virtual function soc_base_vseq make_vseq();
        return soc_smoke_vseq::type_id::create("vseq");
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        env.rst.power_on();
        vseq = make_vseq();
        vseq.env = env;
        vseq.n = default_iters;
        void'($value$plusargs("ITERS=%d", vseq.n));
        vseq.start(null);
        // let the last UART frame and accelerator run finish under the checker
        repeat (400) @(posedge env.m0.vif.clk);
        phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
        uvm_report_server rs = uvm_report_server::get_server();
        `uvm_info("ITERS", $sformatf("%s: %0d randomized iterations (requested %0d), driver items m0=%0d m1=%0d, aborted by reset %0d, uart frames %0d/%0d/%0d, gpio changes %0d",
                  get_type_name(), vseq.iters, vseq.n, env.m0.drv.n_items, env.m1.drv.n_items,
                  env.m0.drv.n_aborted + env.m1.drv.n_aborted,
                  env.uart_drv.n_frames[0], env.uart_drv.n_frames[1], env.uart_drv.n_frames[2],
                  env.gpio_drv.n_changes), UVM_NONE)
        if (rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL) == 0 && env.chk.n_errors == 0)
            `uvm_info("RESULT", "TEST PASSED", UVM_NONE)
        else
            `uvm_info("RESULT", "TEST FAILED", UVM_NONE)
    endfunction
endclass

`define SOC_TEST(NAME, VSEQ, ITERS) \
class NAME extends soc_base_test; \
    `uvm_component_utils(NAME) \
    function new(string name, uvm_component parent); \
        super.new(name, parent); \
        default_iters = ITERS; \
    endfunction \
    virtual function soc_base_vseq make_vseq(); \
        VSEQ v = VSEQ::type_id::create("vseq"); \
        return v; \
    endfunction \
endclass

`SOC_TEST(soc_smoke_test, soc_smoke_vseq, 1)
`SOC_TEST(soc_sram_test,  soc_sram_vseq,  32000)
`SOC_TEST(soc_chaos_test, soc_chaos_vseq, 16000)
`SOC_TEST(soc_err_test,   soc_err_vseq,   8000)
`SOC_TEST(soc_timer_test, soc_timer_vseq, 8000)
`SOC_TEST(soc_uart_test,  soc_uart_vseq,  8000)
`SOC_TEST(soc_gpio_test,  soc_gpio_vseq,  8000)
`SOC_TEST(soc_accel_test, soc_accel_vseq, 3000)
`SOC_TEST(soc_reset_test, soc_reset_vseq, 400)
`undef SOC_TEST
