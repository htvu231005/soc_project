class smoke_test extends soc_base_test;
  `uvm_component_utils(smoke_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    `uvm_info("SMOKE","SoC firmware execution is selected with +SRAM_INIT=<hex>; UART decoder and pass/fail checks are TODO",UVM_LOW)
    repeat(100) @(posedge cfg.clk_vif.clk);
    phase.drop_objection(this);
  endtask
endclass
