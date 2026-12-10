#!/usr/bin/env python3
"""Generate keccak_f1600_bi_asm, Keccak-f[1600] on bit-interleaved 32-bit lanes in RV32 assembly with Zbkb.

    gen_keccak_asm.py > keccak_bi_asm.S

The same permutation as keccak.c's bi_zbkb build (the state as 50 words, lane i as w[2i], its even bits, and
w[2i + 1], its odd bits; rho and pi as rotations of the two words; chi with andn; one round per pass, reading
one 50-word array and writing the other), scheduled by hand for this core. keccak.c's C round spends a third
of its cycles waiting on stores: the D-cache is write-through with a one-word write buffer, a store waits while
the one before it is still being written, and GCC emits a plane's ten stores back to back. Here:

- each output plane is done as two halves, the even words and the odd words, each 5 loads, 5 xors (theta's
  D), up to 5 rotations (rho, pi), 10 instructions of chi (andn, xor) and 5 stores. In a bit-interleaved
  lane, an even output word comes from the even input word (for an even rotation) or the odd one (for an odd
  rotation), so the halves are independent;
- the stores of a half-plane are held in registers and spread through the next half-plane's work, one
  every five instructions, two register sets taking turns, so a store finds the write buffer empty; the
  last half-plane's stores spread through the next round's column parities (theta's C), before the loads
  of the words they write;
- the loads of a half-plane are issued before their first use, so no load-use stall.

Registers: a0 the input array, a1 the output, a2 the round constants; s0-s9 theta's D (ten words: D[x]
even and odd); a3-a7, t0, t1 one half-plane's set and s10, s11, t2-t5, ra the other; t6 chi's andn. The
callee-saved ones are saved on the stack with the 200-byte second array. Before the first round the
second set is loaded with the words its pending stores write, so the first round's stores of them are
no-ops; after the last round they are written for real.

Output: assembly on stdout. Nothing here is specific to ML-KEM; keccak.c calls it from keccak_f1600_bi
(between the same BENCH_MARK pair) in the bi_zbkb build when KECCAK_ASM is defined.
"""

# Output plane y: lane k comes from input lane i, column x's D xored in, rotated by n (rho and pi).
# (as keccak.c's ROUND; k is the output lane's x)
PLANES = [
    [(0, 0, 0, 0), (1, 6, 1, 44), (2, 12, 2, 43), (3, 18, 3, 21), (4, 24, 4, 14)],
    [(0, 3, 3, 28), (1, 9, 4, 20), (2, 10, 0, 3), (3, 16, 1, 45), (4, 22, 2, 61)],
    [(0, 1, 1, 1), (1, 7, 2, 6), (2, 13, 3, 25), (3, 19, 4, 8), (4, 20, 0, 18)],
    [(0, 4, 4, 27), (1, 5, 0, 36), (2, 11, 1, 10), (3, 17, 2, 15), (4, 23, 3, 56)],
    [(0, 2, 2, 62), (1, 8, 3, 55), (2, 14, 4, 39), (3, 15, 0, 41), (4, 21, 1, 2)],
]

RC64 = [
    0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
    0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
    0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
    0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
    0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
    0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008,
]

P, Q, RC = "a0", "a1", "a2"
DE = ["s0", "s1", "s2", "s3", "s4"]          # D[x], even word
DO = ["s5", "s6", "s7", "s8", "s9"]          # D[x], odd word
SETS = [["a3", "a4", "a5", "a6", "a7", "t0", "t1"],
        ["s10", "s11", "t2", "t3", "t4", "t5", "ra"]]
T = "t6"
SAVED = ["ra", "s0", "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11"]
FRAME = 256                                  # 200 bytes of second array + 13 saved registers, 16-aligned


def interleave_rc(rc):
    """A 64-bit round constant as (even bits, odd bits)."""
    e = o = 0
    for k in range(32):
        e |= ((rc >> (2 * k)) & 1) << k
        o |= ((rc >> (2 * k + 1)) & 1) << k
    return e, o


def rol(rd, rs, r):
    """rd = rs rotated left by r (Zbkb has rori only)."""
    r %= 32
    if r == 0:
        return [] if rd == rs else [f"mv {rd}, {rs}"]
    return [f"rori {rd}, {rs}, {32 - r}"]


