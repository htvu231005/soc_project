# Coverage exclusions for the SoC. Applied by soc/dv/run_dv.py to the merged
# UCDB before the reports are written (vsim -viewcov merged.ucdb).
#
# Only items that cannot be reached in this SoC are excluded, and each group
# says why. Everything reachable is covered by stimulus instead. The excluded
# items with their source lines are listed in coverage_excluded.txt.
#
# Questa sometimes applies only the first node of a multi-node -togglenode
# list, so every node gets its own command.
proc tgl {du args} {
    foreach n $args { coverage exclude -du $du -togglenode $n }
}

# ---------------------------------------------------------------------------
# 1. Integer loop variables of combinational for-loops: not hardware (no flop
#    and no net after synthesis).
tgl soc_axil_xbar k m s sm ss idx
tgl soc_apb_mux n
tgl soc_accel n
tgl rv32i_regfile i

# ---------------------------------------------------------------------------
# 2. Address bits fixed by the crossbar decode. A transaction reaches a slave
#    only if its address hits that slave's window, so on the slave links the
#    window bits never change:
#      SRAM  (16 KiB, mask 0xFFFF_C000): addr[31:14] = 0
#      APB   (0x1000_xxxx)             : addr[31:16] = 0x1000
#      accel (0x2000_xxxx)             : addr[31:16] = 0x2000
#    Bit 28 (APB) and bit 29 (accel) do toggle: 0 at reset, 1 on the first
#    transfer. The links are packed as [s*32 +: 32].
foreach du {soc_fabric soc_axil_xbar} {
    if {$du eq "soc_fabric"} { set p sx } else { set p m_axil }
    foreach ch {araddr awaddr} {
        tgl $du "${p}_${ch}\[31:14\]" "${p}_${ch}\[59:48\]" "${p}_${ch}\[63:61\]" \
                "${p}_${ch}\[92:80\]" "${p}_${ch}\[95:94\]"
    }
}
#    The same window bits after the APB bridge and inside the accelerator.
tgl soc_fabric   {paddr[27:16]} {paddr[31:29]}
tgl soc_axil2apb {paddr[27:16]} {paddr[31:29]}
tgl soc_accel    {reg_addr[28:16]} {reg_addr[31:30]}

# ---------------------------------------------------------------------------
# 3. Response bits that are constant on the slave links. DECERR (2'b11) is
#    made inside the crossbar, so no slave drives resp[0] = 1, and the SRAM
#    controller never returns an error (resp[1] = 0 on link 0 too).
#    Links: [1:0] SRAM, [3:2] APB, [5:4] accelerator.
tgl soc_fabric     {sx_bresp[0]} {sx_bresp[1]} {sx_bresp[2]} {sx_bresp[4]}
tgl soc_fabric     {sx_rresp[0]} {sx_rresp[1]} {sx_rresp[2]} {sx_rresp[4]}
tgl soc_axil_xbar  {m_axil_bresp[0]} {m_axil_bresp[1]} {m_axil_bresp[2]} {m_axil_bresp[4]}
tgl soc_axil_xbar  {m_axil_rresp[0]} {m_axil_rresp[1]} {m_axil_rresp[2]} {m_axil_rresp[4]}
tgl soc_axil2apb   {s_axil_bresp[0]} {s_axil_rresp[0]}
tgl soc_axil_regif {s_axil_bresp[0]} {s_axil_rresp[0]}

# ---------------------------------------------------------------------------
# 4. No APB wait states: timer, UART, GPIO and the hole responder all answer
#    in the ACCESS cycle (pready is a constant 1).
tgl soc_fabric  pready {pready_s[0]} {pready_s[1]} {pready_s[2]}
tgl soc_apb_mux pready
#    so the bridge never sees "ACCESS and not pready"
coverage exclude -du soc_axil2apb -linerange 71 -allfalse
#    and the wait-state stability assertion never has an attempt
coverage exclude -assertpath /tb_top/sva_apb/a_wait_stable

# ---------------------------------------------------------------------------
# 5. Read-data bits no register drives. UART registers use bits [15:0] and
#    bit 31 (TXDATA full / RXDATA empty); GPIO is 16 bits wide.
#    prdata_s packs the APB slaves as [timer | uart | gpio].
tgl soc_uart   {prdata[30:16]}
tgl soc_gpio   {prdata[31:16]}
tgl soc_fabric {prdata_s[62:48]} {prdata_s[95:80]}

# ---------------------------------------------------------------------------
# 6. UART constant bits: tx_shift[9] is the stop bit, 1 at reset, loaded as 1
#    and shifted in as 1; half_div = div[15:1] - 1 (or 0) never sets bit 15.
tgl soc_uart {tx_shift[9]} {half_div[15]}

