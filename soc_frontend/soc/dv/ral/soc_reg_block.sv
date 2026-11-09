class soc_reg_block extends uvm_reg_block;
  `uvm_object_utils(soc_reg_block)
  uvm_reg_map default_map;
  function new(string name="soc_reg_block"); super.new(name,UVM_NO_COVERAGE); endfunction
  virtual function void build();
    default_map=create_map("default_map",'h0,4,UVM_LITTLE_ENDIAN,1);
    lock_model();
  endfunction
endclass
