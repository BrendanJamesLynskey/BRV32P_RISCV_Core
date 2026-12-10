#!/usr/bin/env python3
"""Generate keccak_masked_round, one round of first-order masked Keccak-f[1600] in RV32 assembly with Zbkb.

    gen_keccak_masked_asm.py > keccak_masked_round.inc     (the committed file; keccak_masked.inc includes it)
    gen_keccak_masked_asm.py --check                       (exit 1 if the committed file is not what this writes)

The output is a top-level asm block for a C file (so every build of the masked code gets it without a build
step): the constant writes repeat MASK_SEP times (mlkem_masked.inc's SEP_STR), and the block switches Zbkb on for
itself (.option arch, +zbkb) because the masked programs are compiled for rv32imc.

void keccak_masked_round(kmask_t *st, const uint32_t rnd[50], const uint32_t rc[2]): the round of
keccak_masked.inc (its C text is the specification), on the two boolean shares of the bit-interleaved state.
The layout of kmask_t (1024-aligned, so it fills sets 0 to 53 of the 2 KB two-way D-cache once): a zero line at 0,
share A's state at 16, share B's at 224, the work arrays at 432 and 640, another zero line at 848.

The share rules are those of mlkem_masked.inc ("SHARE SEPARATION"; doc/masked_mlkem.md, "Why pipelines break
masking"), applied to this routine:

- theta, rho and pi run on share A alone, then on share B alone. Between the two, and before chi, every register
  the phase used is cleared, MASK_SEP constant writes flush the stage registers, and a load and a store of the zero
  line put zeros through the load and store data paths: no register, stage register or data path goes from a value
  of one share to a value of the other.
- chi: the five words of share A of a half-plane are loaded, then (after a zero load and the constant writes) the
  five of share B. Share A values live only in a0, a1, a3, a4, a5, s9, s11, t2 and share B values only in s2, s3,
  s5, s6, s7, s10, t4, s1, so a register only ever goes from one share-A value to another (or from zero). The secure
  AND is the ISW gadget of mlkem_masked.inc's SECAND, one fresh random word per output word, with the complement
  of b on share A (andn) and the xor with a done on each share after it. The five share-A results are stored, then
  the five share-B results, so the store data path does not go from one share of a lane to the other.
- the read ports follow the instruction's bit fields: an immediate names a register through its low five bits.
  Every immediate in the chi loop is a multiple of 4 below 1024, so it names x0, x4, x8, x12, x16, x20, x24 or
  x28; those hold only public values (the pointers, the random word, the loop end) or zero. No share is ever in
  one of them.
- the routine starts and ends by clearing every register it uses, and keeps the caller's callee-saved registers in
  a static area that only holds public values.
- the D-cache's read port shows the word at whatever address the instruction in MEM computes, a load or not (a
  branch's adder output, a bubble's zero). The first version compared the plane pointer with an end pointer to close
  the loop: the branch's sum of the two pointers addressed the line of work-array A's word 48, and the bubble after it
  address 0, which was the line of work-array B's word 48, so the read port went from one share of that word to the
  other (found by the t-test at that cycle, 13 sigma). The loop now counts down to zero, so the branch and the bubbles
  present small addresses, set 0, and set 0 is kmask_t's own zero line.

MASK_SEP = 0 assembles the same routine without the constant writes (an experiment; the build's MASK_SEP=0 uses
the C round instead).
"""

# Output plane y, lane k: from input lane i, column x's D, rotated by n (as keccak.c's ROUND)
PLANES = [
    [(0, 0, 0, 0), (1, 6, 1, 44), (2, 12, 2, 43), (3, 18, 3, 21), (4, 24, 4, 14)],
    [(0, 3, 3, 28), (1, 9, 4, 20), (2, 10, 0, 3), (3, 16, 1, 45), (4, 22, 2, 61)],
    [(0, 1, 1, 1), (1, 7, 2, 6), (2, 13, 3, 25), (3, 19, 4, 8), (4, 20, 0, 18)],
    [(0, 4, 4, 27), (1, 5, 0, 36), (2, 11, 1, 10), (3, 17, 2, 15), (4, 23, 3, 56)],
    [(0, 2, 2, 62), (1, 8, 3, 55), (2, 14, 4, 39), (3, 15, 0, 41), (4, 21, 1, 2)],
]
PAD, SA, SB, TA, TB, ZERO = 0, 16, 224, 432, 640, 848

ST, P, RNDP, R, DUM, CNT, RCP = "s0", "s4", "a6", "a2", "s8", "t3", "a7"   # public or random, or zero
A = ["a0", "a1", "a3", "a4", "a5"]          # share A of the half-plane's five words
B = ["s2", "s3", "s5", "s6", "s7"]          # share B
ZA, ZB = "t2", "s1"                         # an output word, share A and share B, before it is placed
HOLD_A, HOLD_B = ["s9", "s11"], ["s10", "t4"]   # outputs 0 and 1 (their inputs a0, a1 are still needed)
T0, T1 = "t0", "t1"
SAVED = ["ra", "s0", "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11"]
ALL = ["ra", "t0", "t1", "t2", "s0", "s1", "a0", "a1", "a2", "a3", "a4", "a5", "a6", "a7",
       "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6"]
