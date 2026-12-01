"""
Clean RV32I Assembler for EE/CE 321L/371L Course Project.
Supports base ISA + LUI, BLT, ANDI + standard pseudo-instructions (li, mv, j, ret, nop, beqz, bnez).
Outputs 32-bit hex words (one per line) compatible with Verilog $readmemh.
"""
import re
import sys

REGS = {
    'zero': 0, 'ra': 1, 'sp': 2, 'gp': 3, 'tp': 4,
    't0': 5, 't1': 6, 't2': 7,
    's0': 8, 'fp': 8, 's1': 9,
    'a0': 10, 'a1': 11, 'a2': 12, 'a3': 13, 'a4': 14, 'a5': 15, 'a6': 16, 'a7': 17,
    's2': 18, 's3': 19, 's4': 20, 's5': 21, 's6': 22, 's7': 23,
    's8': 24, 's9': 25, 's10': 26, 's11': 27,
    't3': 28, 't4': 29, 't5': 30, 't6': 31,
}
for i in range(32):
    REGS[f'x{i}'] = i


def reg(name):
    name = name.strip()
    if name not in REGS:
        raise ValueError(f"Unknown register: {name}")
    return REGS[name]


def imm_val(s):
    return int(s.strip(), 0)


def check_signed(v, bits, ctx=""):
    lo, hi = -(1 << (bits - 1)), (1 << (bits - 1)) - 1
    if not (lo <= v <= hi):
        raise ValueError(f"Immediate {v} out of {bits}-bit signed range [{lo}, {hi}] ({ctx})")
    return v & ((1 << bits) - 1)


