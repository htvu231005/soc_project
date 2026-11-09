"""Small instruction encoders and deterministic directed/random regressions."""
import random


def I(rd, rs1, imm, f3=0, op=0x13):
    return ((imm & 4095) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def R(rd, rs1, rs2, f3=0, f7=0):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x33


def S(rs2, rs1, imm, f3=2):
    n = imm & 4095
    return ((n >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((n & 31) << 7) | 0x23


def B(rs1, rs2, offset, f3=0):
    n = offset & 8191
    return ((n >> 12) << 31) | (((n >> 5) & 63) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (((n >> 1) & 15) << 8) | (((n >> 11) & 1) << 7) | 0x63


def J(rd, offset):
    n = offset & 0x1fffff
    return ((n >> 20) << 31) | (((n >> 1) & 1023) << 21) | (((n >> 11) & 1) << 20) | (((n >> 12) & 255) << 12) | (rd << 7) | 0x6f


def U(rd, imm, op=0x37):
    return (imm & 0xfffff000) | (rd << 7) | op


def directed():
    p = [I(31, 0, 1024), I(1, 0, 10), I(2, 1, 5), R(3, 2, 1), R(4, 3, 2, 0, 32),
         I(0, 0, 99), I(5, 0, -1), U(6, 0x80000000), U(7, 0x7ffff000),
         I(7, 7, 2047), U(8, 0x12345000, 0x17)]
    for f3, f7 in [(0, 0), (0, 32), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (5, 32), (6, 0), (7, 0)]:
        for a, b in [(5, 6), (6, 5), (0, 0), (7, 1)]:
            p.append(R(9, a, b, f3, f7))
    for f3 in (0, 2, 3, 4, 6, 7):
        for imm in (-2048, -1, 0, 2047):
            p.append(I(10, 6, imm, f3))
    for f3, high in ((1, 0), (5, 0), (5, 0x400)):
        for sh in (0, 1, 31):
            p.append(I(10, 6, high | sh, f3))
    for sh in (0, 31, 32, 63):
        p += [I(11, 0, sh), R(12, 6, 11, 1), R(12, 6, 11, 5), R(12, 6, 11, 5, 32)]
    p += [U(1, 0x80ff7000), I(1, 1, 0x123), S(1, 31, 0), I(2, 31, 0, 2, 3), R(3, 2, 1)]
    for f3 in (0, 4):
        for lane in range(4): p.append(I(4, 31, lane, f3, 3))
    for f3 in (1, 5):
        for lane in (0, 2): p.append(I(4, 31, lane, f3, 3))
    for lane in range(4): p += [I(5, 0, -128 + lane), S(5, 31, 4 + lane, 0)]
    for lane in (0, 2): p += [S(1, 31, 8 + lane, 1), I(5, 31, 8 + lane, 5, 3)]
    p += [I(2, 31, 0, 2, 3), S(2, 31, 12), I(3, 31, 12, 2, 3), B(2, 3, 8), S(0, 31, 0)]
    p += [I(20, 0, 9), S(31, 31, 16), I(21, 31, 16, 2, 3), I(22, 21, 0, 2, 3)]
    # Fill the pipeline behind long loads: forwarding priority and store/branch operands.
    for k in range(8):
        p += [I(15, 0, k), I(14, 31, 0, 2, 3), I(15, 15, 1), R(16, 15, 15),
              S(16, 31, 20), B(15, 16, 8, 1), I(17, 0, 123)]
    p += [I(1, 0, -1), I(2, 0, 1)]
    # Each branch condition has both outcomes, with a wrong-path store.
    for f3 in (0, 1, 4, 5, 6, 7):
        for a, b in ((1, 1), (1, 2), (2, 1)):
            p += [B(a, b, 8, f3), I(18, 18, 1)]
    p += [B(0, 0, 12), S(0, 31, 24), 0xffffffff, B(0, 1, 8, 1), S(0, 31, 24)]
    p += [I(19, 0, 7), I(19, 19, -1), B(19, 0, -4, 1)]
    p += [J(20, 12), S(0, 31, 28), 0xffffffff, I(21, 20, 1)]
    target = (len(p) + 4) * 4
    p += [I(22, 0, target | 1), I(23, 22, 0, 0, 0x67), S(0, 31, 28), 0xffffffff,
          I(24, 23, 0), 0x0ff0000f, 0x833f8f8f, 0x73]
    return p


def randomized(seed, count=700):
    r = random.Random(seed)
    p = [I(31, 0, 1024)] + [U(i, r.getrandbits(32)) for i in range(1, 31)]
    for _ in range(count):
        rd, a, b = r.randrange(31), r.randrange(32), r.randrange(32)
        kind = r.randrange(9)
        if kind < 2:
            f3 = r.randrange(8)
            p.append(R(rd, a, b, f3, 32 if f3 in (0, 5) and r.randrange(2) else 0))
        elif kind < 4:
            f3 = r.choice([0, 2, 3, 4, 6, 7])
            p.append(I(rd, a, r.randrange(-2048, 2048), f3))
        elif kind == 4:
            f3 = r.choice([1, 5])
            p.append(I(rd, a, r.randrange(32) | (0x400 if f3 == 5 and r.randrange(2) else 0), f3))
        elif kind == 5:
            f3 = r.choice([0, 1, 2, 4, 5]); size = 1 << (f3 & 3)
            p.append(I(rd, 31, r.randrange(128) // size * size, f3, 3))
            p.append(R(rd, rd, b))
        elif kind == 6:
            f3 = r.randrange(3); size = 1 << f3
            p.append(S(b, 31, r.randrange(128) // size * size, f3))
        elif kind == 7:
            p += [B(a, b, 8, r.choice([0, 1, 4, 5, 6, 7])), I(rd, a, 1)]
        else:
            p.append(U(rd, r.getrandbits(32), r.choice([0x17, 0x37])))
    return p + [0x73]


def cases():
    result = [('directed', directed(), {})]
    for seed in range(1, 5): result.append((f'random_{seed}', randomized(seed), {}))
    base = [I(31, 0, 1024), I(1, 0, 42)]
    # Faulting instruction followed by stores and writes that must never commit.
    tail = [S(1, 31, 0), I(2, 0, 99), 0x73]
    result += [('ecall', base + [0x73] + tail, {}), ('ebreak', base + [0x100073] + tail, {})]
    illegal = [0xffffffff, 0, R(2, 1, 1, 0, 1), I(2, 1, 0x020, 1),
               I(2, 1, 0x200, 5), I(2, 1, 0, 3, 3), S(1, 31, 0, 3),
               B(1, 1, 8, 2), I(2, 1, 0, 1, 0x67), 0x0000100f,
               0x300110f3, 0x30200073, 0x00200073, R(2, 1, 1, 7, 32)]
    for n, ins in enumerate(illegal): result.append((f'illegal_{n}', base + [ins] + tail, {}))
    for store in (False, True):
        for f3, offset in ((1, 1), (2, 1), (2, 2), (2, 3)):
            ins = S(1, 31, offset, f3) if store else I(2, 31, offset, f3, 3)
            result.append((f'misaligned_{"store" if store else "load"}_{f3}_{offset}', base + [ins] + tail, {}))
    for f3 in (5,):
        result.append(('misaligned_lhu', base + [I(2, 31, 1, f3, 3)] + tail, {}))
    result += [('jal_misaligned', base + [J(2, 2)] + tail, {}),
               ('jalr_misaligned', base + [I(2, 0, 3, 0, 0x67)] + tail, {}),
               ('branch_misaligned_taken', base + [B(1, 1, 2)] + tail, {}),
               ('branch_misaligned_untaken', base + [B(1, 0, 2), 0x73], {}),
               ('load_access_fault', base + [I(2, 31, 0, 2, 3)] + tail, {'dfault': 1024}),
               ('load_byte_access_fault', base + [I(2, 31, 3, 0, 3)] + tail, {'dfault': 1024}),
               ('store_access_fault', base + [S(1, 31, 0)] + tail, {'dfault': 1024}),
               ('ifetch_access_fault', base + [I(2, 0, 1)] + tail, {'ifault': 8}),
               ('wrong_path_ifetch_fault', [J(0, 12), 0xffffffff, 0xffffffff, 0x73], {'ifault': 4}),
               ('older_memory_fault', base + [I(2, 31, 0, 2, 3), J(0, 12)] + tail, {'dfault': 1024}),
               ('reset_vector', [0x13] * 64 + base + [0x73], {'reset': 256}),
               ('reset_misaligned', [0x73], {'reset': 2})]
    result += [
        ('edge_fence_order', base + [S(1, 31, 0), 0x0ff0000f, I(2, 31, 0, 2, 3),
                                     S(2, 31, 4), 0x833f8f8f, I(3, 31, 4, 2, 3), 0x73], {}),
        ('edge_load_x0', base + [I(0, 31, 0, 2, 3), I(2, 0, 5), 0x73], {}),
        ('edge_load_x0_fault', base + [I(0, 31, 0, 2, 3)] + tail, {'dfault': 1024}),
        ('edge_negative_offsets', base + [I(30, 31, 16), S(1, 30, -16), I(2, 30, -16, 2, 3),
                                          I(3, 30, -15, 0, 3), I(4, 30, -14, 1, 3), 0x73], {}),
        ('edge_load_jalr', [I(31, 0, 1024), I(1, 0, 29), S(1, 31, 0), I(2, 31, 0, 2, 3),
                            I(3, 2, 0, 0, 0x67), S(0, 31, 0), 0xffffffff, I(4, 3, 0), 0x73], {}),
        ('edge_back_to_back_branches', base + [B(0, 0, 4), B(1, 0, 4, 1), B(0, 0, 4), 0x73], {}),
        ('edge_forward_priority', base + [I(9, 31, 0, 2, 3), I(1, 1, 1), I(1, 1, 1),
                                          R(2, 1, 1), S(2, 31, 0), 0x73], {}),
    ]
    return result
