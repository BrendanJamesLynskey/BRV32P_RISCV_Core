#!/usr/bin/env python3
"""analyse.py — first look at raw-bit captures from the entropy bench (capture.py output).

  analyse.py CAP_DIR [CAP_DIR ...]

For every div<D>_r<k>.bin (one sample per byte) prints: the ones fraction; two of the ten NIST SP 800-90B non-IID
min-entropy estimators, the most-common-value estimate (section 6.3.1) and the Markov estimate (6.3.3), as written
here from the standard's text (NOT the NIST reference tool, which reports the minimum over all ten, so its figure can
only be lower); the lag-1..8 autocorrelation of the bits; and the same two estimators on the bits folded as the core
folds them (XOR of 4 consecutive samples, zkr_entropy.v FOLD = 4). Restart captures (restart_div*.bin) get the
restart test of section 3.1.4 against the lowest figure of the ordinary captures.
"""
import glob, math, os, re, sys
import numpy as np


def mcv(b):
    L = len(b); p = max(b.sum(), L - b.sum()) / L
    pu = min(1.0, p + 2.576 * math.sqrt(p * (1 - p) / (L - 1)))
    return -math.log2(pu)


def markov(b):
    L = len(b); c1 = int(b.sum()); c0 = L - c1
    a, n = b[:-1], b[1:]
    c00 = int(((a == 0) & (n == 0)).sum()); c01 = int(((a == 0) & (n == 1)).sum())
    c10 = int(((a == 1) & (n == 0)).sum()); c11 = int(((a == 1) & (n == 1)).sum())
    p0, p1 = c0 / L, c1 / L
    p00 = c00 / (c00 + c01); p01 = c01 / (c00 + c01); p10 = c10 / (c10 + c11); p11 = c11 / (c10 + c11)
    cand = [p0 * p00 ** 127, p0 * p01 ** 64 * p10 ** 63, p0 * p01 * p11 ** 126,
            p1 * p10 * p00 ** 126, p1 * p10 ** 64 * p01 ** 63, p1 * p11 ** 127]
    return min(-math.log2(max(cand)) / 128, 1.0)


def autocorr(b, lags=8):
    x = b.astype(float) - b.mean(); v = (x * x).mean()
    return [float((x[:-k] * x[k:]).mean() / v) for k in range(1, lags + 1)]


def fold4(b):
    n = len(b) // 4 * 4
    return (b[:n].reshape(-1, 4).sum(axis=1) & 1).astype(np.uint8)


def main():
    rows = []
    for d in sys.argv[1:]:
        for f in sorted(glob.glob(os.path.join(d, "div*_r*.bin")),
                        key=lambda p: tuple(int(x) for x in re.findall(r"\d+", os.path.basename(p)))):
            div, rep = (int(x) for x in re.findall(r"\d+", os.path.basename(f)))
            b = np.frombuffer(open(f, "rb").read(), dtype=np.uint8)
            fb = fold4(b)
            ac = autocorr(b)
            rows.append((d, div, rep, b.mean(), mcv(b), markov(b), ac, mcv(fb), markov(fb)))
    print("dir div rep ones  H_mcv  H_markov  ac1 ac2 ac3 ac4 ...  | folded: H_mcv H_markov")
    for d, div, rep, ones, hm, hk, ac, fm, fk in rows:
        print(f"{os.path.basename(d)} {div:5d} {rep:2d} {ones:.4f} {hm:.4f} {hk:.4f}  "
              + " ".join(f"{a:+.4f}" for a in ac) + f"  | {fm:.4f} {fk:.4f}")
    hmin = min(min(r[4], r[5]) for r in rows)
    print(f"lowest of the two estimators over all captures: {hmin:.4f} bits per raw sample")
    # health-test cutoffs at a false-positive rate of 2^-20 for that entropy (SP 800-90B 4.4.1 and 4.4.2)
    H = hmin
    rct = 1 + math.ceil(20 / H)
    from math import comb
    p = 2 ** -H; W = 1024; tail = 0.0; c = W
    while c > 0:                         # smallest c with P(X >= c) <= 2^-20, X ~ Bin(W, p)
        t = tail + comb(W, c) * p ** c * (1 - p) ** (W - c)
        if t > 2 ** -20: break
        tail = t; c -= 1
    print(f"health-test cutoffs for H = {H:.4f}: RCT {rct} (built: 41), APT {c + 1} of 1024 (built: 793)")
    rs = sorted(f for d in sys.argv[1:] for f in glob.glob(os.path.join(d, "restart_div*_r*.bin")))
    if rs:
        restart_test(rs, H)


def restart_test(paths, H_I):
    """SP 800-90B section 3.1.4: 1000 x 1000 restart matrix (here 1024 x 1024). The sanity check fails if the most
    common value in any row or column occurs more often than the binomial cutoff for p = 2^-H_I at alpha = 0.01/2048.
    Then the most-common-value and Markov estimates on the row-wise and the column-wise data."""
    from math import comb
    p = 2 ** -H_I; W = 1024; alpha = 0.01 / (2 * W); tail = 0.0; c = W
    while c > 0:
        t = tail + comb(W, c) * p ** c * (1 - p) ** (W - c)
        if t > alpha: break
        tail = t; c -= 1
    cutoff = c + 1                        # a count of cutoff or more fails
    for f in paths:
        m = np.frombuffer(open(f, "rb").read(), dtype=np.uint8).reshape(1024, 1024)
        rmax = np.maximum(m.sum(axis=1), 1024 - m.sum(axis=1)).max()
        cmax = np.maximum(m.sum(axis=0), 1024 - m.sum(axis=0)).max()
        rows, cols = m.reshape(-1), m.T.reshape(-1)
        hr, hc = min(mcv(rows), markov(rows)), min(mcv(cols), markov(cols))
        ident = int((m == m[0]).all(axis=1).sum()) - 1
        col_ones = m.mean(axis=0)
        ext = np.where(np.abs(col_ones - 0.5) > 0.2)[0]   # sample positions after reset that are far from even
        print(f"{os.path.basename(f)}: max row count {rmax}, max column count {cmax}, cutoff {cutoff} -> "
              f"{'PASS' if max(rmax, cmax) < cutoff else 'FAIL'}; H_row {hr:.4f}, H_col {hc:.4f}; rows equal to row 0: "
              f"{ident}; column ones fraction {col_ones.min():.3f}..{col_ones.max():.3f} "
              f"(first 8 columns {' '.join(f'{x:.2f}' for x in col_ones[:8])}); "
              f"columns with ones fraction outside 0.3..0.7: {len(ext)}, the last at sample {ext.max() if len(ext) else '-'}")


if __name__ == "__main__":
    main()
