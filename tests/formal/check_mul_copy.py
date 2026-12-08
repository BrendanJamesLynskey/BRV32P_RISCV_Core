#!/usr/bin/env python3
"""Check that tests/formal/sva/mul_select.sv still holds the core's multiply expressions.

mul_select.sv proves the core's multiply (operand extension, product, half select) against the RISC-V
definitions at small widths. It holds a copy of four lines of rtl/core/brv32p_core.v with 32 written as W;
this script maps the core's lines to W and requires them in the copy, so a change to the core's multiply
fails here until the proof is updated. Exit 0 when they match, 1 otherwise.
"""
import re, sys, pathlib

root = pathlib.Path(__file__).resolve().parents[2]
core = (root / "rtl/core/brv32p_core.v").read_text()
copy = (root / "tests/formal/sva/mul_select.sv").read_text()
norm = lambda s: re.sub(r"\s+", " ", s).strip()
to_w = [("[65:0]", "[2*W+1:0]"), ("[63:32]", "[2*W-1:W]"), ("[32:0]", "[W:0]"), ("[31:0]", "[W-1:0]"), ("[31]", "[W-1]")]
want = []
for pat in (r"wire signed \[32:0\] mul_a = .*?;", r"wire signed \[32:0\] mul_b = .*?;", r"wire signed \[65:0\] mul_p = .*?;",
            r"wire \[31:0\] mul_result = \(md_op_mem == MD_MUL\) \? mul_p.*?;"):
    m = re.findall(pat, core)
    if len(m) != 1:
        sys.exit(f"FAIL: expected one match of {pat!r} in brv32p_core.v, found {len(m)}")
    line = m[0]
    for a, b in to_w:
        line = line.replace(a, b)
    want.append(norm(line))
have = norm(copy)
missing = [w for w in want if w not in have]
for w in missing:
    print(f"FAIL: mul_select.sv lacks the core's line: {w}")
if missing:
    sys.exit(1)
print("mul_select.sv matches the core's multiply (4 lines)")
