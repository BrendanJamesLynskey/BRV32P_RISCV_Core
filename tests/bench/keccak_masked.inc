/* keccak_masked.inc — first-order masked Keccak-f[1600] and the two sponges the masked re-encryption needs
   (doc/masked_mlkem.md, "Masked Keccak"). Included by mlkem_masked.inc, after the mask generator.

   The state is held as two boolean shares, each 50 words in the bit-interleaved form of keccak.c's bi builds
   (lane i is word 2i, its even bits, and word 2i + 1, its odd bits): the lane is sa ^ sb. Interleaving is a
   fixed permutation of bits, so each share is interleaved on its own.

   One round:
     theta, rho, pi   linear: share A alone, then share B alone, each from its state array into its own work array
                      (ta, tb), with no value of the other share in any register (kml_linear);
     chi              out = a ^ (~b & c) on shares: the AND is the ISW secure AND of mlkem_masked.inc (one fresh random
                      word per output word, 50 a round), the complement and the xor with a on share A only;
     iota             the round constant into share A.
   1,200 random words per permutation, from the masked code's generator (xoshiro128** seeded from the Zkr source).

   On the core with MASK_SEP > 0 the round is assembly (keccak_masked_round, written by gen_keccak_masked_asm.py)
   that follows the share rules of mlkem_masked.inc; the C below is the specification of it, the host's version and
   the MASK_SEP = 0 build. -DKEM_BROKEN_KECCAK is a deliberately broken variant for the leakage assessment (chi on the
   recombined lanes); never the default. */

/* The two shares' state and work arrays, 52 words each so that no two share a 16-byte cache line, and zero lines the
   assembly loads and stores between shares (so the data paths go from one share to zero, never to the other share). */
typedef struct {
  uint32_t pad[4], sa[52], sb[52], ta[52], tb[52], zero[4];
} __attribute__((aligned(1024))) kmask_t;
/* 1024-aligned: in the 2 KB two-way D-cache (64 sets of 16 bytes) the structure covers sets 0 to 53 once, and set 0 is the
   zero line pad, which is what the read port shows for the small addresses that branches and bubbles present
   (gen_keccak_masked_asm.py says why that matters) */

static const uint32_t KM_RCI[48] = {
  0x00000001, 0x00000000, 0x00000000, 0x00000089, 0x00000000, 0x8000008b, 0x00000000, 0x80008080,
  0x00000001, 0x0000008b, 0x00000001, 0x00008000, 0x00000001, 0x80008088, 0x00000001, 0x80000082,
  0x00000000, 0x0000000b, 0x00000000, 0x0000000a, 0x00000001, 0x00008082, 0x00000000, 0x00008003,
  0x00000001, 0x0000808b, 0x00000001, 0x8000000b, 0x00000001, 0x8000008a, 0x00000001, 0x80000081,
  0x00000000, 0x80000081, 0x00000000, 0x80000008, 0x00000000, 0x00000083, 0x00000000, 0x80008003,
  0x00000001, 0x80008088, 0x00000000, 0x80000088, 0x00000001, 0x00008000, 0x00000000, 0x80008082
};

/* Output plane y, lane k: from input lane i, column x's D, rotated by n (rho and pi), as keccak.c's ROUND */
static const uint8_t KM_PLANES[5][5][3] = {
  {{0, 0, 0}, {6, 1, 44}, {12, 2, 43}, {18, 3, 21}, {24, 4, 14}},
  {{3, 3, 28}, {9, 4, 20}, {10, 0, 3}, {16, 1, 45}, {22, 2, 61}},
  {{1, 1, 1}, {7, 2, 6}, {13, 3, 25}, {19, 4, 8}, {20, 0, 18}},
  {{4, 4, 27}, {5, 0, 36}, {11, 1, 10}, {17, 2, 15}, {23, 3, 56}},
  {{2, 2, 62}, {8, 3, 55}, {14, 4, 39}, {15, 0, 41}, {21, 1, 2}},
};

#if (MASK_SEP > 0 || defined(MASK_ASM)) && defined(__riscv) && !defined(KEM_BROKEN_KECCAK)
#define KECCAK_MASKED_ASM 1
void keccak_masked_round(kmask_t *st, const uint32_t *rnd, const uint32_t *rc);
#include "keccak_masked_round.inc"
#else
#define KECCAK_MASKED_ASM 0

static inline uint32_t km_rol(uint32_t x, unsigned n)
{
  n &= 31;
  return n ? (x << n) | (x >> (32 - n)) : x;
}

