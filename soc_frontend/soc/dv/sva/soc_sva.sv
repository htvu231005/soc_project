`timescale 1ns/1ps
// Assertion failures are reported through UVM so that they fail the test.
`define SVA_ERR(MSG) uvm_pkg::uvm_report_error("SVA", MSG)
`define SVA_FATAL(MSG) uvm_pkg::uvm_report_fatal("SVA", MSG)
// Protocol assertions bound to every AXI4-Lite link and to the APB bus.

module axil_sva #(
    parameter string NAME = "axil",
    parameter int MAX_OUT = 1,          // accepted, unanswered reads (or writes)
    parameter int LIVE = 1000           // cycles the slave side may stall a channel
) (
    input logic clk, rst_n,
    input logic [31:0] awaddr, input logic [2:0] awprot, input logic awvalid, awready,
    input logic [31:0] wdata,  input logic [3:0] wstrb,  input logic wvalid,  wready,
    input logic [1:0]  bresp,  input logic bvalid,  bready,
    input logic [31:0] araddr, input logic [2:0] arprot, input logic arvalid, arready,
    input logic [31:0] rdata,  input logic [1:0] rresp,  input logic rvalid,  rready
);
    default clocking cb @(posedge clk); endclocking
    default disable iff (!rst_n);

    int n_ar, n_r, n_aw, n_w, n_b;
    always @(posedge clk) begin
        if (!rst_n) begin
            n_ar <= 0; n_r <= 0; n_aw <= 0; n_w <= 0; n_b <= 0;
        end else begin
            n_ar <= n_ar + (arvalid && arready);
            n_r  <= n_r  + (rvalid && rready);
            n_aw <= n_aw + (awvalid && awready);
            n_w  <= n_w  + (wvalid && wready);
            n_b  <= n_b  + (bvalid && bready);
        end
    end
    wire [31:0] wr_done = (n_aw < n_w) ? n_aw : n_w;

    // Liveness: a request held without READY, or an accepted request without
    // its response, for LIVE cycles is a hang. It is fatal because the stuck
    // sequence would otherwise keep the simulation running for ever.
    int ar_wait, aw_wait, w_wait, r_wait, b_wait;
    always @(posedge clk) begin
        if (!rst_n) begin
            ar_wait <= 0; aw_wait <= 0; w_wait <= 0; r_wait <= 0; b_wait <= 0;
        end else begin
            ar_wait <= (arvalid && !arready) ? ar_wait + 1 : 0;
            aw_wait <= (awvalid && !awready) ? aw_wait + 1 : 0;
            w_wait  <= (wvalid && !wready) ? w_wait + 1 : 0;
            r_wait  <= (n_ar > n_r && !rvalid) ? r_wait + 1 : 0;
            b_wait  <= (wr_done > n_b && !bvalid) ? b_wait + 1 : 0;
        end
    end
    a_live: assert property (ar_wait < LIVE && aw_wait < LIVE && w_wait < LIVE &&
                             r_wait < LIVE && b_wait < LIVE)
                 else `SVA_FATAL($sformatf("[%s] no progress for %0d cycles (AR %0d AW %0d W %0d R %0d B %0d)",
                                           NAME, LIVE, ar_wait, aw_wait, w_wait, r_wait, b_wait));

    a_no_x:      assert property (!$isunknown({awvalid, awready, wvalid, wready, bvalid, bready,
                                               arvalid, arready, rvalid, rready}))
                 else `SVA_ERR($sformatf("[%s] X on VALID/READY", NAME));
    a_aw_stable: assert property (awvalid && !awready |=> awvalid && $stable(awaddr) && $stable(awprot))
                 else `SVA_ERR($sformatf("[%s] AW dropped or changed before AWREADY", NAME));
    a_w_stable:  assert property (wvalid && !wready |=> wvalid && $stable(wdata) && $stable(wstrb))
                 else `SVA_ERR($sformatf("[%s] W dropped or changed before WREADY", NAME));
    a_ar_stable: assert property (arvalid && !arready |=> arvalid && $stable(araddr) && $stable(arprot))
                 else `SVA_ERR($sformatf("[%s] AR dropped or changed before ARREADY", NAME));
    a_r_stable:  assert property (rvalid && !rready |=> rvalid && $stable(rdata) && $stable(rresp))
                 else `SVA_ERR($sformatf("[%s] R dropped or changed before RREADY", NAME));
    a_b_stable:  assert property (bvalid && !bready |=> bvalid && $stable(bresp))
                 else `SVA_ERR($sformatf("[%s] B dropped or changed before BREADY", NAME));
    a_r_only_after_ar: assert property (rvalid |-> n_ar > n_r)
                 else `SVA_ERR($sformatf("[%s] RVALID without an accepted AR", NAME));
    a_b_only_after_aw_w: assert property (bvalid |-> wr_done > n_b)
                 else `SVA_ERR($sformatf("[%s] BVALID before AW and W", NAME));
    a_rd_outstanding: assert property (n_ar - n_r <= MAX_OUT)
                 else `SVA_ERR($sformatf("[%s] too many reads outstanding", NAME));
    a_wr_outstanding: assert property (n_aw - n_b <= MAX_OUT && n_w - n_b <= MAX_OUT)
                 else `SVA_ERR($sformatf("[%s] too many writes outstanding", NAME));

    c_ar_wait:   cover property (arvalid && !arready ##1 arvalid && arready);
    c_aw_wait:   cover property (awvalid && !awready ##1 awvalid && awready);
    c_w_wait:    cover property (wvalid && !wready ##1 wvalid && wready);
    c_r_wait:    cover property (rvalid && !rready ##1 rvalid && rready);
    c_b_wait:    cover property (bvalid && !bready ##1 bvalid && bready);
    c_w_first:   cover property (wvalid && wready && !awvalid && n_aw == n_b);
    c_rd_wr_together: cover property (arvalid && arready && awvalid && awready);
endmodule

module apb_sva (
    input logic clk, rst_n,
    input logic psel, penable, pwrite, pready, pslverr,
    input logic [31:0] paddr, pwdata, prdata,
    input logic [3:0] pstrb
);
    default clocking cb @(posedge clk); endclocking
    default disable iff (!rst_n);

    a_enable_needs_sel: assert property (penable |-> psel)
                        else `SVA_ERR($sformatf("[apb] PENABLE without PSEL"));
    a_setup_to_access:  assert property (psel && !penable |=> psel && penable)
                        else `SVA_ERR($sformatf("[apb] SETUP not followed by ACCESS"));
    a_access_from_setup: assert property ($rose(penable) |-> $past(psel && !penable))
                        else `SVA_ERR($sformatf("[apb] ACCESS without SETUP"));
    a_setup_stable:     assert property (psel && !penable |=> $stable({paddr, pwrite, pwdata, pstrb}))
                        else `SVA_ERR($sformatf("[apb] payload changed between SETUP and ACCESS"));
    a_wait_stable:      assert property (psel && penable && !pready |=>
                                         psel && penable && $stable({paddr, pwrite, pwdata, pstrb}))
                        else `SVA_ERR($sformatf("[apb] payload changed in a wait state"));
    a_read_strb_zero:   assert property (psel && !pwrite |-> pstrb == 4'b0000)
                        else `SVA_ERR($sformatf("[apb] PSTRB not zero on a read"));
    a_no_x:             assert property (!$isunknown({psel, penable}))
                        else `SVA_ERR($sformatf("[apb] X on PSEL/PENABLE"));

    c_read:   cover property (psel && penable && pready && !pwrite);
    c_write:  cover property (psel && penable && pready && pwrite);
    c_slverr: cover property (psel && penable && pready && pslverr);
endmodule
