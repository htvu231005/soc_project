`timescale 1ns/1ps
// Random-wait APB4 memory used only by tb_axil_unit_top.  It makes the bridge
// hold its APB payload through real wait states and produces an SLVERR at one
// address so AXI response translation is checked.
module axil_unit_apb_mem #(
  parameter int WORDS = 64,
  parameter int ERROR_WORD = WORDS - 1,
  parameter int MAX_WAIT = 4
) (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [31:0] paddr,
  input  logic [31:0] pwdata,
  input  logic [3:0]  pstrb,
  output logic [31:0] prdata,
  output logic        pready,
  output logic        pslverr
);
  logic [31:0] mem [0:WORDS-1];
  int unsigned wait_count;
  int unsigned transfer_count;
  int unsigned protocol_errors;
  logic setup_seen;
  logic wait_seen;
  logic [68:0] held_payload;
  wire [$clog2(WORDS)-1:0] word = paddr[$clog2(WORDS)+1:2];

  initial begin
    int i;
    wait_count = 0;
    transfer_count = 0;
    protocol_errors = 0;
    setup_seen = 1'b0;
    wait_seen = 1'b0;
    held_payload = '0;
    pready = 1'b0;
    pslverr = 1'b0;
    prdata = '0;
    for (i = 0; i < WORDS; i++)
      mem[i] = '0;
  end

  // Responses are produced before the following rising edge, when the bridge
  // samples PREADY/PSLVERR/PRDATA.
  always @(negedge clk) begin
    if (!rst_n) begin
      pready <= 1'b0;
      pslverr <= 1'b0;
      prdata <= '0;
      wait_count <= 0;
    end else if (psel && penable) begin
      pready <= (wait_count >= MAX_WAIT) || ($urandom_range(0, 3) == 0);
      if ((wait_count >= MAX_WAIT) || ($urandom_range(0, 3) == 0))
        wait_count <= 0;
      else
        wait_count <= wait_count + 1;
      pslverr <= ((wait_count >= MAX_WAIT) || ($urandom_range(0, 3) == 0)) && (word == ERROR_WORD);
      if (word < WORDS)
        prdata <= mem[word];
      else
        prdata <= '0;
    end else begin
      pready <= $urandom_range(0, 1);
      pslverr <= 1'b0;
      prdata <= '0;
      wait_count <= 0;
    end
  end

  always @(posedge clk) begin
    int byte_index;
    if (!rst_n) begin
      setup_seen <= 1'b0;
      wait_seen <= 1'b0;
    end else begin
      if (penable && !psel) begin
        protocol_errors <= protocol_errors + 1;
        $error("APB PENABLE rose without PSEL");
      end
      if (psel && penable && !setup_seen) begin
        protocol_errors <= protocol_errors + 1;
        $error("APB ACCESS occurred without a SETUP cycle");
      end
      if (wait_seen && !(psel && penable)) begin
        protocol_errors <= protocol_errors + 1;
        $error("APB transfer disappeared while waiting for PREADY");
      end
      if (wait_seen && ({paddr, pwrite, pwdata, pstrb} !== held_payload)) begin
        protocol_errors <= protocol_errors + 1;
        $error("APB payload changed while PREADY was low");
      end
      if (psel && !pwrite && pstrb != 4'b0000) begin
        protocol_errors <= protocol_errors + 1;
        $error("APB read drove nonzero PSTRB");
      end
      if (psel && penable && pready) begin
        transfer_count <= transfer_count + 1;
        if (pwrite && (word != ERROR_WORD))
          for (byte_index = 0; byte_index < 4; byte_index++)
            if (pstrb[byte_index])
              mem[word][byte_index*8 +: 8] <= pwdata[byte_index*8 +: 8];
      end
      setup_seen <= psel && !penable;
      wait_seen <= psel && penable && !pready;
      held_payload <= {paddr, pwrite, pwdata, pstrb};
    end
  end
endmodule
