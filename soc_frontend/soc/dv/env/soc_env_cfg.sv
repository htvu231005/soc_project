class soc_env_cfg extends uvm_object;
  `uvm_object_utils(soc_env_cfg)
  typedef enum {MODE_A_MODULE, MODE_B_FIRMWARE} mode_e;
  mode_e mode = MODE_B_FIRMWARE;
  int unsigned sram_banks=4;
  bit enable_scoreboard=1, enable_coverage=1;
  virtual clk_rst_if clk_vif;
  virtual uart_if uart_vif;
  virtual gpio_if #(16) gpio_vif;
  virtual axil_if d_axil_vif, i_axil_vif, sram_axil_vif, apb_axil_vif, accel_axil_vif;
  function new(string name="soc_env_cfg"); super.new(name); endfunction
endclass