/* theta, rho and pi of one share: s -> t, t in output order (word 2 (5y + k) + h is plane y, lane k, half h) */
static void km_linear(const uint32_t *s, uint32_t *t)
{
  uint32_t ce[5], co[5], de[5], dd[5];
  for (unsigned x = 0; x < 5; x++) {
    ce[x] = s[2 * x] ^ s[2 * x + 10] ^ s[2 * x + 20] ^ s[2 * x + 30] ^ s[2 * x + 40];
    co[x] = s[2 * x + 1] ^ s[2 * x + 11] ^ s[2 * x + 21] ^ s[2 * x + 31] ^ s[2 * x + 41];
  }
  for (unsigned x = 0; x < 5; x++) {
    de[x] = ce[(x + 4) % 5] ^ km_rol(co[(x + 1) % 5], 1);
    dd[x] = co[(x + 4) % 5] ^ ce[(x + 1) % 5];
  }
  for (unsigned y = 0; y < 5; y++)
    for (unsigned k = 0; k < 5; k++) {
      unsigned i = KM_PLANES[y][k][0], x = KM_PLANES[y][k][1], n = KM_PLANES[y][k][2];
      uint32_t e = s[2 * i] ^ de[x], o = s[2 * i + 1] ^ dd[x];
      if (n & 1) {
        t[2 * (5 * y + k)] = km_rol(o, (n >> 1) + 1);
        t[2 * (5 * y + k) + 1] = km_rol(e, n >> 1);
      } else {
        t[2 * (5 * y + k)] = km_rol(e, n >> 1);
        t[2 * (5 * y + k) + 1] = km_rol(o, n >> 1);
      }
    }
}

/* One masked round: the C text of keccak_masked_round. rnd: 50 fresh random words, rc: the round's two words. */
static void keccak_masked_round(kmask_t *st, const uint32_t *rnd, const uint32_t *rc)
{
  km_linear(st->sa, st->ta);
  km_linear(st->sb, st->tb);
  for (unsigned y = 0; y < 5; y++)
    for (unsigned h = 0; h < 2; h++)
      for (unsigned k = 0; k < 5; k++) {
        unsigned w = 2 * (5 * y + k) + h, wb = 2 * (5 * y + (k + 1) % 5) + h, wc = 2 * (5 * y + (k + 2) % 5) + h;
        uint32_t r = rnd[10 * y + 5 * h + k];
#ifdef KEM_BROKEN_KECCAK
        /* DELIBERATELY BROKEN, NEVER THE DEFAULT (leakage-assessment teaching aid): chi on the recombined lanes,
           then re-split with the same fresh word. The result is right and still shared, but every lane of the
           state passes through a register unmasked. */
        uint32_t a = st->ta[w] ^ st->tb[w], b = st->ta[wb] ^ st->tb[wb], c = st->ta[wc] ^ st->tb[wc];
        uint32_t z = a ^ (~b & c);
        st->sa[w] = z ^ r;
        st->sb[w] = r;
#else
        /* ISW AND of (~b) and c, ~b shared as (~b.a, b.b); then the xor with a, share by share */
        uint32_t ba = ~st->ta[wb], bb = st->tb[wb], ca = st->ta[wc], cb = st->tb[wc];
        uint32_t t0 = (ba & cb) ^ r;
        HOLD(t0);
        t0 ^= bb & ca;
        HOLD(t0);
        uint32_t za = (ba & ca) ^ t0, zb = (bb & cb) ^ r;
        HOLD(za);
        HOLD(zb);
        st->sa[w] = za ^ st->ta[w];
        st->sb[w] = zb ^ st->tb[w];
#endif
      }
  st->sa[0] ^= rc[0];
  st->sa[1] ^= rc[1];
}
#endif

/* Keccak-f[1600] on the shares: 24 rounds, 50 fresh random words each */
static void keccak_masked_f1600(kmask_t *st, prng_t *rng)
{
  uint32_t rnd[50];
  for (unsigned r = 0; r < 24; r++) {
    for (unsigned i = 0; i < 50; i++)
      rnd[i] = prng_next(rng);
    keccak_masked_round(st, rnd, KM_RCI + 2 * r);
  }
}

/* ---- lanes to and from the interleaved form (as keccak.c; one share at a time) ---- */

