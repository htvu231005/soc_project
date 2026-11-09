interface uart_if(input logic clk);
  logic tx, rx;
  modport dut(input rx, output tx);
endinterface
