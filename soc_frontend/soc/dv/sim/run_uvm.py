#!/usr/bin/env python3
"""Compile/run the SoC UVM scaffold with Questa; invoke from repository root."""
import argparse
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", action="append", default=None,
                    help="UVM test to run; repeat to run several and merge their coverage")
    ap.add_argument("--sim", default="questa", choices=("questa",))
    ap.add_argument("--seed", default="random")
    ap.add_argument("--plusarg", action="append", default=[])
    ap.add_argument("--compile-only", action="store_true")
    args = ap.parse_args()
    for tool in ("vlog", "vsim"):
        if not shutil.which(tool):
            raise SystemExit(f"{tool} is not on PATH; Questa with UVM support is required")
    os.chdir(ROOT)
    work = ROOT / "work"
    if not work.exists():
        if not shutil.which("vlib"):
            raise SystemExit("vlib is not on PATH; Questa is incomplete")
        subprocess.run(["vlib", "work"], check=True)
    subprocess.run(["vlog", "-work", "work", "-sv", "-mfcu", "-f", "soc/dv/sim/files_dut.f",
                    "-f", "soc/dv/sim/files_uvm.f"], check=True)
    if args.compile_only:
        return
    tests = args.test or ["smoke_test"]
    outdir = ROOT / "soc" / "dv" / "sim" / "out"
    outdir.mkdir(parents=True, exist_ok=True)
    ucdbs = []
    for index, test_name in enumerate(tests):
        ucdb = outdir / f"{test_name}_{index}.ucdb"
        ucdbs.append(str(ucdb))
        do_cmd = f"run -all; coverage save -onexit {{{ucdb}}}; quit -f"
        command = ["vsim", "-c", "-coverage", "work.tb_top", f"+UVM_TESTNAME={test_name}",
                   "-sv_seed", str(args.seed), *[f"+{p}" for p in args.plusarg], "-do", do_cmd]
        subprocess.run(command, check=True)
    if len(ucdbs) > 1:
        if not shutil.which("vcover"):
            raise SystemExit("vcover is required to merge coverage from multiple tests")
        subprocess.run(["vcover", "merge", "-out", str(outdir / "coverage_merged.ucdb"), *ucdbs], check=True)

if __name__ == "__main__":
    main()
