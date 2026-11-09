module axil_sva #(parameter int MAX_OUT=1)(
  input logic clk,rst_n,
  input logic [31:0] awaddr,wdata,araddr,rdata,
  input logic [2:0] awprot,arprot,
  input logic [3:0] wstrb,
  input logic [1:0] bresp,rresp,
  input logic awvalid,awready,wvalid,wready,bvalid,bready,
  input logic arvalid,arready,rvalid,rready
);
  property p_aw_stable; @(posedge clk) disable iff(!rst_n) awvalid&&!awready |=> awvalid&&$stable({awaddr,awprot}); endproperty
  property p_w_stable; @(posedge clk) disable iff(!rst_n) wvalid&&!wready |=> wvalid&&$stable({wdata,wstrb}); endproperty
  property p_ar_stable; @(posedge clk) disable iff(!rst_n) arvalid&&!arready |=> arvalid&&$stable({araddr,arprot}); endproperty
  property p_b_stable; @(posedge clk) disable iff(!rst_n) bvalid&&!bready |=> bvalid&&$stable(bresp); endproperty
  property p_r_stable; @(posedge clk) disable iff(!rst_n) rvalid&&!rready |=> rvalid&&$stable({rdata,rresp}); endproperty
  assert property(p_aw_stable) else $error("AXI AW changed while stalled");
  assert property(p_w_stable) else $error("AXI W changed while stalled");
  assert property(p_ar_stable) else $error("AXI AR changed while stalled");
  assert property(p_b_stable) else $error("AXI B changed while stalled");
  assert property(p_r_stable) else $error("AXI R changed while stalled");
endmodule
