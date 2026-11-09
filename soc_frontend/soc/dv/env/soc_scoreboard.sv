class soc_scoreboard extends uvm_component;
  `uvm_component_utils(soc_scoreboard)
  uvm_analysis_imp #(axil_item,soc_scoreboard) axil_imp;
  longint unsigned reads, writes;
  function new(string name,uvm_component parent); super.new(name,parent); axil_imp=new("axil_imp",this); endfunction
  function void write(axil_item tr);
    if (tr.is_write) writes++; else reads++;
  endfunction
  function void report_phase(uvm_phase phase);
    `uvm_info("SOC/SB",$sformatf("observed AXI handshakes: reads=%0d writes=%0d",reads,writes),UVM_LOW)
  endfunction
endclass
