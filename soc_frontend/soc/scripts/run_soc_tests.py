"""Build the firmware, compile the SoC RTL and run every testbench.

    python soc/scripts/run_soc_tests.py                       # all, QuestaSim
    python soc/scripts/run_soc_tests.py --tests uart_test     # selected SoC tests
    python soc/scripts/run_soc_tests.py --xbar-seeds 1,2,3,4,5,6,7,8 --slave-seeds 1,2
    python soc/scripts/run_soc_tests.py --sim xrun            # Cadence Xcelium

Logs and summary.json go to soc/build/sim. Only QuestaSim has been run in
this workspace; the xrun path follows the same steps but is untested here.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]          # final_project/
SOC = ROOT / 'soc'
sys.path.insert(0, str(SOC / 'sw'))
import build as firmware                            # noqa: E402

UART_DIV = 16
# name, extra plusargs; tests with 'cause' expect that trap instead of ECALL.
SOC_TESTS = [
    dict(name='hello'),
    dict(name='sram_test'),
    dict(name='gpio_test'),
    dict(name='timer_test'),
    dict(name='uart_test', loopback=True),
    dict(name='accel_test'),
    dict(name='algo_test'),
    dict(name='err_load_unmapped', cause=5, tval=0x30000000),
    dict(name='err_store_apb', cause=7, tval=0x10005000),
    dict(name='err_accel_reg', cause=5, tval=0x20000100),
    dict(name='err_fetch', cause=1, tval=0x10000000),
    dict(name='err_store_unmapped', cause=7, tval=0x30000004),
    dict(name='uart_rx_test', plus=['+UART_RX_DRIVE']),
    dict(name='irq_test', plus=['+IRQ_TO_GPIO']),
    dict(name='long_test', plus=['+TIMEOUT=10000000']),
    # asynchronous resets in the middle of running programs (image reused)
    dict(name='reset_algo', image='algo_test', plus=['+RESET_EVERY=9000', '+RESET_COUNT=4']),
    dict(name='reset_uart', image='uart_test', loopback=True,
         plus=['+RESET_EVERY=7000', '+RESET_COUNT=3']),
    # code in the upper SRAM, and traps at the top of the address space; each
    # program is rebooted after its trap so the PC and trap registers go back to 0
    dict(name='high_code', plus=['+REBOOT_AFTER_HALT=1']),
    dict(name='err_fetch_high', cause=1, tval=0xfffffffc, plus=['+REBOOT_AFTER_HALT=1']),
    dict(name='err_load_misaligned', cause=4, tval=0xffffffff, plus=['+REBOOT_AFTER_HALT=1']),
    dict(name='err_store_misaligned', cause=6, tval=0xfffffffd, plus=['+REBOOT_AFTER_HALT=1']),
    # one trap per boot, rebooted after each; see the table in trap_sweep.c
    dict(name='trap_sweep', plus=['+REBOOT_AFTER_HALT=13'] + [
        f'+HALT{k}_{f}' for k, (cause, tval) in enumerate(
            [(2, 0xffffffff)] + [(2, w) for w in (0x02000033, 0x02001033, 0x02002033, 0x02003033,
                                                  0x02004033, 0x02005033, 0x02006033, 0x02007033,
                                                  0x02001013, 0x02005013)] +
            [(0, 0x00002e02), (3, 0x00002e00)])
        for f in (f'CAUSE={cause}', f'TVAL={tval:08x}')]),
]
TB_FILES = ['soc/sim/sram_2k_macro.v', 'soc/tb/axil_checker.v', 'soc/tb/axil_rand_master.v',
            'soc/tb/apb_mem_model.v', 'soc/tb/tb_axil_xbar.v', 'soc/tb/tb_axil_slaves.v',
            'soc/tb/tb_soc.v']


def run(cmd, cwd, timeout=1800):
    proc = subprocess.run([str(c) for c in cmd], cwd=cwd, capture_output=True, text=True,
                          errors='replace', timeout=timeout)
    return proc.returncode, proc.stdout + proc.stderr


def source_list(out):
    """files.f paths are relative to final_project; write an absolute copy."""
    lines = []
    for line in (SOC / 'rtl' / 'files.f').read_text().splitlines():
        line = line.strip()
        if not line:
            continue
        if line.startswith('+incdir+'):
            lines.append('+incdir+' + (ROOT / line[len('+incdir+'):]).as_posix())
        else:
            lines.append((ROOT / line).as_posix())
    lines += [(ROOT / f).as_posix() for f in TB_FILES]
    path = out / 'sources.f'
    path.write_text('\n'.join(lines) + '\n')
    return path


class Questa:
    def __init__(self, bindir, out):
        self.out = out
        self.tool = lambda name: str(Path(bindir) / name) if bindir else name

    def compile(self, sources):
        code, log = run([self.tool('vlib'), 'work'], self.out)
        code2, log2 = run([self.tool('vlog'), '-work', 'work', '-f', sources], self.out)
        log += log2
        (self.out / 'compile.log').write_text(log)
        if code or code2 or re.search(r'\*\* Error', log):
            raise SystemExit('compile failed, see ' + str(self.out / 'compile.log'))

    def simulate(self, top, plusargs, log_name):
        cmd = [self.tool('vsim'), '-c', '-onfinish', 'exit', f'work.{top}', *plusargs,
               '-do', 'run -all; quit -f']
        _, log = run(cmd, self.out)
        (self.out / log_name).write_text(log)
        return log


class Xrun:
    def __init__(self, bindir, out):
        self.out = out
        self.tool = str(Path(bindir) / 'xrun') if bindir else 'xrun'
        self.sources = None

    def compile(self, sources):
        self.sources = sources
        for top in ('tb_soc', 'tb_axil_xbar', 'tb_axil_slaves'):
            code, log = run([self.tool, '-elaborate', '-f', sources, '-top', top,
                             '-snapshot', top, '-access', '+r'], self.out)
            (self.out / f'compile_{top}.log').write_text(log)
            if code:
                raise SystemExit(f'compile failed, see compile_{top}.log')

    def simulate(self, top, plusargs, log_name):
        _, log = run([self.tool, '-R', '-snapshot', top, *plusargs], self.out)
        (self.out / log_name).write_text(log)
        return log


def default_questa_bin():
    if shutil.which('vsim'):
        return None
    for candidate in (r'C:\questasim64_10.7c\win64', r'C:\intelFPGA\modelsim_ase\win32aloem'):
        if (Path(candidate) / 'vsim.exe').exists():
            return candidate
    return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--sim', choices=['questa', 'xrun'], default='questa')
    parser.add_argument('--bin', help='simulator bin directory (default: PATH)')
    parser.add_argument('--tests', help='comma-separated SoC test names (default: all)')
    parser.add_argument('--xbar-seeds', default='1,2,3,4,5', help='seeds for tb_axil_xbar ("" to skip)')
    parser.add_argument('--slave-seeds', default='1,2,3', help='seeds for tb_axil_slaves ("" to skip)')
    parser.add_argument('--out', type=Path, default=SOC / 'build' / 'sim')
    args = parser.parse_args()

    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    selected = SOC_TESTS
    if args.tests is not None:
        names = [n for n in args.tests.split(',') if n]
        selected = [t for t in SOC_TESTS if t['name'] in names]
        if len(selected) != len(names):
            raise SystemExit('unknown test in --tests')
    start = time.time()

    prefix = firmware.find_prefix()
    images = {}
    for test in selected:
        image = test.get('image', test['name'])
        if image not in images:
            images[image] = firmware.build(image, SOC / 'build' / 'sw', prefix, UART_DIV)[0]

    bindir = args.bin if args.bin else (default_questa_bin() if args.sim == 'questa' else None)
    sim = Questa(bindir, out) if args.sim == 'questa' else Xrun(bindir, out)
    sim.compile(source_list(out))

    results, failed = [], 0
    for seed in [s for s in args.xbar_seeds.split(',') if s]:
        log = sim.simulate('tb_axil_xbar', [f'+SEED={seed}'], f'xbar_seed{seed}.log')
        ok = 'TEST PASSED' in log
        failed += not ok
        cyc = re.search(r'(\d+) cycles, seed', log)
        results.append(dict(test=f'tb_axil_xbar seed {seed}', passed=ok,
                            cycles=int(cyc.group(1)) if cyc else None))
        print(f'{"PASS" if ok else "FAIL"}  tb_axil_xbar seed={seed}', flush=True)

    for seed in [s for s in args.slave_seeds.split(',') if s]:
        log = sim.simulate('tb_axil_slaves', [f'+SEED={seed}'], f'slaves_seed{seed}.log')
        ok = 'TEST PASSED' in log
        failed += not ok
        cyc = re.search(r'axil_slaves: (\d+) cycles', log)
        results.append(dict(test=f'tb_axil_slaves seed {seed}', passed=ok,
                            cycles=int(cyc.group(1)) if cyc else None))
        print(f'{"PASS" if ok else "FAIL"}  tb_axil_slaves seed={seed}', flush=True)

    for test in selected:
        name = test['name']
        plus = [f'+SRAM_INIT={images[test.get("image", name)].as_posix()}', f'+UART_DIV={UART_DIV}']
        plus += test.get('plus', [])
        if test.get('loopback'):
            plus.append('+UART_LOOPBACK')
        if 'cause' in test:
            plus += [f'+EXPECT_CAUSE={test["cause"]}', f'+EXPECT_TVAL={test["tval"]:08x}']
        log = sim.simulate('tb_soc', plus, f'{name}.log')
        ok = 'TEST PASSED' in log
        failed += not ok
        stats = re.search(r'STATS cycles=(\d+) instret=(\d+) CPI=([\d.]+)', log)
        entry = dict(test=name, passed=ok)
        if stats:
            entry.update(cycles=int(stats.group(1)), instret=int(stats.group(2)),
                         cpi=float(stats.group(3)))
        trap = re.search(r'trap cause=(\d+) pc=(\w+) tval=(\w+)', log)
        if trap:
            entry['trap'] = dict(cause=int(trap.group(1)), pc=trap.group(2), tval=trap.group(3))
        results.append(entry)
        detail = f'cycles={entry.get("cycles")} instret={entry.get("instret")} CPI={entry.get("cpi")}'
        print(f'{"PASS" if ok else "FAIL"}  {name:18s} {detail}', flush=True)

    summary = dict(simulator=args.sim, passed=len(results) - failed, failed=failed,
                   elapsed_seconds=round(time.time() - start, 1), results=results)
    (out / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
    print(f'{len(results) - failed}/{len(results)} passed in {summary["elapsed_seconds"]} s; '
          f'logs in {out}')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
