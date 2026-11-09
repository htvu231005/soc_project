class soc_env extends uvm_env;
  `uvm_component_utils(soc_env)
  soc_env_cfg cfg;
  axil_agent d_mon,i_mon,sram_mon,apb_mon,accel_mon;
  soc_vseqr vseqr; soc_scoreboard sb; soc_coverage cov;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    axil_cfg ac;
    super.build_phase(phase);
    if(!uvm_config_db#(soc_env_cfg)::get(this,"","cfg",cfg)) `uvm_fatal("ENV/CFG","missing soc_env_cfg")
    vseqr=soc_vseqr::type_id::create("vseqr",this);
    sb=soc_scoreboard::type_id::create("sb",this);
    if(cfg.enable_coverage) cov=soc_coverage::type_id::create("cov",this);
    `uvm_info("ENV","AXI monitors attach to hierarchical links; active AXI mode requires a module-level DUT harness",UVM_LOW)
    create_monitor("d_mon",cfg.d_axil_vif,d_mon);
    create_monitor("i_mon",cfg.i_axil_vif,i_mon);
    create_monitor("sram_mon",cfg.sram_axil_vif,sram_mon);
    create_monitor("apb_mon",cfg.apb_axil_vif,apb_mon);
    create_monitor("accel_mon",cfg.accel_axil_vif,accel_mon);
  endfunction
  function void create_monitor(string nm, virtual axil_if vif, output axil_agent ag);
    axil_cfg ac=axil_cfg::type_id::create({nm,"_cfg"}); ac.vif=vif; ac.is_active=UVM_PASSIVE;
    uvm_config_db#(axil_cfg)::set(this,nm,"cfg",ac);
    ag=axil_agent::type_id::create(nm,this);
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    d_mon.mon.ap.connect(sb.axil_imp); i_mon.mon.ap.connect(sb.axil_imp);
    sram_mon.mon.ap.connect(sb.axil_imp); apb_mon.mon.ap.connect(sb.axil_imp); accel_mon.mon.ap.connect(sb.axil_imp);
    if(cfg.enable_coverage) begin
      d_mon.mon.ap.connect(cov.analysis_export); i_mon.mon.ap.connect(cov.analysis_export);
      sram_mon.mon.ap.connect(cov.analysis_export); apb_mon.mon.ap.connect(cov.analysis_export); accel_mon.mon.ap.connect(cov.analysis_export);
    end
  endfunction
endclass
