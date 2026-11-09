interface clk_rst_if;
  bit clk = 0;
  bit rst_n = 0;
  always #10ns clk = ~clk;
  initial begin #100ns rst_n = 1'b1; end

  task automatic apply_reset(input time width = 35ns);
    rst_n = 1'b1;
    #1ns rst_n = 1'b0;
    #(width) rst_n = 1'b1;
  endtask
endinterface
