/*
 * dense_sdot4.c — an int8 dense layer, 64 inputs by 32 outputs (2,048 MACs), in six loop styles, to measure sdot4
 * against the plain and the dmac kernels like for like (branch sdot4-sim only; run by run_dense_sdot4.sh).
 *
 * Every kernel must give the same 32 outputs as the plain C loop; the program returns 0 (pass) only if they do.
 * Cycles between the BENCH_MARK pairs come from the pipeline trace (dense_sdot4_report.py), with the D-cache
 * stall cycles of each window counted separately.
 */
#include <stdint.h>
#include "bench.h"

#define NIN 64
#define NOUT 32

static int8_t  x8[NIN] __attribute__((aligned(64)));
static int8_t  w8[NOUT * NIN] __attribute__((aligned(64)));
static int16_t x16[NIN] __attribute__((aligned(64)));
static int16_t w16[NOUT * NIN] __attribute__((aligned(64)));
static int32_t y[NOUT], y_ref[NOUT];

static inline void acc_set(int32_t a) { __asm__ volatile (".insn r CUSTOM_0, 0, 4, x0, %0, x0" :: "r"(a)); }
static inline void dmac(uint32_t a, uint32_t b) { __asm__ volatile (".insn r CUSTOM_0, 0, 1, x0, %0, %1" :: "r"(a), "r"(b)); }
static inline void sdot4(uint32_t a, uint32_t b) { __asm__ volatile (".insn r 0x5b, 0, 0, x0, %0, %1" :: "r"(a), "r"(b)); }
static inline int32_t acc_lo(void) { uint32_t lo; __asm__ volatile (".insn r CUSTOM_0, 3, 0, %0, x0, x0" : "=r"(lo)); return lo; }
#define AR_SET(n, p) __asm__ volatile (".insn r CUSTOM_1, 0, 0, x" #n ", %0, x0" :: "r"(p) : "memory")
#define AR_CFG(n, s) __asm__ volatile (".insn r CUSTOM_1, 0, 1, x" #n ", %0, x0" :: "r"(s))

/* 1. RV32IMC, int8 data, a C loop with mul */
__attribute__((noipa)) void dense_plain(void)
{
  for (int o = 0; o < NOUT; o++) {
    int32_t s = 0;
    const int8_t *w = w8 + o * NIN;
    for (int i = 0; i < NIN; i++) s += x8[i] * w[i];
    y[o] = s;
  }
}

/* 2. Xbrvdsp dmac, int16 data, two taps per dmac, a C loop (two dmac per pass) */
__attribute__((noipa)) void dense_dmac_c(void)
{
  for (int o = 0; o < NOUT; o++) {
    const uint32_t *w = (const uint32_t *)(w16 + o * NIN);
    const uint32_t *x = (const uint32_t *)x16;
    acc_set(0);
    for (int i = 0; i < NIN / 2; i += 2) {
      uint32_t a0 = x[i], b0 = w[i], a1 = x[i + 1], b1 = w[i + 1];
      dmac(a0, b0); dmac(a1, b1);
    }
    y[o] = acc_lo();
  }
}

/* 3. sdot4, int8 data, four taps per sdot4, a C loop (four sdot4 per pass) */
__attribute__((noipa)) void dense_sdot4_c(void)
{
  for (int o = 0; o < NOUT; o++) {
    const uint32_t *w = (const uint32_t *)(w8 + o * NIN);
    const uint32_t *x = (const uint32_t *)x8;
    acc_set(0);
    for (int i = 0; i < NIN / 4; i += 4) {
      uint32_t a0 = x[i], b0 = w[i], a1 = x[i + 1], b1 = w[i + 1];
      uint32_t a2 = x[i + 2], b2 = w[i + 2], a3 = x[i + 3], b3 = w[i + 3];
      sdot4(a0, b0); sdot4(a1, b1); sdot4(a2, b2); sdot4(a3, b3);
    }
    y[o] = acc_lo();
  }
}

