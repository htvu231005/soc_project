// Passive APB monitor scaffold. Bind to DUT u_apb pins in the module-level top.
class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)
  virtual apb_if vif;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(virtual apb_if)::get(this,"","vif",vif)) `uvm_fatal("APB/VIF","missing apb_if")
  endfunction
endclass
