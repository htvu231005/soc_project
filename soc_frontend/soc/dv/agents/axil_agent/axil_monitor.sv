class axil_monitor extends uvm_monitor;
  `uvm_component_utils(axil_monitor)
  axil_cfg cfg;
  uvm_analysis_port #(axil_item) ap;
  function new(string name, uvm_component parent); super.new(name,parent); ap=new("ap",this); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axil_cfg)::get(this,"","cfg",cfg)) `uvm_fatal("AXIL/CFG","missing cfg")
  endfunction
  task run_phase(uvm_phase phase);
    axil_item tr;
    forever begin
      @(cfg.vif.mon_cb);
      if (cfg.vif.mon_cb.arvalid && cfg.vif.mon_cb.arready) begin
        tr=axil_item::type_id::create("read_observed"); tr.is_write=0; tr.addr=cfg.vif.mon_cb.araddr; ap.write(tr);
      end
      if (cfg.vif.mon_cb.awvalid && cfg.vif.mon_cb.awready) begin
        tr=axil_item::type_id::create("write_addr_observed"); tr.is_write=1; tr.addr=cfg.vif.mon_cb.awaddr; ap.write(tr);
      end
      if (cfg.vif.check_protocol) begin
        if (cfg.vif.mon_cb.rvalid && !cfg.vif.mon_cb.rready) `uvm_info("AXIL/R_STALL","R backpressure observed",UVM_HIGH)
        if (cfg.vif.mon_cb.bvalid && !cfg.vif.mon_cb.bready) `uvm_info("AXIL/B_STALL","B backpressure observed",UVM_HIGH)
      end
    end
  endtask
endclass
