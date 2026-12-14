#!/usr/bin/env bash
# build.sh — build the board's KEM program: fpga/kem/build.sh [ref|ext|ext64|ref_masked|ext_masked ...]   (default: ref ext)
#   -> fpga/kem/build/kem_<be>.elf, .hex   (the SRAM's initial image; the board build and sim.sh read the .hex)
# ref: the reference arithmetic (tests/bench/mlkem.c); ext: the Xbrvdsp kernels (mlkem_x.c, -DMLKEM_EXT).
# Keccak: the fastest build's (bit-interleaved lanes with Zbkb, the permutation in the scheduled assembly that
# tests/bench/gen_keccak_asm.py writes: run_kem.sh's KECCAK=bi_zbkb, REQ-PERF-3); ext64 is the Xbrvdsp build with
# the older 64-bit-lane Keccak (the build of the 30 Nov and 1 Dec 2026 board runs).
# *_masked: Decaps through the first-order masked path (tests/bench/mlkem_masked.inc, -DKEM_MASKED), the masks seeded
# from the core's Zkr entropy source (not the lockstep build's constant), the key split into shares after KeyGen.
# KECCAK=kc: the permutation through the Keccak instruction (keccak.c -DKECCAK_KC, gen_keccak_kc_asm.py)
#   -> kem_<be>_kc.*; the default (KECCAK=bi_zbkb) is the build described above. Board figures are for that default.
# Same sources, flags and link script as tests/bench/run_kem.sh and board/sw/build.sh (128 KB SRAM).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
BENCH="$ROOT/tests/bench"
CROSS="${CROSS:-riscv64-unknown-elf-}"
MARCH="${MARCH:-rv32imc_zicsr}"
MARCH_ZK="${MARCH}_zbkb_zbkc_zbkx_zknh_zkne_zknd"
B="$HERE/build"; mkdir -p "$B"
python3 "$BENCH/gen_data.py" > "$B/bench_data.h"
python3 "$BENCH/gen_kem.py" > "$B/kem_data.h"
CFLAGS=(-O2 -falign-loops=4 -mabi=ilp32 -mcmodel=medany -ffreestanding -I "$B" -I "$BENCH")
"${CROSS}gcc" "${CFLAGS[@]}" -march="$MARCH_ZK" -c "$BENCH/mlkem_x.c" -o "$B/mlkem_x.o"
"${CROSS}gcc" "${CFLAGS[@]}" -march="$MARCH_ZK" -c "$BENCH/mlkem_x_acc.c" -o "$B/mlkem_x_acc.o"
"${CROSS}gcc" "${CFLAGS[@]}" -march="$MARCH" -c "$BENCH/keccak.c" -o "$B/keccak.o"
"${CROSS}gcc" "${CFLAGS[@]}" -DKECCAK_BI_ZBKB -DKECCAK_ASM -march="$MARCH_ZK" -c "$BENCH/keccak.c" -o "$B/keccak_bi_zbkb.o"
python3 "$BENCH/gen_keccak_asm.py" > "$B/keccak_bi_asm.S"
"${CROSS}gcc" -march="$MARCH_ZK" -mabi=ilp32 -c "$B/keccak_bi_asm.S" -o "$B/keccak_bi_asm.o"
KECCAK="${KECCAK:-bi_zbkb}"; ktag=""; kdef=("$B/keccak_bi_zbkb.o" "$B/keccak_bi_asm.o")
case "$KECCAK" in
  bi_zbkb) ;;
  kc) ktag="_kc"; kdef=("$B/keccak_kc.o" "$B/keccak_kc_asm.o")
      "${CROSS}gcc" "${CFLAGS[@]}" -DKECCAK_KC -march="$MARCH" -c "$BENCH/keccak.c" -o "$B/keccak_kc.o"
      python3 "$BENCH/gen_keccak_kc_asm.py" > "$B/keccak_kc_asm.S"
      "${CROSS}gcc" -march="$MARCH" -mabi=ilp32 -c "$B/keccak_kc_asm.S" -o "$B/keccak_kc_asm.o" ;;
  *) echo "unknown KECCAK: $KECCAK (bi_zbkb or kc)"; exit 2 ;;
esac
backends=("$@"); [ ${#backends[@]} -eq 0 ] && backends=(ref ext)
for be in "${backends[@]}"; do
  kobjs=("${kdef[@]}"); mdefs=()
  case "$be" in
    ref|ref_masked) srcs=("$BENCH/mlkem.c"); defs=() ;;
    ext|ext_masked) srcs=("$B/mlkem_x.o" "$B/mlkem_x_acc.o"); defs=(-DMLKEM_EXT) ;;
    ext64) srcs=("$B/mlkem_x.o" "$B/mlkem_x_acc.o"); defs=(-DMLKEM_EXT -DKEM_KECCAK64); kobjs=("$B/keccak.o") ;;
    *) echo "unknown back end: $be (ref, ext, ext64, ref_masked or ext_masked)"; exit 2 ;;
  esac
  case "$be" in *_masked) mdefs=(-DKEM_MASKED) ;; esac
  elf="$B/kem_$be$ktag.elf"
  "${CROSS}gcc" "${CFLAGS[@]}" "${defs[@]}" "${mdefs[@]}" -march="$MARCH" -static -nostdlib -nostartfiles -T "$ROOT/board/sw/link_board.ld" \
    "$BENCH/crt.S" "$HERE/kem_board.c" "${kobjs[@]}" "$BENCH/mlkem_kem.c" "${srcs[@]}" -o "$elf"
  if [ ${#mdefs[@]} -gt 0 ]; then   # the separated build, as run_kem.sh checks it
    for f in keccak_masked_round decode_bit_acc interval_bit_acc cbd_acc km_absorb km_squeeze km_rnd_fill km_select km_xorw km_refq cbd_poly; do
      "${CROSS}nm" "$elf" | grep -q " T $f\$" || { echo "kem_$be: $f missing: not the separated build"; exit 1; }
    done
  fi
  "${CROSS}objcopy" -O binary "$elf" "$B/kem_$be$ktag.bin"
  python3 "$ROOT/tests/isa/elf2hex.py" "$B/kem_$be$ktag.bin" "$B/kem_$be$ktag.hex"
  "${CROSS}objdump" -d "$elf" > "$B/kem_$be$ktag.dis"
  "${CROSS}size" "$elf"
done
