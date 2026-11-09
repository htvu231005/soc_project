class soc_base_test extends uvm_test;
  `uvm_component_utils(soc_base_test)
  soc_env env; soc_env_cfg cfg;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg=soc_env_cfg::type_id::create("cfg");
    if(!uvm_config_db#(virtual clk_rst_if)::get(this,"","clk_vif",cfg.clk_vif)) `uvm_fatal("TB/VIF","clk_rst_if missing")
    if(!uvm_config_db#(virtual uart_if)::get(this,"","uart_vif",cfg.uart_vif)) `uvm_fatal("TB/VIF","uart_if missing")
    if(!uvm_config_db#(virtual gpio_if#(16))::get(this,"","gpio_vif",cfg.gpio_vif)) `uvm_fatal("TB/VIF","gpio_if missing")
    if(!uvm_config_db#(virtual axil_if)::get(this,"","d_axil_vif",cfg.d_axil_vif)) `uvm_fatal("TB/VIF","D AXI monitor vif missing")
    if(!uvm_config_db#(virtual axil_if)::get(this,"","i_axil_vif",cfg.i_axil_vif)) `uvm_fatal("TB/VIF","I AXI monitor vif missing")
    if(!uvm_config_db#(virtual axil_if)::get(this,"","sram_axil_vif",cfg.sram_axil_vif)) `uvm_fatal("TB/VIF","SRAM AXI monitor vif missing")
    if(!uvm_config_db#(virtual axil_if)::get(this,"","apb_axil_vif",cfg.apb_axil_vif)) `uvm_fatal("TB/VIF","APB AXI monitor vif missing")
    if(!uvm_config_db#(virtual axil_if)::get(this,"","accel_axil_vif",cfg.accel_axil_vif)) `uvm_fatal("TB/VIF","accelerator AXI monitor vif missing")
    uvm_config_db#(soc_env_cfg)::set(this,"env","cfg",cfg);
    env=soc_env::type_id::create("env",this);
  endfunction
endclass