def enc_r(funct7, rs2, rs1, funct3, rd, opcode=0x33):
    return (funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def enc_i(imm, rs1, funct3, rd, opcode):
    imm12 = check_signed(imm, 12, "I-type")
    return (imm12 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def enc_s(imm, rs2, rs1, funct3, opcode=0x23):
    imm12 = check_signed(imm, 12, "S-type")
    return (((imm12 >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | ((imm12 & 0x1F) << 7) | opcode


def enc_b(offset, rs2, rs1, funct3, opcode=0x63):
    if offset % 2 != 0:
        raise ValueError(f"Branch offset must be even: {offset}")
    imm13 = check_signed(offset, 13, "B-type")
    b12   = (imm13 >> 12) & 1
    b10_5 = (imm13 >> 5)  & 0x3F
    b4_1  = (imm13 >> 1)  & 0xF
    b11   = (imm13 >> 11) & 1
    return (b12 << 31) | (b10_5 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (b4_1 << 8) | (b11 << 7) | opcode


def enc_u(imm20, rd, opcode=0x37):
    return ((imm20 & 0xFFFFF) << 12) | (rd << 7) | opcode


def enc_j(offset, rd, opcode=0x6F):
    if offset % 2 != 0:
        raise ValueError(f"Jump offset must be even: {offset}")
    imm21  = check_signed(offset, 21, "J-type")
    b20    = (imm21 >> 20) & 1
    b10_1  = (imm21 >> 1)  & 0x3FF
    b11    = (imm21 >> 11) & 1
    b19_12 = (imm21 >> 12) & 0xFF
    return (b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | (rd << 7) | opcode


def parse_mem_op(op):
    m = re.match(r'^(-?(?:0x[0-9a-fA-F]+|\d+))\(([^)]+)\)$', op.strip())
    if not m:
        raise ValueError(f"Invalid memory operand: {op}")
    return int(m.group(1), 0), reg(m.group(2))


def expand_pseudo(op, args):
    op = op.lower()
    if op == 'nop':
        return [('addi', ['x0', 'x0', '0'])]
    if op == 'mv':
        return [('addi', [args[0], args[1], '0'])]
    if op == 'ret':
        return [('jalr', ['x0', 'ra', '0'])]
    if op == 'j':
        return [('jal', ['x0', args[0]])]
    if op == 'beqz':
        return [('beq', [args[0], 'x0', args[1]])]
    if op == 'bnez':
        return [('bne', [args[0], 'x0', args[1]])]
    if op == 'li':
        v = imm_val(args[1])
        if -2048 <= v <= 2047:
            return [('addi', [args[0], 'x0', str(v)])]
        # Split into LUI + ADDI
        lo = v & 0xFFF
        if lo >= 0x800:
            lo -= 0x1000
        hi = ((v - lo) >> 12) & 0xFFFFF
        res = [('lui', [args[0], hex(hi)])]
        if lo != 0:
            res.append(('addi', [args[0], args[0], str(lo)]))
        return res
    return [(op, args)]


def assemble(src_path, out_mem_path, out_lst_path=None):
    with open(src_path, 'r', encoding='utf-8') as f:
        raw_lines = f.readlines()

    labels = {}
    instructions = []  # (pc, op, args, orig_line)
    pc = 0

    for line_no, raw in enumerate(raw_lines, 1):
        line = re.sub(r'(#|//).*$', '', raw).strip()
        if not line or line.startswith('.'):
            continue
        while ':' in line:
            lbl, rest = line.split(':', 1)
            labels[lbl.strip()] = pc
            line = rest.strip()
        if not line:
            continue
        parts = re.split(r'[\s,]+', line)
        op, args = parts[0].lower(), [p for p in parts[1:] if p]
        for eop, eargs in expand_pseudo(op, args):
            instructions.append((pc, eop, eargs, line))
            pc += 4

    words = []
    listing = []
    R_TABLE = {
        'add': (0x00, 0x0), 'sub': (0x20, 0x0), 'sll': (0x00, 0x1),
        'xor': (0x00, 0x4), 'srl': (0x00, 0x5), 'or':  (0x00, 0x6),
        'and': (0x00, 0x7),
    }
    I_ALU = {
        'addi': 0x0, 'andi': 0x7,
    }
    B_TABLE = {
        'beq': 0x0, 'bne': 0x1, 'blt': 0x4, 'bge': 0x5,
    }

    for pc, op, args, orig in instructions:
        if op in R_TABLE:
            f7, f3 = R_TABLE[op]
            w = enc_r(f7, reg(args[2]), reg(args[1]), f3, reg(args[0]))
        elif op in I_ALU:
            w = enc_i(imm_val(args[2]), reg(args[1]), I_ALU[op], reg(args[0]), 0x13)
        elif op == 'lw':
            off, rs1 = parse_mem_op(args[1])
            w = enc_i(off, rs1, 0x2, reg(args[0]), 0x03)
        elif op == 'sw':
            off, rs1 = parse_mem_op(args[1])
            w = enc_s(off, reg(args[0]), rs1, 0x2)
        elif op in B_TABLE:
            target = labels[args[2]] if args[2] in labels else pc + imm_val(args[2])
            w = enc_b(target - pc, reg(args[1]), reg(args[0]), B_TABLE[op])
        elif op == 'jal':
            if len(args) == 1:
                rd, tgt_s = 1, args[0]
            else:
                rd, tgt_s = reg(args[0]), args[1]
            target = labels[tgt_s] if tgt_s in labels else pc + imm_val(tgt_s)
            w = enc_j(target - pc, rd)
        elif op == 'jalr':
            if len(args) == 2 and '(' in args[1]:
                off, rs1 = parse_mem_op(args[1])
                rd = reg(args[0])
            else:
                rd, rs1, off = reg(args[0]), reg(args[1]), imm_val(args[2])
            w = enc_i(off, rs1, 0x0, rd, 0x67)
        elif op == 'lui':
            w = enc_u(imm_val(args[1]), reg(args[0]))
        else:
            raise ValueError(f"Unsupported instruction '{op}' at PC 0x{pc:02x}: {orig}")

        words.append(f"{w:08x}")
        listing.append(f"0x{pc:03x}: {w:08x}   {op} {', '.join(args)}")

    with open(out_mem_path, 'w', encoding='utf-8') as f:
        for w in words:
            f.write(w + '\n')

    if out_lst_path:
        with open(out_lst_path, 'w', encoding='utf-8') as f:
            f.write('\n'.join(listing) + '\n')

    print(f"Assembled {len(words)} instructions ({len(words)*4} bytes) -> {out_mem_path}")


if __name__ == '__main__':
    if len(sys.argv) < 3:
        print("Usage: python assemble.py <input.s> <output.mem> [output.lst]")
        sys.exit(1)
    assemble(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
