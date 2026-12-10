/* mlkem_x_acc.c — one more kernel for the whole-KEM builds (run_kem.sh, run_ct.sh, fpga/kem/build.sh): the
   inner product of two polynomials, a * b + a2 * b2 in the NTT domain, in one pass (ML-KEM-512's K = 2). The two
   base multiplications are those of mlkem_x.c's mlkem_basemul_x (the same instructions, in the same order), and
   their sum is made in registers, so the second product is not stored and read back for a separate addition.
   A file of its own, not part of mlkem_x.c, because mlkem_x.c is linked into the benchmark program dsp.elf, and
   a longer text there moves the data of every other kernel (REQ-PERF-4: the cycles of AES, SHA-256 and others
   moved by up to 4% with nothing changed in them). */
#include <stdint.h>
#include "bench_data.h"

#define MQ_CFG(a)    __asm__ volatile (".insn r 0x0b, 6, 5, x0, %0, x0" :: "r" (a))

/* Two of the degree-one products at once (words x0, x1 hold {a0, a1} of
   two pairs, y0, y1 the same for b, g0 and g1 the pairs' gammas), as the
   words r0 and r1 */
static inline __attribute__((always_inline))
void basemul_pairs(uint32_t x0, uint32_t x1, uint32_t y0, uint32_t y1, uint32_t g0, uint32_t g1,
                   uint32_t *rp0, uint32_t *rp1)
{
  uint32_t r0, r1, t0, t1, p0, c0, p1, c1, u0, u1;
  __asm__ volatile ("rori  %2, %12, 16\n\t"             /* y rotated: {b0, b1} */
                    "rori  %3, %13, 16\n\t"
                    ".insn r 0x0b, 6, 0, %4, %10, %12\n\t"   /* p = {a1 b1, a0 b0} */
                    ".insn r 0x0b, 6, 0, %5, %10, %2\n\t"    /* c = {a1 b0, a0 b1} */
                    ".insn r 0x0b, 6, 0, %6, %11, %13\n\t"
                    ".insn r 0x0b, 6, 0, %7, %11, %3\n\t"
                    ".insn r 0x0b, 6, 6, x0, %14, x0\n\t"    /* mq.zeta gamma0 */
                    "rori  %2, %4, 16\n\t"
                    "rori  %8, %5, 16\n\t"
                    "rori  %3, %6, 16\n\t"
                    "rori  %9, %7, 16\n\t"
                    ".insn r 0x0b, 6, 3, %2, %4, %2\n\t"     /* a0 b0 + gamma a1 b1 */
                    ".insn r 0x0b, 6, 6, x0, %15, x0\n\t"    /* mq.zeta gamma1 */
                    ".insn r 0x0b, 6, 3, %3, %6, %3\n\t"
                    ".insn r 0x0b, 6, 1, %8, %5, %8\n\t"     /* a0 b1 + a1 b0 */
                    ".insn r 0x0b, 6, 1, %9, %7, %9\n\t"
                    "pack  %0, %2, %8\n\t"
                    "pack  %1, %3, %9"
                    : "=&r" (r0), "=&r" (r1), "=&r" (t0), "=&r" (t1), "=&r" (p0), "=&r" (c0),
                      "=&r" (p1), "=&r" (c1), "=&r" (u0), "=&r" (u1)
                    : "r" (x0), "r" (x1), "r" (y0), "r" (y1), "r" (g0), "r" (g1));
  *rp0 = r0;
  *rp1 = r1;
}

/* r = a * b + a2 * b2 (both in the NTT domain, times R^-1 as mlkem_basemul_x's) */
__attribute__((noipa))
void mlkem_basemul_acc2_x(uint16_t *r, const uint16_t *a, const uint16_t *b, const uint16_t *a2, const uint16_t *b2)
{
  uint32_t *rw = (uint32_t *)r;
  const uint32_t *aw = (const uint32_t *)a, *bw = (const uint32_t *)b;
  const uint32_t *a2w = (const uint32_t *)a2, *b2w = (const uint32_t *)b2;
  MQ_CFG(MLKEM_QCFG);
  for (unsigned i = 0; i < 128; i += 2) {
    uint32_t r0, r1, s0, s1;
    basemul_pairs(aw[i], aw[i + 1], bw[i], bw[i + 1], mlkem_gammas[i], mlkem_gammas[i + 1], &r0, &r1);
    basemul_pairs(a2w[i], a2w[i + 1], b2w[i], b2w[i + 1], mlkem_gammas[i], mlkem_gammas[i + 1], &s0, &s1);
    uint32_t x0, x1;
    __asm__ volatile (".insn r 0x0b, 6, 1, %0, %1, %2" : "=r" (x0) : "r" (r0), "r" (s0));    /* mq.addq2 */
    __asm__ volatile (".insn r 0x0b, 6, 1, %0, %1, %2" : "=r" (x1) : "r" (r1), "r" (s1));
    rw[i] = x0;
    rw[i + 1] = x1;
  }
}
