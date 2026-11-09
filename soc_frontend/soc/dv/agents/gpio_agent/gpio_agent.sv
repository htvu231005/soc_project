// GPIO input driver/output monitor scaffold.
class gpio_agent extends uvm_agent;
  `uvm_component_utils(gpio_agent)
  virtual gpio_if #(16) vif;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(virtual gpio_if#(16))::get(this,"","vif",vif)) `uvm_fatal("GPIO/VIF","missing gpio_if")
  endfunction
endclass
