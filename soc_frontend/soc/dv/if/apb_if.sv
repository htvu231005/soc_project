interface apb_if(input logic clk, input logic rst_n);
  logic [31:0] paddr, pwdata, prdata;
  logic [3:0] pstrb;
  logic pwrite, psel, penable, pready, pslverr;
  clocking mon_cb @(posedge clk);
    default input #1step;
    input paddr, pwdata, prdata, pstrb, pwrite, psel, penable, pready, pslverr;
  endclocking
  modport monitor(clocking mon_cb, input clk, rst_n);
endinterface
