class axil_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(axil_reg_adapter)
  function new(string name="axil_reg_adapter"); super.new(name); supports_byte_enable=1; provides_responses=0; endfunction
  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    axil_item tr=axil_item::type_id::create("reg2bus");
    tr.addr=rw.addr; tr.data=rw.data; tr.is_write=(rw.kind==UVM_WRITE); tr.strb=rw.byte_en; return tr;
  endfunction
  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    axil_item tr;
    if(!$cast(tr,bus_item)) begin rw.status=UVM_NOT_OK; return; end
    rw.kind=tr.is_write ? UVM_WRITE : UVM_READ; rw.addr=tr.addr; rw.data=tr.rdata;
    rw.byte_en=tr.strb; rw.status=(tr.resp==2'b00) ? UVM_IS_OK : UVM_NOT_OK;
  endfunction
endclass
