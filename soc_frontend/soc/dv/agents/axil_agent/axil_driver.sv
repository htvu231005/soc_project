class axil_driver extends uvm_driver #(axil_item);
  `uvm_component_utils(axil_driver)
  axil_cfg cfg;
  function new(string name, uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axil_cfg)::get(this,"","cfg",cfg)) `uvm_fatal("AXIL/CFG","missing cfg")
  endfunction
  task run_phase(uvm_phase phase);
    axil_item tr;
    cfg.vif.drv_cb.awvalid <= 0; cfg.vif.drv_cb.wvalid <= 0;
    cfg.vif.drv_cb.arvalid <= 0; cfg.vif.drv_cb.bready <= 0; cfg.vif.drv_cb.rready <= 0;
    forever begin
      seq_item_port.get_next_item(tr);
      if (tr.is_write) drive_write(tr); else drive_read(tr);
      seq_item_port.item_done();
    end
  endtask
  task automatic drive_write(axil_item tr);
    bit aw_done, w_done;
    aw_done=0; w_done=0;
    repeat (tr.aw_delay) @(cfg.vif.drv_cb);
    if (!tr.w_before_aw) begin
      cfg.vif.drv_cb.awaddr <= tr.addr; cfg.vif.drv_cb.awvalid <= 1;
    end
    repeat (tr.w_delay) @(cfg.vif.drv_cb);
    cfg.vif.drv_cb.wdata <= tr.data; cfg.vif.drv_cb.wstrb <= tr.strb; cfg.vif.drv_cb.wvalid <= 1;
    if (tr.w_before_aw) begin
      do @(cfg.vif.drv_cb); while (!cfg.vif.drv_cb.wready);
      cfg.vif.drv_cb.wvalid <= 0; w_done=1;
      cfg.vif.drv_cb.awaddr <= tr.addr; cfg.vif.drv_cb.awvalid <= 1;
    end
    while (!aw_done || !w_done) begin
      @(cfg.vif.drv_cb);
      if (!aw_done && cfg.vif.drv_cb.awready) begin cfg.vif.drv_cb.awvalid <= 0; aw_done=1; end
      if (!w_done && cfg.vif.drv_cb.wready) begin cfg.vif.drv_cb.wvalid <= 0; w_done=1; end
    end
    repeat (tr.response_stall) @(cfg.vif.drv_cb);
    cfg.vif.drv_cb.bready <= 1;
    do @(cfg.vif.drv_cb); while (!cfg.vif.drv_cb.bvalid);
    tr.resp = cfg.vif.drv_cb.bresp;
    @(cfg.vif.drv_cb); cfg.vif.drv_cb.bready <= 0;
  endtask
  task automatic drive_read(axil_item tr);
    repeat (tr.aw_delay) @(cfg.vif.drv_cb);
    cfg.vif.drv_cb.araddr <= tr.addr; cfg.vif.drv_cb.arvalid <= 1;
    do @(cfg.vif.drv_cb); while (!cfg.vif.drv_cb.arready);
    cfg.vif.drv_cb.arvalid <= 0;
    repeat (tr.response_stall) @(cfg.vif.drv_cb);
    cfg.vif.drv_cb.rready <= 1;
    do @(cfg.vif.drv_cb); while (!cfg.vif.drv_cb.rvalid);
    tr.resp=cfg.vif.drv_cb.rresp; tr.rdata=cfg.vif.drv_cb.rdata;
    @(cfg.vif.drv_cb); cfg.vif.drv_cb.rready <= 0;
  endtask
endclass
