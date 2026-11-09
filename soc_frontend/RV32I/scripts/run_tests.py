"""Run real RTL simulation and compare every retirement/transaction to an ISA model.

No external Python packages or RISC-V compiler are required.
Uses an ASCII temporary directory for old Windows ModelSim installations.
"""
import argparse
from contextlib import contextmanager
from collections import Counter
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import uuid

from programs import cases
from reference import execute

ROOT = Path(__file__).resolve().parents[1]


@contextmanager
def simulation_directory():
    # Python 3.13's Windows mkdir(mode=0700), used by TemporaryDirectory,
    # drops inherited ACLs needed by restricted execution tokens. Inherit ACLs.
    parent = Path(tempfile.gettempdir()).resolve()
    directory = parent / ('rv32i_work_' + uuid.uuid4().hex)
    directory.mkdir()
    try:
        yield directory
    finally:
        target = directory.resolve()
        if target.parent != parent or not target.name.startswith('rv32i_work_'):
            raise RuntimeError('Refusing cleanup outside the simulation temp directory')
        shutil.rmtree(target)


def run(cmd, cwd):
    proc = subprocess.run([str(x) for x in cmd], cwd=cwd, capture_output=True, text=True,
                          errors='replace', timeout=120)
    if proc.returncode or '** Error' in proc.stdout or '** Fatal' in proc.stdout:
        raise RuntimeError(' '.join(map(str, cmd)) + '\n' + proc.stdout + proc.stderr)
    return proc.stdout + proc.stderr


