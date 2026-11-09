"""Independent sequential RV32I execution model (no pipeline implementation)."""
from collections import Counter

MASK = 0xffffffff


def sx(value, width):
    return (value & ((1 << width) - 1)) - ((value >> (width - 1) & 1) << width)


def execute(words, reset=0, ifault=MASK, dfault=MASK):
    regs = [0] * 32
    ram = bytearray((i * 37 + 11) & 255 for i in range(4096))
    retired, transactions, coverage = [], [], Counter()
    pc = reset
    for _ in range(20000):
        if pc & 3:
            trap = (0, pc, pc)
            break
        if pc == ifault or pc >= 16384:
            trap = (1, pc, pc)
            break
        ins = words[pc // 4] if pc // 4 < len(words) else 0x13
        op, rd, f3 = ins & 127, (ins >> 7) & 31, (ins >> 12) & 7
        rs1, rs2, f7 = (ins >> 15) & 31, (ins >> 20) & 31, ins >> 25
        a, b = regs[rs1], regs[rs2]
        imm = sx(ins >> 20, 12)
        npc, result, write, fault, name = (pc + 4) & MASK, 0, False, None, None
        if op in (0x33, 0x13):
            rhs = b if op == 0x33 else imm & MASK
            names = ['add', 'sll', 'slt', 'sltu', 'xor', 'srl', 'or', 'and']
            name = names[f3]
            legal = True
            if op == 0x33:
                legal = f7 == 0 or (f7 == 32 and f3 in (0, 5))
                if f7 == 32 and f3 == 0:
                    name = 'sub'
            elif f3 in (1, 5):
                legal = f7 == 0 or (f7 == 32 and f3 == 5)
            if f3 == 5 and f7 == 32:
                name = 'sra'
            shamt = rhs & 31
            if name == 'add': result = a + rhs
            elif name == 'sub': result = a - rhs
            elif name == 'sll': result = a << shamt
            elif name == 'slt': result = int(sx(a, 32) < sx(rhs, 32))
            elif name == 'sltu': result = int(a < rhs)
            elif name == 'xor': result = a ^ rhs
            elif name == 'srl': result = a >> shamt
            elif name == 'sra': result = sx(a, 32) >> shamt
            elif name == 'or': result = a | rhs
            elif name == 'and': result = a & rhs
            if op == 0x13: name = 'sltiu' if name == 'sltu' else name + 'i'
            if not legal: name = None
            write = True
        elif op in (0x37, 0x17):
            result = (ins & 0xfffff000) + (pc if op == 0x17 else 0)
            name = 'lui' if op == 0x37 else 'auipc'
            write = True
        elif op in (0x03, 0x23):
            store = op == 0x23
            if store:
                imm = sx(((ins >> 25) << 5) | ((ins >> 7) & 31), 12)
            legal = f3 in ((0, 1, 2) if store else (0, 1, 2, 4, 5))
            if legal:
                name = ({0: 'sb', 1: 'sh', 2: 'sw'} if store else
                        {0: 'lb', 1: 'lh', 2: 'lw', 4: 'lbu', 5: 'lhu'})[f3]
                size = 1 << (f3 & 3)
                addr = (a + imm) & MASK
                if addr % size:
                    fault = (6 if store else 4, pc, addr)
                else:
                    aligned, lane = addr & ~3, addr & 3
                    wdata = (b << (lane * 8)) & MASK if store else 0
                    strb = ((1 << size) - 1) << lane if store else 0
                    transactions.append((aligned, int(store), wdata, strb))
                    if aligned == dfault or aligned >= 4096:
                        fault = (7 if store else 5, pc, addr)
                    elif store:
                        ram[addr:addr+size] = (b & ((1 << (size*8)) - 1)).to_bytes(size, 'little')
                    else:
                        result = int.from_bytes(ram[addr:addr+size], 'little', signed=f3 < 4)
                        write = True
        elif op == 0x63:
            offset = sx(((ins >> 31) << 12) | (((ins >> 7) & 1) << 11) |
                        (((ins >> 25) & 63) << 5) | (((ins >> 8) & 15) << 1), 13)
            conditions = {0: a == b, 1: a != b, 4: sx(a, 32) < sx(b, 32),
                          5: sx(a, 32) >= sx(b, 32), 6: a < b, 7: a >= b}
            if f3 in conditions:
                name = {0: 'beq', 1: 'bne', 4: 'blt', 5: 'bge', 6: 'bltu', 7: 'bgeu'}[f3]
                taken = conditions[f3]
                coverage[name + ('_taken' if taken else '_not_taken')] += 1
                if taken:
                    npc = (pc + offset) & MASK
                    if npc & 3: fault = (0, pc, npc)
        elif op == 0x6f or (op == 0x67 and f3 == 0):
            if op == 0x6f:
                offset = sx(((ins >> 31) << 20) | (((ins >> 12) & 255) << 12) |
                            (((ins >> 20) & 1) << 11) | (((ins >> 21) & 1023) << 1), 21)
                npc, name = (pc + offset) & MASK, 'jal'
            else:
                npc, name = ((a + imm) & MASK) & ~1, 'jalr'
            result, write = pc + 4, True
            if npc & 3: fault = (0, pc, npc)
        elif op == 0x0f and f3 == 0:
            name = 'fence'
        elif ins in (0x73, 0x100073):
            name = 'ecall' if ins == 0x73 else 'ebreak'
            fault = (11 if ins == 0x73 else 3, pc, 0 if ins == 0x73 else pc)
        if name is None:
            fault = (2, pc, ins)
            name = 'illegal'
        coverage[name] += 1
        if fault:
            trap = fault
            break
        write = write and rd != 0
        result &= MASK
        if write: regs[rd] = result
        retired.append((pc, ins, int(write), rd if write else 0, result if write else 0))
        pc = npc
    else:
        raise AssertionError('reference program did not terminate')
    return dict(retired=retired, transactions=transactions, trap=trap,
                regs=regs, ram=ram, coverage=dict(coverage))
