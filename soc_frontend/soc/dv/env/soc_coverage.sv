class soc_coverage extends uvm_subscriber #(axil_item);
  `uvm_component_utils(soc_coverage)
  axil_item sample;
  covergroup axil_cg;
    cp_region: coverpoint sample.addr[31:16] { bins sram={16'h0000}; bins apb={16'h1000}; bins accel={16'h2000}; bins unmapped=default; }
    cp_rw: coverpoint sample.is_write;
    cp_strb: coverpoint sample.strb {
      bins full={4'hf}; bins zero={4'h0};
      bins one_byte={4'h1,4'h2,4'h4,4'h8};
      bins two_byte={4'h3,4'h5,4'h6,4'h9,4'ha,4'hc}; bins other=default;
    }
    region_rw: cross cp_region,cp_rw;
  endgroup
  function new(string name,uvm_component parent); super.new(name,parent); axil_cg=new; endfunction
  function void write(axil_item t); sample=t; axil_cg.sample(); endfunction
endclass
