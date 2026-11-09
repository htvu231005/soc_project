// UART pin-level agent scaffold. Implement bit-time/frame policies here;
// APB register access remains in the module-level AXI/APB harness.
class uart_agent extends uvm_agent;
  `uvm_component_utils(uart_agent)
  virtual uart_if vif;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(virtual uart_if)::get(this,"","vif",vif)) `uvm_fatal("UART/VIF","missing uart_if")
  endfunction
endclass
