"""Source-policy checks only; NOT a substitute for synthesis or formal proof."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
for path in sorted((root / 'rtl').glob('*.v')):
    code = re.sub(r'/\*.*?\*/|//[^\n]*', '', path.read_text(), flags=re.S)
    for forbidden in (r'\binitial\b', r'\balways_ff\b', r'\balways_comb\b', r'\blogic\b',
                      r'\btypedef\b', r'\binterface\b', r'\bassert\b', r'\$readmem', r'#\s*\d'):
        assert not re.search(forbidden, code), f'{path.name}: forbidden construct {forbidden}'
    for event in re.findall(r'always\s*@\s*\(([^)]*)\)', code):
        if 'edge' in event:
            assert event.strip() == 'posedge clk', f'{path.name}: unexpected clock/reset event {event}'
    print(f'PASS source policy: {path.name}')
