#!/usr/bin/env bash
# build.sh — build the board's KEM program: fpga/kem/build.sh [ref|ext ...]   (default: both)
#   -> fpga/kem/build/kem_<be>.elf, .hex   (the SRAM's initial image; the board build and sim.sh read the .hex)
# ref: the reference arithmetic (tests/bench/mlkem.c); ext: the Xbrvdsp kernels (mlkem_x.c, -DMLKEM_EXT).
# KECCAK=kc: the permutation through the Keccak instruction (keccak.c -DKECCAK_KC, gen_keccak_kc_asm.py)
#   -> kem_<be>_kc.*; the default is the 64-bit-lane C.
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
KECCAK="${KECCAK:-64}"; ktag=""; kobjs=("$B/keccak.o")
case "$KECCAK" in
  64) "${CROSS}gcc" "${CFLAGS[@]}" -march="$MARCH" -c "$BENCH/keccak.c" -o "$B/keccak.o" ;;
  kc) ktag="_kc"; kobjs=("$B/keccak_kc.o" "$B/keccak_kc_asm.o")
      "${CROSS}gcc" "${CFLAGS[@]}" -DKECCAK_KC -march="$MARCH" -c "$BENCH/keccak.c" -o "$B/keccak_kc.o"
      python3 "$BENCH/gen_keccak_kc_asm.py" > "$B/keccak_kc_asm.S"
      "${CROSS}gcc" -march="$MARCH" -mabi=ilp32 -c "$B/keccak_kc_asm.S" -o "$B/keccak_kc_asm.o" ;;
  *) echo "unknown KECCAK: $KECCAK (64 or kc)"; exit 2 ;;
esac
backends=("$@"); [ ${#backends[@]} -eq 0 ] && backends=(ref ext)
for be in "${backends[@]}"; do
  case "$be" in
    ref) srcs=("$BENCH/mlkem.c"); defs=() ;;
    ext) srcs=("$B/mlkem_x.o" "$B/mlkem_x_acc.o"); defs=(-DMLKEM_EXT) ;;
    *) echo "unknown back end: $be (ref or ext)"; exit 2 ;;
  esac
  elf="$B/kem_$be$ktag.elf"
  "${CROSS}gcc" "${CFLAGS[@]}" "${defs[@]}" -march="$MARCH" -static -nostdlib -nostartfiles -T "$ROOT/board/sw/link_board.ld" \
    "$BENCH/crt.S" "$HERE/kem_board.c" "${kobjs[@]}" "$BENCH/mlkem_kem.c" "${srcs[@]}" -o "$elf"
  "${CROSS}objcopy" -O binary "$elf" "$B/kem_$be$ktag.bin"
  python3 "$ROOT/tests/isa/elf2hex.py" "$B/kem_$be$ktag.bin" "$B/kem_$be$ktag.hex"
  "${CROSS}objdump" -d "$elf" > "$B/kem_$be$ktag.dis"
  "${CROSS}size" "$elf"
done