NAMED = {"x0", "zero", "tp", "s0", "a2", "a6", "s4", "s8", "t3"}            # x0, x4, x8, x12, x16, x20, x24, x28


def sep(reg):
    return [f"SEP {reg}"]


def rol(reg, r):
    r %= 32
    return [] if r == 0 else [f"rori {reg}, {reg}, {32 - r}"]


def flush(keep):
    """clear every register but keep, put zeros through the load and store data paths and the stage registers"""
    out = [f"lw {DUM}, {ZERO}({ST})", f"sw zero, {ZERO + 4}({ST})"]     # (before ST itself may be cleared)
    out += [f"li {r}, 0" for r in ALL if r not in keep] + sep(DUM)
    return out


def linear(s_off, t_off):
    """theta, rho, pi of one share: words at s_off(ST) -> t_off(ST), in output order. Only this share's values
    are ever in a register here."""
    out = []
    regs = [r for r in ALL if r not in (ST, RNDP, RCP)][:24]
    ce, co, de, do, tmp = regs[0:5], regs[5:10], regs[10:15], regs[15:20], regs[20:24]
    for half, acc in ((0, ce), (1, co)):
        for x in range(5):
            w0 = 2 * x + half
            out.append(f"lw {acc[x]}, {s_off + 4 * w0}({ST})")
            for j in range(4):
                out.append(f"lw {tmp[j]}, {s_off + 4 * (w0 + 10 * (j + 1))}({ST})")
            for j in range(4):
                out.append(f"xor {acc[x]}, {acc[x]}, {tmp[j]}")
    for x in range(5):
        out += [f"mv {de[x]}, {co[(x + 1) % 5]}"] + rol(de[x], 1) + [f"xor {de[x]}, {de[x]}, {ce[(x + 4) % 5]}",
                                                                      f"xor {do[x]}, {co[(x + 4) % 5]}, {ce[(x + 1) % 5]}"]
    # 50 output words, two at a time through the four temporaries (each load a few instructions before its use)
    words = []
    for y in range(5):
        for k, i, x, n in PLANES[y]:
            for h in range(2):
                if h == 0:
                    src, d, r = (2 * i + 1, do[x], (n >> 1) + 1) if n & 1 else (2 * i, de[x], n >> 1)
                else:
                    src, d, r = (2 * i, de[x], n >> 1) if n & 1 else (2 * i + 1, do[x], n >> 1)
                words.append((2 * (5 * y + k) + h, src, d, r))
    for j in range(0, 50, 2):
        pair = words[j:j + 2]
        regs2 = tmp[(j // 2) % 2 * 2:(j // 2) % 2 * 2 + 2]
        for (dst, src, d, r), t in zip(pair, regs2):
            out.append(f"lw {t}, {s_off + 4 * src}({ST})")
        for (dst, src, d, r), t in zip(pair, regs2):
            out += [f"xor {t}, {t}, {d}"] + rol(t, r) + [f"sw {t}, {t_off + 4 * dst}({ST})"]
    return out


def chi_half(h):
    """chi on half h (0 even words, 1 odd) of the plane P points at (P = st + 40 y); r from RNDP."""
    out = []
    for k in range(5):
        out.append(f"lw {A[k]}, {TA + 4 * h + 8 * k}({P})")
    out += [f"lw {DUM}, {ZERO}({ST})"] + sep(DUM)
    for k in range(5):
        out.append(f"lw {B[k]}, {TB + 4 * h + 8 * k}({P})")
    out += [f"lw {DUM}, {ZERO}({ST})"] + sep(DUM)
    outs_a, outs_b = [], []
    for k in range(5):
        a, b, c = k, (k + 1) % 5, (k + 2) % 5
        za, zb = (HOLD_A[k], HOLD_B[k]) if k < 2 else (ZA, ZB)
        out.append(f"lw {R}, {20 * h + 4 * k}({RNDP})")
        out += sep(T0) + [f"andn {T0}, {B[c]}, {A[b]}", f"xor {T0}, {T0}, {R}"]
        out += sep(T1) + [f"and {T1}, {B[b]}, {A[c]}", f"xor {T0}, {T0}, {T1}"]
        out += sep(za) + [f"andn {za}, {A[c]}, {A[b]}", f"xor {za}, {za}, {T0}", f"xor {za}, {za}, {A[a]}"]
        out += sep(zb) + [f"and {zb}, {B[b]}, {B[c]}", f"xor {zb}, {zb}, {R}", f"xor {zb}, {zb}, {B[a]}"]
        out += sep(T1) + sep(T0)
        if k >= 2:                                   # a_k is no longer needed: the result takes its registers
            out += sep(A[k]) + [f"mv {A[k]}, {ZA}"] + sep(B[k]) + [f"mv {B[k]}, {ZB}"] + sep(ZA) + sep(ZB)
            outs_a.append(A[k]); outs_b.append(B[k])
        else:
            outs_a.append(za); outs_b.append(zb)
    for k in range(5):
        out.append(f"sw {outs_a[k]}, {SA + 4 * h + 8 * k}({P})")
    out += [f"sw zero, {ZERO + 4}({ST})"] + sep(DUM)
    for k in range(5):
        out.append(f"sw {outs_b[k]}, {SB + 4 * h + 8 * k}({P})")
    out += [f"sw zero, {ZERO + 4}({ST})"] + sep(DUM)
    return out


def check_chi(lines):
    """no share register is named by an immediate in the chi loop (the read-port rule)"""
    import re
    shares = set(A + B + HOLD_A + HOLD_B + [ZA, ZB, T0, T1])
    num = {"zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4, "t0": 5, "t1": 6, "t2": 7, "s0": 8, "s1": 9}
    num.update({f"a{i}": 10 + i for i in range(8)})
    num.update({f"s{i}": 16 + i for i in range(2, 12)})
    num.update({"t3": 28, "t4": 29, "t5": 30, "t6": 31})
    byn = {v: k for k, v in num.items()}
    for ln in lines:
        for m in re.finditer(r"(?<![\w.])(-?\d+)(?=\(|$)", ln):
            named = byn[int(m.group(1)) & 31]
            assert named not in shares, f"immediate in '{ln}' names share register {named}"


def asm_lines():
    out = []
    e = out.append
    e(".option push")
    e(".option arch, +zbkb")
    e(".macro KSEP reg")
    e(".rept @SEP@")
    e("li \\reg, 0")
    e(".endr")
    e(".endm")
    e(".section .bss")
    e(".p2align 2")
    e("km_save:")
    e(f".space {4 * len(SAVED)}")
    e(".text")
    e(".p2align 2")
    e(".globl keccak_masked_round")
    e(".type keccak_masked_round, @function")
    e("keccak_masked_round:")
    e("la t0, km_save")
    for j, r in enumerate(SAVED):
        e(f"sw {r}, {4 * j}(t0)")
    e(f"mv {ST}, a0")
    e(f"mv {RNDP}, a1")
    e(f"mv {RCP}, a2")
    keep = {ST, RNDP, RCP}
    body = flush(keep)
    body += linear(SA, TA) + flush(keep)              # share A alone
    body += linear(SB, TB) + flush(keep)              # share B alone
    body += [f"mv {P}, {ST}", f"li {CNT}, 5"]          # P runs st, st + 40, ..., st + 160; CNT counts the planes
    out += body
    e(".p2align 2")
    e("1:")
    chi = chi_half(0) + chi_half(1) + [f"addi {P}, {P}, 40", f"addi {RNDP}, {RNDP}, 40", f"addi {CNT}, {CNT}, -1"]
    check_chi(chi)
    out += chi
    e(f"bnez {CNT}, 1b")
    tail = flush({ST, RCP})
    tail += [f"lw t0, {SA}(s0)", "lw t1, 0(a7)", "xor t0, t0, t1", f"sw t0, {SA}(s0)",     # iota, share A only
             f"lw t0, {SA + 4}(s0)", "lw t1, 4(a7)", "xor t0, t0, t1", f"sw t0, {SA + 4}(s0)"]
    tail += flush(set())
    out += tail
    e("la t0, km_save")
    for j, r in enumerate(SAVED):
        e(f"lw {r}, {4 * j}(t0)")
    e("li t0, 0")
    e("ret")
    e(".size keccak_masked_round, .-keccak_masked_round")
    e(".purgem KSEP")
    e(".option pop")
    return [ln.replace("SEP ", "KSEP ") if ln.startswith("SEP ") else ln for ln in out]


def render():
    head = ["/* keccak_masked_round.inc: generated by gen_keccak_masked_asm.py; do not edit (run it, then commit).",
            "   One round of first-order masked Keccak-f[1600] on bit-interleaved shares, in assembly with the share",
            "   rules of mlkem_masked.inc; keccak_masked.inc has the C text it implements.",
            "   void keccak_masked_round(kmask_t *st, const uint32_t rnd[50], const uint32_t rc[2]); */",
            "__asm__("]
    body = []
    for ln in asm_lines():
        if "@SEP@" in ln:
            a, b = ln.split("@SEP@")
            body.append(f'  "{a}" SEP_STR(MASK_SEP) "{b}\\n\\t"')
        else:
            body.append('  "' + ln.replace("\\", "\\\\") + '\\n\\t"')
    return "\n".join(head + body + ["  );"]) + "\n"


def main():
    import os, sys
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "keccak_masked_round.inc")
    text = render()
    if sys.argv[1:] == ["--check"]:
        ok = os.path.exists(path) and open(path).read() == text
        print("keccak_masked_round.inc: " + ("up to date" if ok else "differs from gen_keccak_masked_asm.py: regenerate it"))
        sys.exit(0 if ok else 1)
    sys.stdout.write(text)


if __name__ == "__main__":
    main()
