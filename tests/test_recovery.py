"""Run the linked recovery hook and its caller on synthetic frame timings."""

from itertools import product
import os
from pathlib import Path
from struct import unpack_from
import unittest


BUILD = Path(__file__).resolve().parents[1] / os.environ.get("BUILD_DIR", "build")
BASE, STACK, MASK = 0x09FF0000, 0x09E80000, 0xFFFFFFFF
CALLER, ENTRY = BASE + 0x4548, BASE + 0x2C80
KEEP, RESUME = BASE + 0x4770, BASE + 0x456C
LIGHT, RECOVERY = BASE + 0x2EFC, BASE + 0x2D64


def run_hook(image, mem, now):
    """Execute only the integer MIPS subset used here, including delay slots."""
    regs = [0] + [0xAA000000 + i for i in range(1, 32)]
    regs[3], regs[29] = now, STACK
    saved = regs[4:]
    pc, pending, entered = CALLER, None, False
    for _ in range(64):
        if pc in (KEEP, RESUME) and pending is None:
            if not entered or regs[2] != BASE or regs[4:] != saved:
                raise AssertionError("Hook skipped or live registers clobbered")
            return pc, mem[LIGHT], mem[RECOVERY]
        if not (CALLER <= pc < RESUME or ENTRY <= pc < RECOVERY):
            raise AssertionError(f"Unexpected PC {pc:#x}")
        entered |= pc == ENTRY
        word, = unpack_from("<I", image, pc - BASE)
        op, fn = word >> 26, word & 63
        s, t, d = (word >> 21) & 31, (word >> 16) & 31, (word >> 11) & 31
        imm = word & 0xFFFF
        offset = imm if imm < 0x8000 else imm - 0x10000
        addr = (regs[s] + offset) & MASK
        next_pc, pending = pc + 4 if pending is None else pending, None
        if op == 0 and fn == 0x23:  # subu
            regs[d] = (regs[s] - regs[t]) & MASK
        elif op == 0 and fn == 0x25:  # or
            regs[d] = regs[s] | regs[t]
        elif op == 0 and fn == 0x2B:  # sltu
            regs[d] = int(regs[s] < regs[t])
        elif op == 2:  # j
            pending = ((pc + 4) & 0xF0000000) | ((word & 0x03FFFFFF) << 2)
        elif op in (4, 5):  # beq, bne
            if (regs[s] == regs[t]) == (op == 4):
                pending = pc + 4 + 4 * offset
        elif op == 9:  # addiu
            regs[t] = addr
        elif op == 11:  # sltiu
            regs[t] = int(regs[s] < (offset & MASK))
        elif op == 13:  # ori
            regs[t] = regs[s] | imm
        elif op == 15:  # lui
            regs[t] = imm << 16
        elif op == 35:  # lw
            regs[t] = mem[addr]
        elif op == 43:  # sw
            if addr not in (STACK - 16, LIGHT, RECOVERY):
                raise AssertionError(f"Unexpected store at {addr:#x}")
            mem[addr] = regs[t]
        else:
            raise AssertionError(f"Unexpected instruction {word:#x} at {pc:#x}")
        regs[0], pc = 0, next_pc
    raise AssertionError("Recovery did not return")


def expected(light, armed, total, build, expired):
    if expired:
        return RESUME, 0, 0
    if not (1000 <= total <= 65000 and 0 <= build <= total):
        return KEEP, 0, 0
    light = light + 1 if total <= 15000 else 0
    if total >= 17000:
        armed = 1
    elif armed:
        armed = armed + 1 if total <= 16500 else 1
    if light >= 3 or armed >= 5:
        return RESUME, 0, 0
    return KEEP, light, armed


class Recovery(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.image = (BUILD / "arena.bin").read_bytes()
        if len(cls.image) != 0xF000:
            raise AssertionError("Expected the complete 60 KiB arena")

    def check_frame(self, light, armed, total, build, elapsed, timeout):
        start = 0xFFFFFE00  # Force both 32-bit clocks to wrap.
        mem = {
            LIGHT: light, RECOVERY: armed,
            BASE + 0x2014: start,
            BASE + 0x2000: (start + build) & MASK,
            BASE + 0x2004: (start + total) & MASK,
            BASE + 0x3AD8: start, BASE + 0x3ADC: timeout,
        }
        result = run_hook(self.image, mem, (start + elapsed) & MASK)
        self.assertEqual(result, expected(light, armed, total, build, elapsed >= timeout))
        return result

    def test_boundaries(self):
        costs = (0, 999, 1000, 14999, 15000, 15001, 16500, 16501,
                 16999, 17000, 65000, 65001, MASK)
        cases = [(cost, cost // 2, 499999, 500000) for cost in costs]
        cases.extend((15000, n, 300000, 500000) for n in (-1, 0, 15000, 15001))
        cases.extend((0, 0, timeout + d, timeout)
                     for timeout in (500000, 1000000) for d in (-1, 0, 1))
        for light, armed, timings in product(range(3), range(5), cases):
            with self.subTest(light=light, armed=armed, timings=timings):
                self.check_frame(light, armed, *timings)

    def test_consecutive_frames(self):
        for costs in ([15000] * 3, [15000, 15000, 15001] + [1000] * 3,
                      [16999] + [16500] * 4 + [17000] + [16500] * 4,
                      [17000] + [16500] * 3 + [16501] + [16500] * 4,
                      [65000, 14000, 14000, 65001, 14500, 14500, 14500]):
            light = armed = 0
            for i, cost in enumerate(costs, 1):
                exit_pc, light, armed = self.check_frame(
                    light, armed, cost, cost // 2, i * 33000, 500000)
                self.assertEqual(exit_pc, RESUME if i == len(costs) else KEEP)
