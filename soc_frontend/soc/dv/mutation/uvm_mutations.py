"""Mutation check of the UVM environment: each mutant copies one RTL file with
one deliberate bug, recompiles the UVM testbench in its own directory under
soc/build/dv_mut/<id>, runs the UVM test that should notice it, and records
whether the test failed (caught) or passed (missed). Nothing is deleted.

    python soc/dv/mutation/uvm_mutations.py [ids...] [--jobs 4]
"""
import argparse
import json
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOC = ROOT / 'soc'
DV = SOC / 'dv'
Q = Path(r'C:/questasim64_10.7c')
OUT = SOC / 'build' / 'dv_mut'

# id, description, file, test, iterations, old text, new text
MUTANTS = [
    ('X1', 'xbar: AR grant not locked', 'soc_axil_xbar.v', 'soc_chaos_test', 1500,
     "r_lock[ss] <= m_axil_arvalid[ss];", "r_lock[ss] <= 1'b0;"),
    ('X2', 'xbar: B routed to the other master', 'soc_axil_xbar.v', 'soc_sram_test', 1500,
     "                if (w_busy[s] && w_own[m*NS+s]) begin", "                if (w_busy[s] && w_own[((m+1)%NM)*NS+s]) begin"),
    ('X3', 'xbar: I-port allowed everywhere (decode ignores S_ALLOW)', 'soc_axil_xbar.v', 'soc_err_test', 800,
     "assign ar_hit[gm*NS+gs] = S_ALLOW[gm*NS+gs] &&", "assign ar_hit[gm*NS+gs] = 1'b1 &&"),
    ('X4', 'xbar: next read issued before R completes', 'soc_axil_xbar.v', 'soc_sram_test', 1500,
     "r_open[s] = !r_busy[s] || (m_axil_rvalid[s] && m_axil_rready[s]);", "r_open[s] = !r_busy[s] || m_axil_rvalid[s];"),
    # X5/B2 need overlapping traffic to two slaves / reads and writes on the APB
    # link at once; the first run used sram/gpio tests, where neither can happen
    ('X5', 'xbar: second write of a master not held off', 'soc_axil_xbar.v', 'soc_chaos_test', 1500,
     "s_axil_awvalid[idx] && !w_pend[idx] && aw_hit", "s_axil_awvalid[idx] && aw_hit"),
    ('X6', 'xbar: DECERR coded as SLVERR', 'soc_axil_xbar.v', 'soc_err_test', 800,
     "localparam [1:0] DECERR = 2'b11;", "localparam [1:0] DECERR = 2'b10;"),
    ('S1', 'SRAM: read-modify-write merges the wrong lanes', 'soc_axil_sram.v', 'soc_sram_test', 1500,
     "sram_wdata = (sram_rdata & ~rmw_mask) | (rmw_data & rmw_mask);",
     "sram_wdata = (sram_rdata & rmw_mask) | (rmw_data & ~rmw_mask);"),
    ('S2', 'SRAM: partial write done as a full-word write', 'soc_axil_sram.v', 'soc_sram_test', 1500,
     "wire partial = s_axil_wstrb != 4'b1111;", "wire partial = 1'b0;"),
    ('S3', 'SRAM: read data not held while RREADY is low', 'soc_axil_sram.v', 'soc_sram_test', 1500,
     "assign s_axil_rdata = r_first ? sram_rdata : r_hold;", "assign s_axil_rdata = sram_rdata;"),
    ('S4', 'SRAM: output mux follows the current bank', 'soc_sram_wrap.v', 'soc_sram_test', 1500,
     "assign rdata = q[rbank*32 +: 32];", "assign rdata = q[bank*32 +: 32];"),
    ('B1', 'APB bridge: PSLVERR dropped on writes', 'soc_axil2apb.v', 'soc_err_test', 800,
     "s_axil_bresp <= pslverr ? 2'b10 : 2'b00;", "s_axil_bresp <= 2'b00;"),
    ('B2', 'APB bridge: PSTRB not cleared on reads', 'soc_axil2apb.v', 'soc_chaos_test', 1500,
     "pstrb <= 4'b0000;            // APB4: PSTRB is zero on reads", "pstrb <= s_axil_wstrb;"),
    ('T1', 'timer: prescaler off by one', 'soc_timer.v', 'soc_timer_test', 500,
     "if (prescale_cnt >= prescale) begin", "if (prescale_cnt > prescale) begin"),
    ('T2', 'timer: irq ignores its enable bit', 'soc_timer.v', 'soc_timer_test', 500,
     "assign irq = ctrl[1] && match;", "assign irq = match;"),
    ('T3', 'timer: strobes ignored on MTIMECMP_HI', 'soc_timer.v', 'soc_timer_test', 500,
     "10'd5: mtimecmp[63:32] <= merge(mtimecmp[63:32], pwdata, bmask);", "10'd5: mtimecmp[63:32] <= pwdata;"),
    ('U1', 'UART: RX bit order reversed', 'soc_uart.v', 'soc_uart_test', 400,
     "rx_shift <= {rx_sync, rx_shift[7:1]};", "rx_shift <= {rx_shift[6:0], rx_sync};"),
    ('U2', 'UART: TX overflow never flagged', 'soc_uart.v', 'soc_uart_test', 400,
     "if (tx_push && txf_full) tx_overflow <= 1'b1;", "if (1'b0) tx_overflow <= 1'b1;"),
    ('U3', 'UART: RX starts on a low level (bug fixed earlier)', 'soc_uart.v', 'soc_uart_test', 400,
     "if (rx_prev && !rx_sync) begin", "if (!rx_sync) begin"),
    ('U4', 'UART: TX frame one bit short', 'soc_uart.v', 'soc_uart_test', 400,
     "tx_bits <= 4'd9; tx_cnt <= div - 16'd1; tx_busy <= 1'b1;", "tx_bits <= 4'd8; tx_cnt <= div - 16'd1; tx_busy <= 1'b1;"),
    ('U5', 'UART: RX sample offset div/2 - 1 (version before the DV fix)', 'soc_uart.v', 'soc_uart_test', 400,
     "wire [15:0] half_div = (ceil_half < 16'd2) ? 16'd0 : ceil_half - 16'd2;",
     "wire [15:0] half_div = (div[15:1] == 15'd0) ? 16'd0 : {1'b0, div[15:1]} - 16'd1;"),
    ('G1', 'GPIO: SET overwrites DOUT', 'soc_gpio.v', 'soc_gpio_test', 400,
     "10'd3: dout <= dout | value;", "10'd3: dout <= value;"),
    ('G2', 'GPIO: single-flop input synchronizer', 'soc_gpio.v', 'soc_gpio_test', 400,
     "din_meta <= gpio_in; din_sync <= din_meta;", "din_meta <= gpio_in; din_sync <= gpio_in;"),
    ('A1', 'accel: A operand not skewed by row', 'soc_accel.v', 'soc_accel_test', 150,
     "a_feed = (tt >= i && tt - i < 4) ? row[8*(tt - i) +: 8] : 8'd0;", "a_feed = (tt < 4) ? row[8*tt +: 8] : 8'd0;"),
    ('A2', 'accel: accumulate bit ignored', 'soc_accel.v', 'soc_accel_test', 150,
     "wire clear = start && !reg_wdata[1];", "wire clear = start;"),
    ('A3', 'accel: start accepted while busy', 'soc_accel.v', 'soc_accel_test', 150,
     "wire start = reg_we && (word == 14'd1) && reg_wstrb[0] && reg_wdata[0] && !busy;",
     "wire start = reg_we && (word == 14'd1) && reg_wstrb[0] && reg_wdata[0];"),
    ('A4', 'accel: done cannot be cleared by W1C', 'soc_accel.v', 'soc_accel_test', 150,
     "if (reg_we && word == 14'd2 && reg_wstrb[0] && reg_wdata[1]) done_flag <= 1'b0;", "if (1'b0) done_flag <= 1'b0;"),
    ('A5', 'regif: write errors reported as OKAY', 'soc_axil_regif.v', 'soc_err_test', 800,
     "s_axil_bvalid <= 1'b1; s_axil_bresp <= reg_err ? 2'b10 : 2'b00;", "s_axil_bvalid <= 1'b1; s_axil_bresp <= 2'b00;"),
    ('R1', 'reset sync: no asynchronous assertion', 'soc_reset_sync.v', 'soc_reset_test', 40,
     "always @(posedge clk or negedge rst_n_in) begin", "always @(posedge clk) begin"),
    ('R2', 'reset sync: one-flop release', 'soc_reset_sync.v', 'soc_reset_test', 40,
     "assign rst_n_out = sync[1];", "assign rst_n_out = sync[0];"),
]


