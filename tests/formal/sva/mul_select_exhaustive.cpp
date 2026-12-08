// Every operand pair and every multiply operation of mul_select.sv at the width it was built with (-GW=...):
// counts the inputs where the core's multiply differs from the RISC-V definition. Exit 0 when there are none.
#include "Vmul_select.h"
#include <cstdio>
#include <cstdint>
int main() {
  Vmul_select m;
  const uint64_t n = 1ull << MUL_W;
  uint64_t bad = 0, checked = 0;
  for (unsigned op = 0; op < 4; op++)
    for (uint64_t x = 0; x < n; x++)
      for (uint64_t y = 0; y < n; y++) {
        m.md_op_mem = op; m.rs1_data_mem = x; m.rs2_data_mem = y; m.eval();
        checked++;
        if (!m.ok && bad++ < 5) std::printf("mismatch: op %u x %llx y %llx\n", op, (unsigned long long)x, (unsigned long long)y);
      }
  std::printf("W=%d: %llu inputs checked, %llu mismatches\n", MUL_W, (unsigned long long)checked, (unsigned long long)bad);
  return bad != 0;
}
