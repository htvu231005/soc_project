class axil_item extends uvm_sequence_item;
  rand bit [31:0] addr, data;
  rand bit [3:0] strb;
  rand bit is_write;
  rand int unsigned aw_delay, w_delay, response_stall;
  rand bit w_before_aw;
  bit [1:0] resp;
  bit [31:0] rdata;
  typedef enum {ERR_NONE, ERR_DECERR, ERR_SLVERR} err_e;
  rand err_e expected_error;
  `uvm_object_utils_begin(axil_item)
    `uvm_field_int(addr, UVM_ALL_ON) `uvm_field_int(data, UVM_ALL_ON)
    `uvm_field_int(strb, UVM_ALL_ON) `uvm_field_int(is_write, UVM_ALL_ON)
    `uvm_field_int(aw_delay, UVM_ALL_ON) `uvm_field_int(w_delay, UVM_ALL_ON)
    `uvm_field_int(response_stall, UVM_ALL_ON) `uvm_field_int(w_before_aw, UVM_ALL_ON)
    `uvm_field_int(resp, UVM_ALL_ON) `uvm_field_int(rdata, UVM_ALL_ON)
    `uvm_field_enum(err_e, expected_error, UVM_ALL_ON)
  `uvm_object_utils_end
  constraint c_delay { aw_delay inside {[0:8]}; w_delay inside {[0:8]}; response_stall inside {[0:12]}; }
  function new(string name="axil_item"); super.new(name); endfunction
endclass