def run(cmd, cwd, timeout=None):
    try:
        p = subprocess.run([str(c) for c in cmd], cwd=cwd, capture_output=True, text=True, errors='replace',
                           timeout=timeout)
    except subprocess.TimeoutExpired as e:
        out = e.stdout.decode(errors='replace') if isinstance(e.stdout, bytes) else (e.stdout or '')
        return out + '\n*** SIMULATION TIMEOUT (killed by uvm_mutations.py) ***\n'
    return p.stdout + p.stderr


def rtl_files():
    out = []
    for line in (SOC / 'rtl' / 'files.f').read_text().splitlines():
        line = line.strip()
        if line and not line.startswith('+incdir'):
            out.append(ROOT / line)
    return out


def one(m):
    mid, desc, rtl, test, iters, old, new = m
    d = OUT / mid
    d.mkdir(parents=True, exist_ok=True)
    src = (SOC / 'rtl' / rtl).read_text()
    if src.count(old) != 1:
        return dict(id=mid, desc=desc, verdict='PATTERN NOT FOUND')
    (d / rtl).write_text(src.replace(old, new))
    files = [(d / rtl) if f.name == rtl else f for f in rtl_files()]
    run([Q / 'win64' / 'vlib', 'work'], d)
    run([Q / 'win64' / 'vmap', 'mtiUvm', Q / 'uvm-1.2'], d)
    log = run([Q / 'win64' / 'vlog', '-quiet', '-work', 'work', f'+incdir+{(ROOT / "RV32I" / "rtl").as_posix()}',
               *[f.as_posix() for f in files]], d)
    log += run([Q / 'win64' / 'vlog', '-quiet', '-sv', '-work', 'work', '-L', 'mtiUvm',
                f'+incdir+{(Q / "verilog_src" / "uvm-1.2" / "src").as_posix()}', f'+incdir+{(DV / "src").as_posix()}',
                (SOC / 'sim' / 'sram_2k_macro.v').as_posix(), (DV / 'if' / 'soc_dv_ifs.sv').as_posix(),
                (DV / 'sva' / 'soc_sva.sv').as_posix(), (DV / 'src' / 'soc_dv_pkg.sv').as_posix(),
                (DV / 'tb' / 'tb_top.sv').as_posix()], d)
    if '** Error' in log:
        return dict(id=mid, desc=desc, verdict='COMPILE ERROR', detail=log[-500:])
    log = run([Q / 'win64' / 'vsim', '-c', '-L', 'mtiUvm', '-sv_lib', (Q / 'uvm-1.2' / 'win64' / 'uvm_dpi').as_posix(),
               'work.tb_top', f'+UVM_TESTNAME={test}', f'+ITERS={iters}', '-sv_seed', '1',
               '-do', 'run -all; quit -f'], d, timeout=3600)
    (d / 'sim.log').write_text(log)
    failed = 'TEST FAILED' in log or not re.search(r'UVM_ERROR :\s+0', log) or 'TEST PASSED' not in log
    ids = sorted(set(re.findall(r'UVM_(?:ERROR|FATAL) \S+ @ \d+: \S+ \[(\w+)\]', log)))
    assertions = sorted(set(re.findall(r'\[SVA\] \[(\w+)\]', log)))
    if 'SIMULATION TIMEOUT' in log:
        return dict(id=mid, desc=desc, test=test, verdict='TIMEOUT', checks=ids[:6], assertions=assertions[:4])
    return dict(id=mid, desc=desc, test=test, verdict='caught' if failed else 'MISSED',
                checks=ids[:6], assertions=assertions[:4])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('ids', nargs='*')
    ap.add_argument('--jobs', type=int, default=4)
    a = ap.parse_args()
    sel = [m for m in MUTANTS if not a.ids or m[0] in a.ids]
    res = []
    with ThreadPoolExecutor(max_workers=a.jobs) as pool:
        for r in pool.map(one, sel):
            res.append(r)
            print(f'{r["id"]:3s} {r["desc"]:58s} {r["verdict"]:8s} {r.get("checks", "")} {r.get("assertions", "")}', flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / 'mutations.json').write_text(json.dumps(res, indent=2) + '\n')
    print(f'{sum(r["verdict"] == "caught" for r in res)}/{len(res)} caught')


if __name__ == '__main__':
    main()