/* 4. dmac int16, lw.a and a hardware loop closed by lp.end: two words (four taps) per pass, 16 passes */
__attribute__((noipa)) void dense_dmac_lp(void)
{
  AR_CFG(0, 4); AR_CFG(1, 4);
  for (int o = 0; o < NOUT; o++) {
    AR_SET(0, x16); AR_SET(1, w16 + o * NIN); acc_set(0);
    __asm__ volatile (".balign 4\n\t"
      ".insn i CUSTOM_1, 6, x0, %0, 0\n\t"
      ".insn i CUSTOM_1, 2, t0, x0, 0\n\t" ".insn i CUSTOM_1, 2, t1, x0, 1\n\t"
      ".insn i CUSTOM_1, 2, t2, x0, 0\n\t" ".insn i CUSTOM_1, 2, t3, x0, 1\n\t"
      ".insn r CUSTOM_0, 0, 1, x0, t0, t1\n\t" ".insn r CUSTOM_0, 0, 1, x0, t2, t3\n\t"
      ".insn i CUSTOM_1, 7, x0, x0, 0"
      :: "r"(NIN / 4) : "t0", "t1", "t2", "t3", "memory");
    y[o] = acc_lo();
  }
}

/* 5. as 4 but the last dmac is dmac.lp (it ends the loop itself: one instruction fewer a pass) */
__attribute__((noipa)) void dense_dmac_lpf(void)
{
  AR_CFG(0, 4); AR_CFG(1, 4);
  for (int o = 0; o < NOUT; o++) {
    AR_SET(0, x16); AR_SET(1, w16 + o * NIN); acc_set(0);
    __asm__ volatile (".balign 4\n\t"
      ".insn i CUSTOM_1, 6, x0, %0, 0\n\t"
      ".insn i CUSTOM_1, 2, t0, x0, 0\n\t" ".insn i CUSTOM_1, 2, t1, x0, 1\n\t"
      ".insn i CUSTOM_1, 2, t2, x0, 0\n\t" ".insn i CUSTOM_1, 2, t3, x0, 1\n\t"
      ".insn r CUSTOM_0, 0, 1, x0, t0, t1\n\t" ".insn r CUSTOM_0, 0, 0x41, x0, t2, t3"
      :: "r"(NIN / 4) : "t0", "t1", "t2", "t3", "memory");
    y[o] = acc_lo();
  }
}

/* 6. sdot4, int8 data, lw.a and a hardware loop closed by lp.end: two words (eight taps) per pass, 8 passes */
__attribute__((noipa)) void dense_sdot4_lp(void)
{
  AR_CFG(0, 4); AR_CFG(1, 4);
  for (int o = 0; o < NOUT; o++) {
    AR_SET(0, x8); AR_SET(1, w8 + o * NIN); acc_set(0);
    __asm__ volatile (".balign 4\n\t"
      ".insn i CUSTOM_1, 6, x0, %0, 0\n\t"
      ".insn i CUSTOM_1, 2, t0, x0, 0\n\t" ".insn i CUSTOM_1, 2, t1, x0, 1\n\t"
      ".insn i CUSTOM_1, 2, t2, x0, 0\n\t" ".insn i CUSTOM_1, 2, t3, x0, 1\n\t"
      ".insn r 0x5b, 0, 0, x0, t0, t1\n\t" ".insn r 0x5b, 0, 0, x0, t2, t3\n\t"
      ".insn i CUSTOM_1, 7, x0, x0, 0"
      :: "r"(NIN / 8) : "t0", "t1", "t2", "t3", "memory");
    y[o] = acc_lo();
  }
}

static int same(void)
{
  for (int o = 0; o < NOUT; o++) if (y[o] != y_ref[o]) return 0;
  return 1;
}

#define RUN(k, fn) do { for (int r = 0; r < 2; r++) { BENCH_MARK(r ? (k) + 2 : (k)); fn(); BENCH_MARK(r ? (k) + 3 : (k) + 1); } \
                        ok &= same(); } while (0)

int main(void)
{
  for (int i = 0; i < NIN; i++) { x8[i] = (int8_t)(i * 7 - 90); x16[i] = x8[i]; }
  for (int i = 0; i < NOUT * NIN; i++) { w8[i] = (int8_t)((i * 13) % 101 - 50); w16[i] = w8[i]; }
  int ok = 1;
  for (int r = 0; r < 2; r++) { BENCH_MARK(r ? 2 : 0); dense_plain(); BENCH_MARK(r ? 3 : 1); }
  for (int o = 0; o < NOUT; o++) y_ref[o] = y[o];
  RUN(4, dense_dmac_c);
  RUN(8, dense_sdot4_c);
  RUN(12, dense_dmac_lp);
  RUN(16, dense_dmac_lpf);
  RUN(20, dense_sdot4_lp);
  return ok ? 0 : 3;   /* every kernel must give the plain loop's outputs */
}