# ---------------------------------------------------------------------------
# 7. Crossbar, master 1 (instruction port) may only reach the SRAM
#    (S_ALLOW = 3'b001): every (m1, slave 1/2) signal is constant 0 and slaves
#    1/2 are only granted to master 0. Index = m*NS + s, NS = 3.
tgl soc_axil_xbar {ar_hit[5:4]} {aw_hit[5:4]} {r_grant[5:4]} {w_grant[5:4]} {r_own[5:4]} {w_own[5:4]}
tgl soc_axil_xbar {r_gidx[2:1]} {w_gidx[2:1]}
#    clog2 is a constant function evaluated at elaboration, never at run time
coverage exclude -du soc_axil_xbar -feccondrow 70 1-2
coverage exclude -du soc_axil_xbar -linerange 69-70

# ---------------------------------------------------------------------------
# 8. Split AW/W handshakes. All three slaves accept AW and W in the same cycle
#    (awready = wready = do_wr), so aw_hs and wd_hs always come together and
#    the crossbar's aw_done / wd_done flags are never set in the SoC. (They are
#    exercised by the block-level tb_axil_xbar, whose slave models accept AW
#    and W separately; see coverage_unit_tbs.txt.)
coverage exclude -du soc_axil_xbar -linerange 255-256
coverage exclude -du soc_axil_xbar -fecexprrow 183 2-3
coverage exclude -du soc_axil_xbar -fecexprrow 186 2
coverage exclude -du soc_axil_xbar -fecexprrow 189 2
coverage exclude -du soc_axil_xbar -fecexprrow 190 2
coverage exclude -du soc_axil_xbar -fecexprrow 195 2 6
tgl soc_axil_xbar {aw_done[2:0]} {wd_done[2:0]}
#    A write is granted only while the slave is free or its B is accepted in
#    this cycle (w_open), so on line 257 w_busy implies bvalid && bready.
coverage exclude -du soc_axil_xbar -feccondrow 257 3 5
#    The core adapter's "W accepted before AW" case: the crossbar never raises
#    WREADY before AWREADY (slaves: same cycle; DECERR responder: AW first).
coverage exclude -du soc_core2axil -linerange 71
coverage exclude -du soc_core2axil -fecexprrow 45 2
coverage exclude -du soc_core2axil -fecexprrow 52 4
tgl soc_core2axil w_done

# ---------------------------------------------------------------------------
# 9. Unreachable defaults.
#    accelerator_top row_sel is driven with 4'b0001 << c_row (always one-hot).
coverage exclude -du accelerator_top -linerange 131-136
#    soc_axil2apb state only ever holds IDLE/SETUP/ACCESS/RRESP/BRESP.
coverage exclude -du soc_axil2apb -linerange 83

# ---------------------------------------------------------------------------
# 10. FIFO pop while empty: both users gate pop with !empty
#     (tx_pop = !tx_busy && !txf_empty, rx_pop = rd && ... && !rxf_empty).
coverage exclude -du soc_fifo -feccondrow 27 4

# ---------------------------------------------------------------------------
# 11. Back-to-back requests at the accelerator. Only master 0 reaches it and
#     the crossbar does not forward a master's next AR (AW) until its R (B) is
#     done, so a new request never meets an R/B being accepted.
coverage exclude -du soc_axil_regif -fecexprrow 37 6
coverage exclude -du soc_axil_regif -fecexprrow 38 8

# ---------------------------------------------------------------------------
# 12. Handshake orders the slaves never produce (see 8): W cannot complete
#     before AW on any link, and a slave never accepts AR and AW in one cycle
#     (do_rd = want_rd && !do_wr).
foreach i {m0 m1 s0 s1 s2} { coverage exclude -dirpath /tb_top/sva_$i/c_w_first }
foreach i {s0 s1 s2} { coverage exclude -dirpath /tb_top/sva_$i/c_rd_wr_together }

# ---------------------------------------------------------------------------
# 13. Core side of soc_top (exercised by the firmware tests only).
#     The adapters drive constant PROT (data 3'b000, instruction 3'b100) and
#     tie BREADY/RREADY to 1.
tgl soc_top {mx_arprot[5:0]} {mx_awprot[5:0]} {mx_bready[1:0]} {mx_rready[1:0]}
#     The instruction adapter is read-only (we = 0, wdata = 0, wstrb = 0), so
#     its write channel and the crossbar's write responses to it never move.
tgl soc_top {mx_awvalid[1]} {mx_wvalid[1]} {mx_wdata[63:32]} {mx_wstrb[7:4]}
tgl soc_top {mx_awready[1]} {mx_wready[1]} {mx_bvalid[1]} {mx_bresp[3:2]}
#     The core puts word addresses on the data port (dmem_addr =
#     {mem_result[31:2], 2'b00}; byte lanes go in WSTRB).
tgl rv32i_core {dmem_addr[1:0]}
tgl soc_top {d_addr[1:0]} {mx_araddr[1:0]} {mx_awaddr[1:0]}

