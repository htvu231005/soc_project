"""Build SoC test firmware into <out>/<test>.elf, .hex ($readmemh words) and .dis.

    python soc/sw/build.py                 # all tests into soc/build/sw
    python soc/sw/build.py hello uart_test

Needs a RISC-V GCC with an rv32i/ilp32 multilib (riscv-none-elf-gcc,
riscv64-unknown-elf-gcc or riscv32-unknown-elf-gcc on PATH).
"""
import argparse
import shutil
import subprocess
from pathlib import Path

SW = Path(__file__).resolve().parent
COMMON = SW / 'common'
TESTS = SW / 'tests'
DEFAULT_OUT = SW.parent / 'build' / 'sw'
CFLAGS = ['-march=rv32i', '-mabi=ilp32', '-O2', '-g', '-ffreestanding', '-nostdlib',
          '-nostartfiles', '-fno-tree-loop-distribute-patterns', '-ffunction-sections',
          '-fdata-sections', '-Wall', '-Wextra', '-I', str(COMMON)]
LDFLAGS = ['-T', str(COMMON / 'link.ld'), '-Wl,--gc-sections', '-lgcc']


def find_prefix():
    for prefix in ('riscv-none-elf-', 'riscv64-unknown-elf-', 'riscv32-unknown-elf-'):
        if shutil.which(prefix + 'gcc'):
            return prefix
    raise SystemExit('RISC-V GCC not found on PATH')


def run(cmd):
    proc = subprocess.run([str(c) for c in cmd], capture_output=True, text=True)
    if proc.returncode:
        raise SystemExit(' '.join(map(str, cmd)) + '\n' + proc.stdout + proc.stderr)
    return proc.stdout


def all_tests():
    return sorted(p.stem for p in TESTS.glob('*.c'))


def build(test, out=DEFAULT_OUT, prefix=None, uart_div=16):
    """Compile one test; return (hex path, image size in bytes)."""
    prefix = prefix or find_prefix()
    out.mkdir(parents=True, exist_ok=True)
    elf, binary = out / f'{test}.elf', out / f'{test}.bin'
    sources = [COMMON / 'crt0.S', COMMON / 'soc_lib.c', TESTS / f'{test}.c']
    run([prefix + 'gcc', *CFLAGS, f'-DSOC_UART_DIV={uart_div}u', *sources, *LDFLAGS, '-o', elf])
    run([prefix + 'objcopy', '-O', 'binary', elf, binary])
    data = binary.read_bytes()
    data += b'\0' * (-len(data) % 4)
    words = (int.from_bytes(data[i:i + 4], 'little') for i in range(0, len(data), 4))
    hex_path = out / f'{test}.hex'
    hex_path.write_text(''.join(f'{w:08x}\n' for w in words))
    (out / f'{test}.dis').write_text(run([prefix + 'objdump', '-d', elf]))
    return hex_path, len(data)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('tests', nargs='*', help='test names (default: all)')
    parser.add_argument('--out', type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    prefix = find_prefix()
    for test in args.tests or all_tests():
        hex_path, size = build(test, args.out, prefix)
        print(f'{test:20s} {size:6d} bytes -> {hex_path}')


if __name__ == '__main__':
    main()
