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
   recombined lanes); never the default.

   The sponges (brief 14): the byte packing of the absorb and the squeeze, the random-word feed of each round and the
   word routines of J(z || c) are assembly on the core too (keccak_masked_sponge.inc, from the same generator), one
   share per call. Three sponges: G (SHA3-512 of m' || h), the PRF (SHAKE256 of r' || nonce) and J (SHAKE256 of z || c,
   six blocks); in each the shared 32 bytes are the start of the first block and the rest is public, absorbed into
   share A. -DKEM_BROKEN_SPONGE is the deliberately broken variant for their leakage windows; never the default. */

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

/* ---- brief 14: the byte packing, the random-word feed and the word routines, one share per call --------------------

   On the core (MASK_SEP > 0) these are assembly (keccak_masked_sponge.inc, written by gen_keccak_masked_asm.py) with the
   round's share rules: each call handles one share, or public data, or random words, and starts and ends by clearing
   every register and putting zeros through the data paths; the caller writes MASK_SEP constant writes between the call
   for share A and the call for share B. The C below is the specification of each, the host's version and the
   MASK_SEP = 0 build. Every pointer is word-aligned on the core. */
/* a public little-endian word from bytes */
static uint32_t km_ld4(const uint8_t *p) { return p[0] | (p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }

#if (MASK_SEP > 0 || defined(MASK_ASM)) && defined(__riscv)
#define KM_SPONGE_ASM 1
void km_absorb(uint32_t *s, const void *in, unsigned nlanes, const uint32_t *zero);
void km_squeeze(const uint32_t *s, void *out, unsigned nlanes, const uint32_t *zero);
void km_rnd_fill(prng_t *p, uint32_t *dst, unsigned n, const uint32_t *zero);
void km_select(uint32_t *dst, const uint32_t *src, unsigned n, uint32_t mask, const uint32_t *zero);
void km_xorw(uint32_t *dst, const uint32_t *src, unsigned n, const uint32_t *zero);
void km_refq(coef_t *dst, prng_t *p, unsigned n, unsigned neg, const uint32_t *zero);
void cbd_poly(const uint8_t *b0, const uint8_t *b1, coef_t *f0, coef_t *f1, prng_t *rng, unsigned ncoef, unsigned eta);
#include "keccak_masked_sponge.inc"
#else
#define KM_SPONGE_ASM 0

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
static void km_st(uint8_t *p, uint32_t x) { p[0] = (uint8_t)x; p[1] = (uint8_t)(x >> 8); p[2] = (uint8_t)(x >> 16); p[3] = (uint8_t)(x >> 24); }

/* s ^= nlanes lanes of in (8 little-endian bytes each), in the bit-interleaved form (as keccak.c) */
static void km_absorb(uint32_t *s, const void *in, unsigned nlanes, const uint32_t *zero)
{
  const uint8_t *p = in;
  (void)zero;
  for (unsigned i = 0; i < nlanes; i++, p += 8) {
    uint32_t a = km_unzip(km_ld4(p)), b = km_unzip(km_ld4(p + 4));
    s[2 * i] ^= (a & 0xFFFFu) | (b << 16);
    s[2 * i + 1] ^= (a >> 16) | (b & 0xFFFF0000u);
  }
}
static void km_squeeze(const uint32_t *s, void *out, unsigned nlanes, const uint32_t *zero)
{
  uint8_t *p = out;
  (void)zero;
  for (unsigned i = 0; i < nlanes; i++, p += 8) {
    uint32_t e = s[2 * i], o = s[2 * i + 1];
    km_st(p, km_zip((e & 0xFFFFu) | (o << 16)));
    km_st(p + 4, km_zip((e >> 16) | (o & 0xFFFF0000u)));
  }
}
static void km_rnd_fill(prng_t *p, uint32_t *dst, unsigned n, const uint32_t *zero)
{
  (void)zero;
  for (unsigned i = 0; i < n; i++)
    dst[i] = prng_next(p);
}
static void km_select(uint32_t *dst, const uint32_t *src, unsigned n, uint32_t mask, const uint32_t *zero)
{
  (void)zero;
  for (unsigned i = 0; i < n; i++)
    dst[i] ^= mask & (dst[i] ^ src[i]);
}
static void km_xorw(uint32_t *dst, const uint32_t *src, unsigned n, const uint32_t *zero)
{
  (void)zero;
  for (unsigned i = 0; i < n; i++)
    dst[i] ^= src[i];
}
/* one share of an arithmetic sharing mod q refreshed: dst[j] +/- prng_q(p) mod q (neg 0: add, 1: subtract) */
static void km_refq(coef_t *dst, prng_t *p, unsigned n, unsigned neg, const uint32_t *zero)
{
  (void)zero;
  for (unsigned j = 0; j < n; j++) {
    uint32_t r = prng_q(p);
    int32_t t = (int32_t)dst[j] + (int32_t)(neg ? Q - r : r) - Q;
    dst[j] = (coef_t)(t + (Q & (t >> 31)));
  }
}
#endif

/* the zero line the word routines put through the data paths when no kmask_t is at hand */
static uint32_t km_zero[4] __attribute__((aligned(16)));
static uint32_t km_rnd[52] __attribute__((aligned(16)));   /* one round's 50 random words (and pad to a line) */

/* Keccak-f[1600] on the shares: 24 rounds, 50 fresh random words each (km_rnd_fill: the feed, in assembly on the core) */
static void keccak_masked_f1600(kmask_t *st, prng_t *rng)
{
  for (unsigned r = 0; r < 24; r++) {
    km_rnd_fill(rng, km_rnd, 50, st->zero);
    SEP();
    keccak_masked_round(st, km_rnd, KM_RCI + 2 * r);
    SEP();
  }
}

static void km_init(kmask_t *st)
{
  uint32_t *w = (uint32_t *)st;
  for (unsigned i = 0; i < sizeof *st / 4; i++)
    w[i] = 0;
}

/* The first block of a masked sponge: the shared 32 bytes in0 ^ in1 into lanes 0 to 3 (share A's into share A, share
   B's into share B), then publanes public lanes (the rest of the block, with the padding when this is the last block)
   into share A. -DKEM_BROKEN_SPONGE is a deliberately broken variant for the leakage assessment: the two shares of the
   input are recombined into share A (the state is right, but the input passes through registers unmasked); never the
   default. */
static void km_absorb_first(kmask_t *st, const void *in0, const void *in1, const uint32_t *pub, unsigned publanes)
{
#ifdef KEM_BROKEN_SPONGE
  uint32_t w[8];
  for (unsigned i = 0; i < 8; i++)
    w[i] = ((const uint32_t *)in0)[i] ^ ((const uint32_t *)in1)[i];
  km_absorb(st->sa, w, SYM_BYTES / 8, st->zero);
#else
  km_absorb(st->sa, in0, SYM_BYTES / 8, st->zero);  /* share A */
  SEP();
#endif
  if (publanes)
    km_absorb(st->sa + 2 * (SYM_BYTES / 8), pub, publanes, st->zero);   /* public, into share A */
  SEP();
#ifndef KEM_BROKEN_SPONGE
  km_absorb(st->sb, in1, SYM_BYTES / 8, st->zero);  /* share B */
  SEP();
#endif
}

/* nlanes lanes of output from lane pos: share A's to out0, then share B's to out1. -DKEM_BROKEN_SPONGE: the lanes are
   recombined into out0 and out1 gets zeros (deliberately broken, never the default). */
static void km_squeeze_lanes(kmask_t *st, unsigned pos, void *out0, void *out1, unsigned nlanes)
{
#ifdef KEM_BROKEN_SPONGE
  static uint32_t w[2 * 17];
  for (unsigned i = 0; i < 2 * nlanes; i++)
    w[i] = st->sa[2 * pos + i] ^ st->sb[2 * pos + i];
  km_squeeze(w, out0, nlanes, st->zero);
  for (unsigned i = 0; i < 2 * nlanes; i++)
    ((uint32_t *)out1)[i] = 0;
#else
  km_squeeze(st->sa + 2 * pos, out0, nlanes, st->zero);
  SEP();
  km_squeeze(st->sb + 2 * pos, out1, nlanes, st->zero);
  SEP();
#endif
}

/* A sponge whose input is in0 ^ in1 (shared, 32 bytes) followed by public bytes; pub holds them already padded, word-
   aligned, as publanes lanes (32 bytes + publanes lanes is a whole number of blocks); out0 ^ out1 is outlen bytes of
   output (a multiple of 8). The shared part is in the first block. rate: bytes; pad: done by the caller. */
static void km_sponge_pub(void *out0, void *out1, unsigned outlen, const void *in0, const void *in1,
                          const uint32_t *pub, unsigned publanes, unsigned rate, prng_t *rng)
{
  static kmask_t st;
  unsigned rl = rate / 8, first = rl - SYM_BYTES / 8;
  km_init(&st);
  km_absorb_first(&st, in0, in1, pub, first);
  keccak_masked_f1600(&st, rng);
  pub += 2 * first;
  publanes -= first;
  while (publanes) {                                /* the further blocks: public, into share A */
    km_absorb(st.sa, pub, rl, st.zero);
    SEP();
    keccak_masked_f1600(&st, rng);
    pub += 2 * rl;
    publanes -= rl;
  }
  unsigned pos = 0, ol = outlen / 8;
  uint8_t *o0 = out0, *o1 = out1;
  while (ol) {
    if (pos == rl) {
      keccak_masked_f1600(&st, rng);
      pos = 0;
    }
    unsigned n = ol < rl - pos ? ol : rl - pos;
    km_squeeze_lanes(&st, pos, o0, o1, n);
    o0 += 8 * n; o1 += 8 * n; ol -= n; pos += n;
  }
}

/* xor byte b at byte position pos of a word array (the padding of the public lanes) */
static void km_pad_byte(uint32_t *w, unsigned pos, uint8_t b)
{
  w[pos >> 2] ^= (uint32_t)b << (8 * (pos & 3));
}

/* G = SHA3-512(m || h) with m shared: (K', r') shared */
static void km_sha3_512(uint8_t g0[64], uint8_t g1[64], const uint8_t m0[SYM_BYTES], const uint8_t m1[SYM_BYTES],
                        const uint8_t h[SYM_BYTES], prng_t *rng)
{
  static uint32_t pub[(SHA3_512_RATE - SYM_BYTES) / 4];
  for (unsigned i = 0; i < SYM_BYTES / 4; i++)
    pub[i] = km_ld4(h + 4 * i);
  for (unsigned i = SYM_BYTES / 4; i < sizeof pub / 4; i++)
    pub[i] = 0;
  km_pad_byte(pub, SYM_BYTES, 0x06);
  km_pad_byte(pub, SHA3_512_RATE - SYM_BYTES - 1, 0x80);
  km_sponge_pub(g0, g1, 64, m0, m1, pub, (SHA3_512_RATE - SYM_BYTES) / 8, SHA3_512_RATE, rng);
}

/* PRF_eta(r, nonce) = SHAKE256(r || nonce) with r shared: 64 eta bytes, shared */
static void km_prf(uint8_t *o0, uint8_t *o1, unsigned eta, const uint8_t r0[SYM_BYTES], const uint8_t r1[SYM_BYTES],
                   uint8_t nonce, prng_t *rng)
{
  static uint32_t pub[(SHAKE256_RATE - SYM_BYTES) / 4];
  for (unsigned i = 0; i < sizeof pub / 4; i++)
    pub[i] = 0;
  km_pad_byte(pub, 0, nonce);
  km_pad_byte(pub, 1, 0x1F);
  km_pad_byte(pub, SHAKE256_RATE - SYM_BYTES - 1, 0x80);
  km_sponge_pub(o0, o1, 64 * eta, r0, r1, pub, (SHAKE256_RATE - SYM_BYTES) / 8, SHAKE256_RATE, rng);
}

/* J(z || c) = SHAKE256(z || c, 32 bytes) with z shared (brief 14): the rejection key comes out shared. 32 + 768 bytes
   is 6 blocks of 136: six masked permutations. */
#define KM_J_LANES ((6 * SHAKE256_RATE - SYM_BYTES) / 8)
static void km_j(uint32_t k0[SYM_BYTES / 4], uint32_t k1[SYM_BYTES / 4], const uint32_t z0[SYM_BYTES / 4],
                 const uint32_t z1[SYM_BYTES / 4], const uint8_t c[KEM_CT_BYTES], prng_t *rng)
{
  static uint32_t pub[2 * KM_J_LANES];
  for (unsigned i = 0; i < KEM_CT_BYTES / 4; i++)
    pub[i] = km_ld4(c + 4 * i);
  for (unsigned i = KEM_CT_BYTES / 4; i < 2 * KM_J_LANES; i++)
    pub[i] = 0;
  km_pad_byte(pub, KEM_CT_BYTES, 0x1F);
  km_pad_byte(pub, 8 * KM_J_LANES - 1, 0x80);
  km_sponge_pub(k0, k1, SYM_BYTES, z0, z1, pub, KM_J_LANES, SHAKE256_RATE, rng);
}
