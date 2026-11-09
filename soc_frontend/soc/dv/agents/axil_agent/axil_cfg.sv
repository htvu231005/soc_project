class axil_cfg extends uvm_object;
  `uvm_object_utils(axil_cfg)
  virtual axil_if vif;
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  bit check_protocol = 1;
  function new(string name="axil_cfg"); super.new(name); endfunction
endclass