# ---------------------------------------------------------------------------
# 14. RV32I core.
#     Trap causes are 0..7 and 11, so cause bits [31:4] never move; the
#     decode-stage causes (ex_cause) are only 0, 1, 2, 3 and 11, so bit 2 does
#     not move there either.
tgl rv32i_core {ex_cause[31:4]} {ex_cause[2]} {execute_cause[31:4]} {mem_cause[31:4]} {trap_cause[31:4]}
tgl soc_top {trap_cause[31:4]}
#     Fetch requests are always word aligned: a misaligned next_pc raises the
#     exception in the fetch stage instead of a request (rv32i_fetch line 43).
tgl rv32i_fetch {request_pc[1:0]}
tgl rv32i_core {imem_addr[1:0]}
tgl soc_top {i_addr[1:0]} {mx_araddr[33:32]} {mx_awaddr[33:32]}
#     Instructions retire only from the 16 KiB SRAM (any other fetch traps);
#     the core testbench's memory is 16 KiB as well.
tgl rv32i_core {retire_pc[31:14]} {wb_pc[31:14]}
tgl soc_top {retire_pc[31:14]}
#     Redundant "!trap_valid" terms: when a trap is recorded EX and MEM are
#     flushed (lines 180/210) and WB loads mem_fire, which is itself gated by
#     !trap_valid, so trap_valid = 1 always comes with every *_valid = 0.
coverage exclude -du rv32i_core -fecexprrow 80 6
coverage exclude -du rv32i_core -fecexprrow 140 12
coverage exclude -du rv32i_core -fecexprrow 151 6
coverage exclude -du rv32i_core -fecexprrow 155 10
coverage exclude -du rv32i_core -fecexprrow 232 4
#     EX slot update: with ex_valid = 0 and no trap/redirect, if_ready is 1,
#     so the if / else-if chain on lines 173-198 always takes a branch.
coverage exclude -du rv32i_core -linerange 173 -allfalse
#     Full case defaults: funct3 is 3 bits and every value has its own item;
#     the ALU only ever receives the eleven op codes the decoder produces.
coverage exclude -du rv32i_decode -linerange 44
coverage exclude -du rv32i_decode -linerange 63
coverage exclude -du rv32i_alu -linerange 20
#     PC bit 0 is always 0: branch and JAL offsets are even and JALR clears
#     bit 0 of its target. Retired instructions are also word aligned (a
#     misaligned target traps in EX, redirect = ... && !execute_exc).
tgl rv32i_fetch {next_pc[0]} {pc[0]}
tgl rv32i_core {if_pc[0]} {ex_pc[0]} {mem_pc[0]} {trap_pc[0]} {wb_pc[1:0]} {retire_pc[1:0]}
#     In the SoC (RESET_VECTOR = 0) no PC is ever misaligned: only a misaligned
#     reset vector reaches the fetch-stage misaligned path (core test
#     reset_misaligned, RESET_VECTOR = 2), and soc_top exists only in the SoC.
tgl soc_top {trap_pc[1:0]} {retire_pc[1:0]}
#     imem_addr is collapsed into soc_top.i_addr in the SoC instance, where every
#     bit toggles (fetches up to 0x3000 and the fault at 0xFFFF_FFFC, each
#     followed by a reboot); the by-DU view only sees the core testbench's copy,
#     whose programs stay below 2 KiB.
tgl rv32i_core {imem_addr[31:11]}
#     Fetch line 37: stop (= trap_valid) only rises the cycle after a trap
#     flush, which marks every outstanding fetch as killed (line 53), and no
#     new request is issued during flush or stop; so a response with !killed
#     and !flush never meets stop = 1.
coverage exclude -du rv32i_fetch -feccondrow 37 6

# ---------------------------------------------------------------------------
# 15. Not RTL: the port expressions of the coverage bind (rv32i_fcov.sv, e.g.
#     .fwd_mem(...)) are evaluated in rv32i_core's scope and Questa counts
#     their terms under that design unit, reported at line 128 (the .fwd_mem
#     line of rv32i_fcov.sv; line 128 of rv32i_core.v holds no expression).
coverage exclude -du rv32i_core -fecexprrow 128 4 11