static uint32_t km_unzip(uint32_t x)
{
  uint32_t t;
  t = (x ^ (x >> 1)) & 0x22222222u; x ^= t ^ (t << 1);
  t = (x ^ (x >> 2)) & 0x0C0C0C0Cu; x ^= t ^ (t << 2);
  t = (x ^ (x >> 4)) & 0x00F000F0u; x ^= t ^ (t << 4);
  t = (x ^ (x >> 8)) & 0x0000FF00u; x ^= t ^ (t << 8);
  return x;
}
static uint32_t km_zip(uint32_t x)
{
  uint32_t t;
  t = (x ^ (x >> 8)) & 0x0000FF00u; x ^= t ^ (t << 8);
  t = (x ^ (x >> 4)) & 0x00F000F0u; x ^= t ^ (t << 4);
  t = (x ^ (x >> 2)) & 0x0C0C0C0Cu; x ^= t ^ (t << 2);
  t = (x ^ (x >> 1)) & 0x22222222u; x ^= t ^ (t << 1);
  return x;
}

/* xor len bytes (from byte position pos of the rate) into one share's state words */
static void km_xor_bytes(uint32_t *s, unsigned pos, const uint8_t *in, unsigned len)
{
  for (unsigned j = 0; j < len; j++, pos++) {
    unsigned sh = (pos & 7) * 8;
    uint32_t lo = sh < 32 ? (uint32_t)in[j] << sh : 0, hi = sh < 32 ? 0 : (uint32_t)in[j] << (sh - 32);
    uint32_t a = km_unzip(lo), b = km_unzip(hi);
    s[2 * (pos >> 3)] ^= (a & 0xFFFFu) | (b << 16);
    s[2 * (pos >> 3) + 1] ^= (a >> 16) | (b & 0xFFFF0000u);
  }
}

static void km_get_bytes(const uint32_t *s, unsigned pos, uint8_t *out, unsigned len)
{
  for (unsigned j = 0; j < len; j++, pos++) {
    uint32_t e = s[2 * (pos >> 3)], o = s[2 * (pos >> 3) + 1];
    uint32_t lo = km_zip((e & 0xFFFFu) | (o << 16)), hi = km_zip((e >> 16) | (o & 0xFFFF0000u));
    unsigned sh = (pos & 7) * 8;
    out[j] = (uint8_t)(sh < 32 ? lo >> sh : hi >> (sh - 32));
  }
}

static void km_init(kmask_t *st)
{
  uint32_t *w = (uint32_t *)st;
  for (unsigned i = 0; i < sizeof *st / 4; i++)
    w[i] = 0;
}

/* A sponge whose input is in0 ^ in1 (shared, inlen bytes) followed by pub (public, publen bytes), the whole
   input shorter than the rate; out0 ^ out1 is outlen bytes of output. pad: 0x06 for SHA3, 0x1F for SHAKE. */
static void km_sponge(uint8_t *out0, uint8_t *out1, unsigned outlen, const uint8_t *in0, const uint8_t *in1,
                      unsigned inlen, const uint8_t *pub, unsigned publen, unsigned rate, uint8_t pad, prng_t *rng)
{
  static kmask_t st;
  uint8_t b = pad, e = 0x80;
  km_init(&st);
  km_xor_bytes(st.sa, 0, in0, inlen);              /* share A, with the public part and the padding */
  km_xor_bytes(st.sa, inlen, pub, publen);
  km_xor_bytes(st.sa, inlen + publen, &b, 1);
  km_xor_bytes(st.sa, rate - 1, &e, 1);
  SEP();
  km_xor_bytes(st.sb, 0, in1, inlen);              /* share B */
  SEP();
  unsigned pos = 0;
  keccak_masked_f1600(&st, rng);
  while (outlen) {
    if (pos == rate) {
      keccak_masked_f1600(&st, rng);
      pos = 0;
    }
    unsigned n = outlen < rate - pos ? outlen : rate - pos;
    km_get_bytes(st.sa, pos, out0, n);
    SEP();
    km_get_bytes(st.sb, pos, out1, n);
    SEP();
    out0 += n; out1 += n; outlen -= n; pos += n;
  }
}

/* G = SHA3-512(m || h) with m shared: (K', r') shared */
static void km_sha3_512(uint8_t g0[64], uint8_t g1[64], const uint8_t m0[SYM_BYTES], const uint8_t m1[SYM_BYTES],
                        const uint8_t h[SYM_BYTES], prng_t *rng)
{
  km_sponge(g0, g1, 64, m0, m1, SYM_BYTES, h, SYM_BYTES, SHA3_512_RATE, 0x06, rng);
}

/* PRF_eta(r, nonce) = SHAKE256(r || nonce) with r shared: 64 eta bytes, shared */
static void km_prf(uint8_t *o0, uint8_t *o1, unsigned eta, const uint8_t r0[SYM_BYTES], const uint8_t r1[SYM_BYTES],
                   uint8_t nonce, prng_t *rng)
{
  km_sponge(o0, o1, 64 * eta, r0, r1, SYM_BYTES, &nonce, 1, SHAKE256_RATE, 0x1F, rng);
}
