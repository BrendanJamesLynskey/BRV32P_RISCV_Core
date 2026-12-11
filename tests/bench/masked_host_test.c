/* masked_host_test.c — host check of the masked Decaps (mlkem_masked.inc): no simulation, gcc only.
   Built by run_masked.sh HOST=1 as one translation unit with mlkem_kem.c so it can reach the static helpers.
     1. the decode: every x in [0, q), split in random shares, gives the bit the plain rule gives, for 
        many random splits (the sharing never changes the answer);
     2. masked_cbd against sample_cbd, for eta 2 and 3, on random byte strings and random splits;
     3. Decaps on every vector of the file (gen_masked_vectors.py): the masked result equals the expected key
        and equals the unmasked kem_decaps, with several different mask seeds each, and once more with the key
        stored as shares (kem_dk_split, kem_dk_load_shares; brief 14).
     2c. (brief 14) the masked J(z || c) against SHAKE256(z || c). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "mlkem_kem.c"

static uint32_t rs = 12345;
static uint32_t rnd(void) { rs = rs * 1664525u + 1013904223u; return rs >> 8; }

int main(int argc, char **argv)
{
  int bad = 0;
  prng_t rng;
  mask_host_seed = 7;
  if (prng_seed(&rng)) return 1;

  /* 1 */
  for (unsigned x = 0; x < Q; x++)
    for (unsigned rep = 0; rep < 4; rep++) {
      uint32_t a = prng_q(&rng), b = (x + Q - a) % Q;
      sh_t o = decode_bit(a, b, &rng);
      unsigned want = (x >= 833 && x <= 2496);
      if (((o.a ^ o.b) & 1) != want) { if (!bad++) printf("decode x=%u wrong\n", x); }
    }
  printf("decode: %u values x 4 splits: %s\n", Q, bad ? "FAIL" : "pass");

  /* 2 */
  for (unsigned eta = 2; eta <= 3; eta++)
    for (unsigned rep = 0; rep < 20; rep++) {
      uint8_t b0[192], b1[192], b[192];
      coef_t f0[N], f1[N], f[N];
      for (unsigned i = 0; i < 64 * eta; i++) { b0[i] = rnd(); b1[i] = rnd(); b[i] = b0[i] ^ b1[i]; }
      masked_cbd(f0, f1, b0, b1, eta, &rng);
      sample_cbd(f, b, eta);
      for (unsigned i = 0; i < N; i++)
        if ((unsigned)(f0[i] + f1[i]) % Q != (unsigned)f[i] % Q) { if (!bad++) printf("cbd eta=%u i=%u wrong\n", eta, i); }
    }
  printf("masked_cbd: eta 2, 3 x 20 random inputs: %s\n", bad ? "FAIL" : "pass");

  /* 2a: the compare's intervals: for every y, (x - lo) mod q < w exactly for the x that Compress_d maps to y */
  {
    unsigned ibad = 0;
    for (unsigned d = 4; d <= 10; d += 6)
      for (uint32_t x = 0; x < Q; x++) {
        uint32_t y = compress_one(x, d);
        for (uint32_t yy = 0; yy < (1u << d); yy++) {
          uint32_t lo, w;
          iv_of(yy, d, &lo, &w);
          if ((((x + Q - lo) % Q) < w) != (yy == y)) ibad++;
        }
      }
    printf("compare intervals: d = 10 and 4, every x and y: %s\n", ibad ? "FAIL" : "pass");
    bad += ibad;
  }

  /* 2b: masked Keccak (keccak_masked.inc): the shared sponges against the plain ones, random inputs and splits */
  {
    unsigned kbad = 0;
    for (unsigned rep = 0; rep < 20; rep++) {
      uint8_t m[32], m0[32], m1[32], h[32], in[65], g[64], g0[64], g1[64], o[192], o0[192], o1[192];
      for (unsigned i = 0; i < 32; i++) { m[i] = rnd(); m0[i] = rnd(); m1[i] = m[i] ^ m0[i]; h[i] = rnd(); }
      memcpy(in, m, 32); memcpy(in + 32, h, 32);
      sha3_512(g, in, 64);
      km_sha3_512(g0, g1, m0, m1, h, &rng);
      for (unsigned i = 0; i < 64; i++) if ((g0[i] ^ g1[i]) != g[i]) kbad++;
      for (unsigned eta = 2; eta <= 3; eta++) {
        in[32] = (uint8_t)(rep + eta);
        memcpy(in, m, 32);
        shake256(o, 64 * eta, in, 33);
        km_prf(o0, o1, eta, m0, m1, in[32], &rng);
        for (unsigned i = 0; i < 64 * eta; i++) if ((o0[i] ^ o1[i]) != o[i]) kbad++;
      }
    }
    printf("masked Keccak: SHA3-512 and SHAKE256 (64 eta bytes, eta 2, 3), 20 random inputs: %s\n", kbad ? "FAIL" : "pass");
    bad += kbad;
  }

  /* 2c (brief 14): the masked J(z || c) against SHAKE256(z || c), random z, c and splits */
  {
    unsigned jbad = 0;
    for (unsigned rep = 0; rep < 20; rep++) {
      static uint8_t in[SYM_BYTES + KEM_CT_BYTES], c[KEM_CT_BYTES];
      uint8_t want[32], got[32];
      uint32_t z0[8], z1[8], k0[8], k1[8];
      for (unsigned i = 0; i < 8; i++) { uint32_t z = rnd() ^ (rnd() << 16); z0[i] = rnd() ^ (rnd() << 16); z1[i] = z ^ z0[i];
                                          for (unsigned b = 0; b < 4; b++) in[4 * i + b] = (uint8_t)(z >> (8 * b)); }
      for (unsigned i = 0; i < KEM_CT_BYTES; i++) c[i] = in[SYM_BYTES + i] = (uint8_t)rnd();
      shake256(want, 32, in, sizeof in);
      km_j(k0, k1, z0, z1, c, &rng);
      for (unsigned i = 0; i < 8; i++) for (unsigned b = 0; b < 4; b++) got[4 * i + b] = (uint8_t)((k0[i] ^ k1[i]) >> (8 * b));
      if (memcmp(want, got, 32)) jbad++;
    }
    printf("masked J(z || c): SHAKE256 of 800 bytes, 20 random z, c and splits: %s\n", jbad ? "FAIL" : "pass");
    bad += jbad;
  }

  /* 3 */
  if (argc > 1) {
    FILE *f = fopen(argv[1], "rb");
    static uint8_t dk[KEM_DK_BYTES], c[KEM_CT_BYTES], k[32], key[32], key2[32];
    unsigned n = 0, words = 0, nl = 0;
    if (!f) return 2;
    while (fread(dk, 1, KEM_DK_BYTES, f) == KEM_DK_BYTES && fread(c, 1, KEM_CT_BYTES, f) == KEM_CT_BYTES &&
           fread(k, 1, 32, f) == 32) {
      kem_decaps(key2, dk, c);
      if (memcmp(key2, k, 32)) { printf("vector %u: unmasked Decaps differs from the file\n", n); bad++; }
      for (unsigned seed = 1; seed <= 3; seed++) {
        mask_host_seed = 1000 * n + seed;
        if (kem_dk_share_g(dk) || kem_decaps_masked_g(key, c) || memcmp(key, k, 32)) {
          printf("vector %u seed %u: masked Decaps wrong\n", n, seed);
          bad++;
        }
        words = mask_words_used;
      }
      {                                              /* the key stored as shares (kem_dk_split, kem_dk_load_shares) */
        static dks_t sh0, sh1;
        static dkm_t dl;
        static uint8_t pub[KEM_EK_BYTES + SYM_BYTES];
        mask_host_seed = 1000 * n + 7;
        if (kem_dk_split(&sh0, &sh1, pub, dk) || kem_dk_load_shares(&dl, &sh0, &sh1, pub) ||
            kem_decaps_masked(key, &dl, c) || memcmp(key, k, 32)) {
          printf("vector %u: Decaps with the key loaded as shares wrong\n", n);
          bad++;
        }
        nl++;
      }
      n++;
    }
    printf("masked Decaps: %u vectors x 3 mask seeds: %s (random words per Decaps: %u)\n", n, bad ? "FAIL" : "pass", words);
    printf("masked Decaps with the key loaded as shares: %u vectors: %s\n", nl, bad ? "FAIL" : "pass");
  }
  return bad != 0;
}
