class soc_base_seq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(soc_base_seq)
  `uvm_declare_p_sequencer(soc_vseqr)
  function new(string name="soc_base_seq"); super.new(name); endfunction
endclass