def check_trace(path, expected):
    retired, transactions, traps, regs, memory, counts = [], [], [], {}, {}, []
    lines = path.read_text().splitlines()
    if not lines or lines[-1] != 'PASS':
        raise AssertionError('simulation did not pass: ' + '\n'.join(lines[-8:]))
    for line in lines:
        parts = line.split()
        if parts[0] in ('R', 'D', 'T'):
            values = tuple(int(x, 16) for x in parts[1:])
            {'R': retired, 'D': transactions, 'T': traps}[parts[0]].append(values)
        elif parts[0] in ('G', 'M'):
            target = regs if parts[0] == 'G' else memory
            target[int(parts[1], 16)] = int(parts[2], 16)
        elif parts[0] == 'C': counts = [int(x) for x in parts[1:]]
    for label, got, want in [('retirement', retired, expected['retired']),
                             ('memory transaction', transactions, expected['transactions']),
                             ('trap', traps, [expected['trap']])]:
        if got != want:
            index = next((i for i in range(min(len(got), len(want))) if got[i] != want[i]), min(len(got), len(want)))
            raise AssertionError(f'{label} mismatch #{index}: got {got[index:index+1]}, expected {want[index:index+1]}; lengths {len(got)}/{len(want)}')
    assert regs == dict(enumerate(expected['regs'][1:], 1)), 'final register file mismatch'
    assert memory == dict(enumerate(expected['ram'])), 'final byte memory mismatch'
    return counts


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--sim', choices=['auto', 'modelsim', 'iverilog'], default='auto')
    parser.add_argument('--modelsim-bin', default=os.environ.get('MODELSIM_BIN', r'D:\intelFPGA-ModelSim\modelsim_ase\win32aloem'))
    parser.add_argument('--case', help='case name substring')
    parser.add_argument('--modes', default='0,1,2,3')
    parser.add_argument('--seeds', default='1', help='comma-separated memory timing seeds')
    parser.add_argument('--output', default='build/regression')
    parser.add_argument('--cover-dir', help='ModelSim/Questa only: collect code coverage of rtl/, one UCDB per run')
    parser.add_argument('--extra-sv', default='', help='comma-separated SystemVerilog files to compile (e.g. coverage binds)')
    parser.add_argument('--extra-top', default='', help='comma-separated extra top modules for vsim (e.g. a bind wrapper)')
    args = parser.parse_args()
    sim = args.sim
    if sim == 'auto': sim = 'iverilog' if shutil.which('iverilog') else 'modelsim'
    simdir = Path(args.modelsim_bin)
    if sim == 'modelsim' and not (simdir / 'vsim.exe').exists():
        found = shutil.which('vsim')
        if not found: raise SystemExit('Install ModelSim/Questa or Icarus Verilog, or set MODELSIM_BIN.')
        simdir = Path(found).parent
    output = ROOT / args.output
    output.mkdir(parents=True, exist_ok=True)
    selected = [c for c in cases() if not args.case or args.case in c[0]]
    if not selected: raise SystemExit('No matching test cases')
    report, isa_coverage, pipeline_coverage = [], Counter(), Counter()
    cov_names = ['cycles', 'ex_mem_forward', 'mem_wb_forward', 'load_hazard', 'redirect',
                 'imem_backpressure', 'dmem_backpressure', 'killed_response', 'held_operand_capture', 'pipeline_full']
    start = time.time()
    with simulation_directory() as temp:
        work = Path(temp)
        shutil.copytree(ROOT / 'rtl', work / 'rtl')
        shutil.copytree(ROOT / 'tb', work / 'tb')
        sources = [line for line in (ROOT / 'rtl' / 'files.f').read_text().splitlines() if line]
        if sim == 'modelsim':
            log = run([simdir / 'vlib.exe', 'work'], work)
            cover = ['+cover=bcesft'] if args.cover_dir else []
            rtl_src = sources
            if args.cover_dir:
                # compile the original files by absolute path, so the UCDB names the
                # same sources as the SoC runs and merging maps them to one design unit
                rtl_src = [(ROOT / s).resolve().as_posix() for s in sources]
            log += run([simdir / 'vlog.exe', '-work', 'work', '+incdir+rtl', *cover, *rtl_src], work)
            log += run([simdir / 'vlog.exe', '-work', 'work', '+incdir+rtl', 'tb/tb_core.v', 'tb/tb_reset.v'], work)
            extra = [x for x in args.extra_sv.split(',') if x]
            xtops = [f'work.{x}' for x in args.extra_top.split(',') if x]
            if extra:
                log += run([simdir / 'vlog.exe', '-sv', '-work', 'work', *extra], work)
            (output / 'compile.log').write_text(log)
        for name, words, options in selected:
            expected = execute(words, **options)
            isa_coverage.update(expected['coverage'])
            padded = words + [0x13] * (4096 - len(words))
            (work / 'program.hex').write_text(''.join(f'{x:08x}\n' for x in padded))
            if sim == 'iverilog':
                log = run(['iverilog', '-g2001', '-Wall', '-Irtl', '-s', 'tb_core',
                           f'-Ptb_core.RESET_VECTOR={options.get("reset", 0)}', '-o', 'sim.vvp', *sources, 'tb/tb_core.v'], work)
                (output / 'compile.log').write_text(log)
            for mode in map(int, args.modes.split(',')):
                for seed in map(int, args.seeds.split(',')):
                    label = f'{name}_m{mode}_s{seed}'
                    plus = [f'+MODE={mode}', f'+SEED={seed}', f'+IFAULT={options.get("ifault", 0xffffffff):08x}',
                            f'+DFAULT={options.get("dfault", 0xffffffff):08x}']
                    if sim == 'modelsim':
                        do = 'run -all; quit -f'
                        cov = []
                        if args.cover_dir:
                            ucdb = (Path(args.cover_dir).resolve() / f'core_{label}.ucdb').as_posix()
                            do = f'coverage save -onexit {ucdb}; ' + do
                            cov = ['-coverage']
                        cmd = [simdir / 'vsim.exe', '-c', *cov, '-onfinish', 'exit', *xtops, 'work.tb_core',
                               f'-gRESET_VECTOR={options.get("reset", 0)}', *plus, '-do', do]
                    else: cmd = ['vvp', 'sim.vvp', *plus]
                    trace = work / 'trace.log'
                    if trace.exists(): trace.unlink()
                    try:
                        log = run(cmd, work)
                        (output / f'{label}.log').write_text(log)
                        if not trace.exists(): raise AssertionError('simulator produced no trace')
                        shutil.copy2(trace, output / f'{label}.trace')
                        counts = check_trace(trace, expected)
                    except Exception:
                        if trace.exists(): shutil.copy2(trace, output / f'{label}.trace')
                        (output / f'{name}.hex').write_text((work / 'program.hex').read_text())
                        print(f'FAIL {label}', flush=True)
                        raise
                    pipeline_coverage.update(dict(zip(cov_names, counts)))
                    report.append(dict(case=name, mode=mode, seed=seed, cycles=counts[0],
                                       retired=len(expected['retired']), transactions=len(expected['transactions'])))
                    print(f'PASS {label}: {len(expected["retired"])} retired, {counts[0]} cycles', flush=True)
        if sim == 'modelsim':
            do, cov = 'run -all; quit -f', []
            if args.cover_dir:
                do = f'coverage save -onexit {(Path(args.cover_dir).resolve() / "core_reset.ucdb").as_posix()}; ' + do
                cov = ['-coverage']
            cmd = [simdir / 'vsim.exe', '-c', *cov, '-onfinish', 'exit', *xtops, 'work.tb_reset', '-do', do]
        else:
            run(['iverilog', '-g2001', '-Wall', '-Irtl', '-s', 'tb_reset', '-o', 'reset.vvp', *sources, 'tb/tb_reset.v'], work)
            cmd = ['vvp', 'reset.vvp']
        log = run(cmd, work)
        (output / 'reset.log').write_text(log)
        if 'FAIL' in log or 'PASS reset:' not in log: raise AssertionError(log)
        print('PASS reset: five interruption/restart scenarios', flush=True)
    summary = dict(simulator=sim, tests=len(report), reset_suite='PASS', elapsed_seconds=round(time.time()-start, 2),
                   isa_coverage=dict(sorted(isa_coverage.items())), pipeline_coverage=dict(pipeline_coverage), runs=report)
    (output / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
    print(f'PASS {len(report)} simulations in {summary["elapsed_seconds"]}s')
    print('Pipeline coverage:', dict(pipeline_coverage))


if __name__ == '__main__': main()
