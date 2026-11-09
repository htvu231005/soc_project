`ifndef GATE_SIM
bind soc_top axil_sva #(.MAX_OUT(1)) sva_cpu_d (
 .clk(clk),.rst_n(rst_sync_n),.awaddr(mx_awaddr[31:0]),.awprot(mx_awprot[2:0]),.awvalid(mx_awvalid[0]),.awready(mx_awready[0]),
 .wdata(mx_wdata[31:0]),.wstrb(mx_wstrb[3:0]),.wvalid(mx_wvalid[0]),.wready(mx_wready[0]),.bresp(mx_bresp[1:0]),.bvalid(mx_bvalid[0]),.bready(mx_bready[0]),
 .araddr(mx_araddr[31:0]),.arprot(mx_arprot[2:0]),.arvalid(mx_arvalid[0]),.arready(mx_arready[0]),.rdata(mx_rdata[31:0]),.rresp(mx_rresp[1:0]),.rvalid(mx_rvalid[0]),.rready(mx_rready[0]));
bind soc_top axil_sva #(.MAX_OUT(1)) sva_cpu_i (
 .clk(clk),.rst_n(rst_sync_n),.awaddr(mx_awaddr[63:32]),.awprot(mx_awprot[5:3]),.awvalid(mx_awvalid[1]),.awready(mx_awready[1]),
 .wdata(mx_wdata[63:32]),.wstrb(mx_wstrb[7:4]),.wvalid(mx_wvalid[1]),.wready(mx_wready[1]),.bresp(mx_bresp[3:2]),.bvalid(mx_bvalid[1]),.bready(mx_bready[1]),
 .araddr(mx_araddr[63:32]),.arprot(mx_arprot[5:3]),.arvalid(mx_arvalid[1]),.arready(mx_arready[1]),.rdata(mx_rdata[63:32]),.rresp(mx_rresp[3:2]),.rvalid(mx_rvalid[1]),.rready(mx_rready[1]));
`endif