def spread(main, extra, start=0):
    """Insert the instructions of extra into main, evenly, from position start on."""
    if not extra:
        return list(main)
    out = list(main[:start])
    rest = main[start:]
    step = max(1, len(rest) // len(extra))
    for j, ins in enumerate(extra):
        out += rest[j * step:(j + 1) * step] + [ins]
    out += rest[len(extra) * step:]
    return out


def half_plane(y, half, regs):
    """One half-plane: returns (work, stores). work loads, applies D, rotates and does chi (and iota on
    plane 0); stores writes the five results to the output array (to be spread into later work)."""
    b, o0, o1 = regs[:5], regs[5], regs[6]
    loads, mix = [], []
    for k, i, x, n in PLANES[y]:
        # even output word: odd rotation -> odd input word, rotated (n >> 1) + 1; even -> even word, n / 2
        # odd output word: odd rotation -> even input word, rotated n >> 1; even -> odd word, n / 2
        if half == 0:
            src, d, r = (2 * i + 1, DO[x], (n >> 1) + 1) if n & 1 else (2 * i, DE[x], n >> 1)
        else:
            src, d, r = (2 * i, DE[x], n >> 1) if n & 1 else (2 * i + 1, DO[x], n >> 1)
        loads.append(f"lw {b[k]}, {4 * src}({P})")
        mix.append(f"xor {b[k]}, {b[k]}, {d}")
        mix += rol(b[k], b[k], r)
    chi = [f"andn {T}, {b[2]}, {b[1]}"]
    if y == 0:                                      # iota: the round constant's even or odd word
        chi += [f"lw {o1}, {4 * half}({RC})", f"xor {o0}, {b[0]}, {T}", f"andn {T}, {b[3]}, {b[2]}",
                f"xor {o0}, {o0}, {o1}"]
    else:
        chi += [f"xor {o0}, {b[0]}, {T}", f"andn {T}, {b[3]}, {b[2]}"]
    chi += [f"xor {o1}, {b[1]}, {T}",
            f"andn {T}, {b[4]}, {b[3]}", f"xor {b[2]}, {b[2]}, {T}",
            f"andn {T}, {b[0]}, {b[4]}", f"xor {b[3]}, {b[3]}, {T}",
            f"andn {T}, {b[1]}, {b[0]}", f"xor {b[4]}, {b[4]}, {T}"]
    outs = [o0, o1, b[2], b[3], b[4]]
    stores = [f"sw {outs[k]}, {4 * (2 * (5 * y + k) + half)}({Q})" for k in range(5)]
    return loads + mix + chi, stores


def theta_c(pending):
    """Theta's column parities C into the first set (even) and s10, s11, t6, t0, t1 (odd), then D into
    s0-s9. pending: the previous round's last stores (to P, which the previous round wrote as Q); they
    write odd words of lanes 20-24, so they go among the even-word loads, before any odd word is read."""
    ce = SETS[0][:5]
    co = ["t0", "t1", T, "s10", "s11"]
    tmp = ["s0", "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9"]
    def column(acc, word0, tmps):
        lds = [f"lw {acc}, {4 * word0}({P})"] + [f"lw {tmps[j]}, {4 * (word0 + 10 * (j + 1))}({P})" for j in range(4)]
        xs = [f"xor {acc}, {acc}, {tmps[j]}" for j in range(4)]
        return lds, xs
    even, odd = [], []
    # two columns at a time, alternating temporaries, so each xor is a few instructions after its load
    for half, accs, out in ((0, ce, even), (1, co, odd)):
        prev_x = []
        for x in range(5):
            lds, xs = column(accs[x], 2 * x + half, tmp[(x % 2) * 5:(x % 2) * 5 + 4])
            out += lds[:3] + prev_x + lds[3:]
            prev_x = xs
        out += prev_x
    work = spread(even, pending) + odd
    # D[x] = C[x - 1] ^ rotl64(C[x + 1], 1): even word C_e[x-1] ^ rotl32(C_o[x+1], 1), odd C_o[x-1] ^ C_e[x+1]
    for x in range(5):
        work += rol(DE[x], co[(x + 1) % 5], 1) + [f"xor {DE[x]}, {DE[x]}, {ce[(x + 4) % 5]}",
                                                   f"xor {DO[x]}, {co[(x + 4) % 5]}, {ce[(x + 1) % 5]}"]
    return work


def main():
    out = []
    emit = out.append
    emit("/* keccak_bi_asm.S: generated by gen_keccak_asm.py; do not edit. Keccak-f[1600] on bit-interleaved")
    emit("   32-bit lanes with Zbkb (rori, andn), scheduled so that no store waits for the write buffer.")
    emit("   void keccak_f1600_bi_asm(uint32_t w[50]); */")
    emit("  .section .rodata")
    emit("  .balign 4")
    emit("keccak_rci:")
    for rc in RC64:
        e, o = interleave_rc(rc)
        emit(f"  .word 0x{e:08x}, 0x{o:08x}")
    emit("keccak_rci_end:")
    emit("  .text")
    emit("  .balign 4")
    emit("  .globl keccak_f1600_bi_asm")
    emit("  .type keccak_f1600_bi_asm, @function")
    emit("keccak_f1600_bi_asm:")
    emit(f"  addi sp, sp, -{FRAME}")
    for j, r in enumerate(SAVED):
        emit(f"  sw {r}, {200 + 4 * j}(sp)")
    emit("  mv a1, sp                    # the second array")
    emit("  la a2, keccak_rci")
    # the second set holds the last half-plane's results (plane 4, odd words); load them so that the first
    # round's stores of them write back what is already there
    _, st = half_plane(4, 1, SETS[1])
    for s in st:
        reg, addr = s.split()[1].rstrip(","), s.split()[2]
        emit(f"  lw {reg}, {addr.replace('(' + Q + ')', '(' + P + ')')}")
    emit("  .balign 4")
    emit("1:")
    body = theta_c([s.replace("(" + Q + ")", "(" + P + ")") for s in st])
    pending = []
    for h in range(10):
        work, stores = half_plane(h // 2, h % 2, SETS[h % 2])
        body += spread(work, pending, 1)
        pending = stores
    # the swap and the loop test use D's registers, dead now; the last stores (to Q) wait for the next round
    body += ["addi a2, a2, 8", "mv s0, a0", "mv a0, a1", "mv a1, s0", "la s1, keccak_rci_end"]
    for ins in body:
        emit("  " + ins)
    emit("  bne a2, s1, 1b")
    # after 24 rounds (an even number of swaps) a0 is w again: write the last half-plane
    for s in pending:
        emit("  " + s.replace("(" + Q + ")", "(" + P + ")"))
    for j, r in enumerate(SAVED):
        emit(f"  lw {r}, {200 + 4 * j}(sp)")
    emit(f"  addi sp, sp, {FRAME}")
    emit("  ret")
    emit("  .size keccak_f1600_bi_asm, .-keccak_f1600_bi_asm")
    print("\n".join(out))


if __name__ == "__main__":
    main()
