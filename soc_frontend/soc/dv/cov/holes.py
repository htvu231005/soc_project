"""List what is still uncovered in a coverage_bydu_details.txt report:
statements/branches/conditions marked ***0***, FSM transitions and toggle
nodes below 100 %, grouped per design unit (bit ranges collapsed).

    python soc/dv/cov/holes.py soc/build/dv_cov/coverage_bydu_details.txt
"""
import re
import sys
from collections import defaultdict


def main(path):
    du = None
    code = defaultdict(list)
    toggles = defaultdict(lambda: defaultdict(list))
    in_toggle = False
    in_trans = False
    in_stmt = False
    for line in open(path, errors='replace'):
        m = re.match(r'=== Design Unit: work\.(\w+)', line)
        if m:
            du, in_toggle, in_trans, in_stmt = m.group(1), False, False, False
            continue
        if 'Toggle Coverage for' in line:
            in_toggle = True
            continue
        if re.match(r'\w.* Coverage for', line.strip()) and 'Toggle' not in line:
            in_toggle = False
        if 'Statement Coverage for' in line:
            in_stmt = True
            continue
        if in_stmt and re.match(r'\s*(Branch|Condition|Expression|FSM|Toggle) Coverage', line):
            in_stmt = False
        if in_stmt:
            # with -zeros every statement listed is a miss (no count column)
            t = re.match(r'\s+(\d+)\s+\d+\s{2,}(\S.*)$', line)
            if t:
                code[du].append(f'stmt line {t.group(1)}: {t.group(2).strip()}')
        if 'Uncovered Transitions' in line:
            in_trans = True
            continue
        if in_trans:
            t = re.match(r'\s+(\d+)\s+(\d+)\s+(\S+ -> \S+)', line)
            if t:
                code[du].append(f'FSM line {t.group(1)}: {t.group(3)}')
            elif line.strip().startswith('Summary') or 'Transitions' in line:
                in_trans = False
        if '***0***' in line and not in_toggle:
            code[du].append(' '.join(line.split()))
        if in_toggle:
            t = re.match(r'\s+(\w+)(?:\[(\d+)\])?\s+(\d+)\s+(\d+)\s+([\d.]+)\s*$', line)
            if t and float(t.group(5)) < 100:
                toggles[du][t.group(1)].append(int(t.group(2)) if t.group(2) else -1)
    for d in sorted(set(code) | set(toggles)):
        print(f'== {d}')
        for c in code[d]:
            print('   code  ', c[:150])
        for sig, bits in sorted(toggles[d].items()):
            bits = sorted(bits)
            if bits == [-1]:
                print(f'   toggle {sig}')
                continue
            ranges, start, prev = [], bits[0], bits[0]
            for b in bits[1:] + [None]:
                if b is not None and b == prev + 1:
                    prev = b
                    continue
                ranges.append(f'{start}' if start == prev else f'{start}:{prev}')
                if b is not None:
                    start = prev = b
            print(f'   toggle {sig}[{",".join(ranges)}]')


if __name__ == '__main__':
    main(sys.argv[1])
