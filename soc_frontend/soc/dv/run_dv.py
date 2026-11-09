"""Full DV regression with coverage (QuestaSim, UVM 1.2).

    python soc/dv/run_dv.py                 # everything (about 1 hour)
    python soc/dv/run_dv.py --only uvm      # UVM tests only
    python soc/dv/run_dv.py --scale 0.1     # 10 % of the random iterations

Steps: UVM tests on soc_fabric, firmware tests and Verilog testbenches on
soc_top, the RV32I core regression; every run saves a UCDB with code coverage
of the RTL (statements, branches, conditions, expressions, FSMs, toggles),
functional covergroups and assertions. The UCDBs are merged, the reviewed
exclusions in soc/dv/cov/exclusions.do are applied, and the reports go to
soc/build/dv_cov (summary.json, coverage_*.txt).
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOC = ROOT / 'soc'
DV = SOC / 'dv'
sys.path.insert(0, str(SOC / 'sw'))
sys.path.insert(0, str(SOC / 'scripts'))
import build as firmware                      # noqa: E402
import run_soc_tests as soc_runner            # noqa: E402

QROOT = Path(os.environ.get('QUESTA_ROOT', r'C:\questasim64_10.7c'))
QBIN = QROOT / 'win64'
UVM_SRC = (QROOT / 'verilog_src' / 'uvm-1.2' / 'src').as_posix()
UVM_LIB = (QROOT / 'uvm-1.2').as_posix()
UVM_DPI = (QROOT / 'uvm-1.2' / 'win64' / 'uvm_dpi').as_posix()

# test, iterations per seed, seeds. Measured iterations (randomized
# transactions / frames / operations / resets) add up to just over 100,000.
UVM_TESTS = [
    ('soc_smoke_test', 1, [1]),
    ('soc_sram_test', 20000, [1, 2]),
    ('soc_chaos_test', 10000, [1, 2]),
    ('soc_err_test', 6000, [1, 2]),
    ('soc_timer_test', 5000, [1, 2]),
    ('soc_uart_test', 8000, [1, 2]),       # about 0.45 iteration per unit (frames, bursts)
    ('soc_gpio_test', 5000, [1, 2]),
    ('soc_accel_test', 2000, [1, 2]),
    ('soc_reset_test', 300, [1, 2]),
]


def tool(name):
    return str(QBIN / name)


def run(cmd, cwd, timeout=7200):
    proc = subprocess.run([str(c) for c in cmd], cwd=cwd, capture_output=True, text=True,
                          errors='replace', timeout=timeout)
    return proc.returncode, proc.stdout + proc.stderr


def rtl_files():
    files = []
    for line in (SOC / 'rtl' / 'files.f').read_text().splitlines():
        line = line.strip()
        if line and not line.startswith('+incdir'):
            files.append((ROOT / line).as_posix())
    return files


def compile_rtl(work_dir):
    run([tool('vlib'), 'work'], work_dir)
    code, log = run([tool('vlog'), '-work', 'work', f'+incdir+{(ROOT / "RV32I" / "rtl").as_posix()}',
                     '+cover=bcesft', *rtl_files()], work_dir)
    if code or '** Error' in log:
        raise SystemExit('RTL compile failed:\n' + log)
    return log


def compile_uvm(out):
    out.mkdir(parents=True, exist_ok=True)
    log = compile_rtl(out)
    run([tool('vmap'), 'mtiUvm', UVM_LIB], out)
    code, l2 = run([tool('vlog'), '-sv', '-work', 'work', '-L', 'mtiUvm', f'+incdir+{UVM_SRC}',
                    f'+incdir+{(DV / "src").as_posix()}',
                    (SOC / 'sim' / 'sram_2k_macro.v').as_posix(),
                    (DV / 'if' / 'soc_dv_ifs.sv').as_posix(), (DV / 'sva' / 'soc_sva.sv').as_posix(),
                    (DV / 'src' / 'soc_dv_pkg.sv').as_posix(), (DV / 'tb' / 'tb_top.sv').as_posix()], out)
    (out / 'compile.log').write_text(log + l2)
    if code or '** Error' in l2:
        raise SystemExit('UVM compile failed, see ' + str(out / 'compile.log'))


def compile_legacy(out):
    out.mkdir(parents=True, exist_ok=True)
    log = compile_rtl(out)
    tb = [(SOC / f).as_posix() for f in ('sim/sram_2k_macro.v', 'tb/axil_checker.v', 'tb/axil_rand_master.v',
                                         'tb/apb_mem_model.v', 'tb/tb_axil_xbar.v', 'tb/tb_axil_slaves.v',
                                         'tb/tb_soc.v')]
    code, l2 = run([tool('vlog'), '-work', 'work', *tb], out)
    code3, l3 = run([tool('vlog'), '-sv', '-work', 'work', (DV / 'cov' / 'rv32i_fcov.sv').as_posix()], out)
    (out / 'compile.log').write_text(log + l2 + l3)
    if code or code3 or '** Error' in l2 + l3:
        raise SystemExit('legacy compile failed, see ' + str(out / 'compile.log'))


def vsim(out, top, args, name, extra=()):
    ucdb = (out / f'{name}.ucdb').as_posix()
    cmd = [tool('vsim'), '-c', '-coverage', '-onfinish', 'exit', *extra, f'work.{top}', *args,
           '-do', f'coverage save -onexit {ucdb}; run -all; quit -f']
    t0 = time.time()
    _, log = run(cmd, out)
    (out / f'{name}.log').write_text(log)
    return log, time.time() - t0


def run_uvm(out, scale, jobs):
    results = []

    def one(spec):
        test, iters, seed = spec
        n = max(1, int(iters * scale)) if iters > 1 else 1
        name = f'{test}_s{seed}'
        log, dt = vsim(out, 'tb_top', [f'+UVM_TESTNAME={test}', f'+ITERS={n}', f'-sv_seed', str(seed)], name,
                       extra=['-L', 'mtiUvm', '-sv_lib', UVM_DPI])
        ok = 'TEST PASSED' in log and re.search(r'UVM_ERROR :\s+0', log) and re.search(r'UVM_FATAL :\s+0', log)
        it = re.search(r'(\d+) randomized iterations', log)
        chk = re.search(r'(\d+) cycles, (\d+) checks, (\d+) mismatches', log)
        errs = sorted(set(re.findall(r'UVM_(?:ERROR|FATAL) \S+ @ \d+: \S+ \[(\w+)\]', log)))
        return dict(test=name, passed=bool(ok), iterations=int(it.group(1)) if it else 0,
                    cycles=int(chk.group(1)) if chk else 0, checks=int(chk.group(2)) if chk else 0,
                    mismatches=int(chk.group(3)) if chk else -1, error_ids=errs, seconds=round(dt, 1))

    specs = [(t, n, s) for t, n, seeds in UVM_TESTS for s in seeds]
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for r in pool.map(one, specs):
            results.append(r)
            print(f'{"PASS" if r["passed"] else "FAIL"}  {r["test"]:24s} iters={r["iterations"]:6d} '
                  f'checks={r["checks"]:9d} {r["error_ids"] or ""}', flush=True)
    return results


def run_legacy(out, jobs):
    images = {}
    prefix = firmware.find_prefix()
    for t in soc_runner.SOC_TESTS:
        img = t.get('image', t['name'])
        if img not in images:
            images[img] = firmware.build(img, SOC / 'build' / 'sw', prefix, soc_runner.UART_DIV)[0]
    specs = [('tb_axil_xbar', [f'+SEED={s}'], f'xbar_s{s}') for s in (1, 2, 3)]
    specs += [('tb_axil_slaves', [f'+SEED={s}'], f'slaves_s{s}') for s in (1, 2)]
    for t in soc_runner.SOC_TESTS:
        plus = [f'+SRAM_INIT={images[t.get("image", t["name"])].as_posix()}', f'+UART_DIV={soc_runner.UART_DIV}']
        plus += t.get('plus', [])
        if t.get('loopback'):
            plus.append('+UART_LOOPBACK')
        if 'cause' in t:
            plus += [f'+EXPECT_CAUSE={t["cause"]}', f'+EXPECT_TVAL={t["tval"]:08x}']
        specs.append(('tb_soc', plus, 'fw_' + t['name']))

    def one(spec):
        top, plus, name = spec
        extra = ['work.rv32i_fcov_bind'] if top == 'tb_soc' else []
        log, dt = vsim(out, top, plus, name, extra=extra)
        return dict(test=name, passed='TEST PASSED' in log, seconds=round(dt, 1))

    results = []
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for r in pool.map(one, specs):
            results.append(r)
            print(f'{"PASS" if r["passed"] else "FAIL"}  {r["test"]}', flush=True)
    return results


def run_core(out):
    out.mkdir(parents=True, exist_ok=True)
    cmd = [sys.executable, str(ROOT / 'RV32I' / 'scripts' / 'run_tests.py'), '--sim', 'modelsim',
           '--modelsim-bin', str(QBIN), '--seeds', '1,17', '--output', 'build/regression_cov',
           '--cover-dir', str(out), '--extra-sv', (DV / 'cov' / 'rv32i_fcov.sv').as_posix(),
           '--extra-top', 'rv32i_fcov_bind']
    code, log = run(cmd, ROOT / 'RV32I', timeout=14400)
    (out / 'core_regression.log').write_text(log)
    m = re.search(r'PASS (\d+) simulations', log)
    return dict(test='rv32i_core_regression', passed=code == 0 and m is not None,
                simulations=int(m.group(1)) if m else 0)


def is_unit_tb(p):
    # block-level testbenches instantiate the blocks with other parameters
    # (3-master crossbar, 10-bit SRAM); merged by design unit they would add
    # bins that do not exist in the SoC, so they are reported on their own
    return p.name.startswith(('xbar_', 'slaves_'))


def merge_and_report(out):
    all_ucdbs = sorted(p for p in out.rglob('*.ucdb') if p.parent.name in ('uvm', 'legacy', 'core'))
    unit = [str(p) for p in all_ucdbs if is_unit_tb(p)]
    ucdbs = [str(p) for p in all_ucdbs if not is_unit_tb(p)]
    if unit:
        ulst = out / 'ucdb_unit_list.txt'
        ulst.write_text('\n'.join(unit) + '\n')
        umerged = (out / 'unit_tbs.ucdb').as_posix()
        run([tool('vcover'), 'merge', '-out', umerged, '-inputs', str(ulst)], out)
        _, rep = run([tool('vcover'), 'report', '-byinstance', '-code', 'bcesft', umerged], out)
        (out / 'coverage_unit_tbs.txt').write_text(rep)
    merged = (out / 'merged.ucdb').as_posix()
    lst = out / 'ucdb_list.txt'
    lst.write_text('\n'.join(ucdbs) + '\n')
    code, log = run([tool('vcover'), 'merge', '-out', merged, '-inputs', str(lst)], out)
    (out / 'merge.log').write_text(log)
    final = (out / 'final.ucdb').as_posix()
    excl = (DV / 'cov' / 'exclusions.do').as_posix()
    do = f'do {excl}; coverage save {final}; quit -f' if Path(excl).exists() else f'coverage save {final}; quit -f'
    code, log = run([tool('vsim'), '-c', '-viewcov', merged, '-do', do], out)
    (out / 'exclude.log').write_text(log)
    reports = {}
    for name, args in [('bydu', ['-bydu', '-code', 'bcesft']),
                       ('bydu_details', ['-bydu', '-code', 'bcesft', '-details', '-zeros']),
                       ('totals', ['-totals']),
                       ('cvg', ['-cvg', '-details', '-zeros']),
                       ('cvg_all', ['-cvg', '-details']),
                       ('assert', ['-assert']),
                       ('excluded', ['-bydu', '-code', 'bcesft', '-showexcluded', '-details'])]:
        _, rep = run([tool('vcover'), 'report', *args, final], out)
        (out / f'coverage_{name}.txt').write_text(rep)
        reports[name] = rep
    return reports


def parse_totals(reports):
    res = {}
    m = re.search(r'Total Coverage By Design Unit \(filtered view\): ([\d.]+)%', reports['bydu'])
    res['total_by_design_unit'] = float(m.group(1)) if m else None
    m = re.search(r'Total coverage \(filtered view\): ([\d.]+)%', reports['totals'])
    res['total_by_instance'] = float(m.group(1)) if m else None
    groups = re.findall(r'^\s*TYPE /?(\S+)\s+([\d.]+)%', reports['cvg_all'], re.M)
    m = re.search(r'TOTAL COVERGROUP COVERAGE: ([\d.]+)%', reports['cvg_all'])
    res['covergroup_total'] = float(m.group(1)) if m else None
    res['covergroups'] = {g: float(p) for g, p in groups}
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', choices=['uvm', 'legacy', 'core', 'report'])
    ap.add_argument('--scale', type=float, default=1.0, help='fraction of the UVM iterations')
    ap.add_argument('--jobs', type=int, default=4)
    ap.add_argument('--out', type=Path, default=SOC / 'build' / 'dv_cov')
    args = ap.parse_args()
    out = args.out.resolve()            # the tools run with cwd=out
    out.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    summary = dict(started=time.strftime('%Y-%m-%d %H:%M:%S'))
    core_future = None
    with ThreadPoolExecutor(max_workers=1) as bg:
        if args.only in (None, 'core'):
            core_future = bg.submit(run_core, out / 'core')
        if args.only in (None, 'uvm'):
            compile_uvm(out / 'uvm')
            summary['uvm'] = run_uvm(out / 'uvm', args.scale, args.jobs)
        if args.only in (None, 'legacy'):
            compile_legacy(out / 'legacy')
            summary['legacy'] = run_legacy(out / 'legacy', args.jobs)
        if core_future:
            summary['core'] = core_future.result()
            print(('PASS' if summary['core']['passed'] else 'FAIL') +
                  f'  rv32i_core_regression ({summary["core"]["simulations"]} simulations)', flush=True)
    reports = merge_and_report(out)
    summary['coverage'] = parse_totals(reports)
    summary['elapsed_seconds'] = round(time.time() - t0, 1)
    prev = out / 'summary.json'
    if prev.exists() and args.only:
        old = json.loads(prev.read_text())
        old.update({k: v for k, v in summary.items()})
        summary = old
    prev.write_text(json.dumps(summary, indent=2) + '\n')
    print(json.dumps(summary['coverage'], indent=2))
    failed = [r for k in ('uvm', 'legacy') for r in summary.get(k, []) if not r['passed']]
    if summary.get('core') and not summary['core']['passed']:
        failed.append(summary['core'])
    print(f'{len(failed)} failing runs; reports in {out}')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
