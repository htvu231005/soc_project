interface gpio_if #(parameter int W=16)(input logic clk);
  logic [W-1:0] gpio_in, gpio_out, gpio_oe;
  logic [1:0] irq_mirror;
  modport dut(input gpio_in, output gpio_out, gpio_oe);
endinterface
