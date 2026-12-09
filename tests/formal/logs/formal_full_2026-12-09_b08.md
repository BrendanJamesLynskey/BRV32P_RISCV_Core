# Brief 08 runs of formal-full.yml (9 Dec 2026), shards selected with the input "only"

## liveness at its derived horizon (check step 41, sby depth 42, MAXWAIT 3)

Run 48372914415, commit 51c26b48c23f229b65df22f37ac1e16256e917cb (branch formal08-liveness).

Depth is the sby file's (riscv-formal adds one step to the checks.cfg depth). Time is sby's wall clock on a
GitHub ubuntu-24.04 runner; TIMEOUT means the check was stopped by its shard's time limit (not finished at that depth).

| Check | Depth | Result | Time (s) | Last sby summary |
|---|---|---|---|---|
| liveness_ch0 | 42 | PASS | 204 | engine_0 (smtbmc boolector) returned pass |

Totals: 1 checks; PASS 1; 
Shards run: liveness

## The caches at their built sizes, valid and LRU memories mapped (cache_built_mapped.sby)

Run 48373809987, commit cdec380d8f5f7942ae42592fa141ae288c11263c (branch formal08-liveness).

Depth is the sby file's (riscv-formal adds one step to the checks.cfg depth). Time is sby's wall clock on a
GitHub ubuntu-24.04 runner; TIMEOUT means the check was stopped by its shard's time limit (not finished at that depth).

| Check | Depth | Result | Time (s) | Last sby summary |
|---|---|---|---|---|
| cache_built_mapped_fi256b | 4 | PASS | 36 | successful proof by k-induction. |
| cache_built_mapped_fi256br | 4 | PASS | 1394 | successful proof by k-induction. |
| cache_built_mapped_fi256y | 4 | PASS | 34 | successful proof by k-induction. |
| cache_built_mapped_vd64 | 1 | PASS | 2 | successful proof by k-induction. |
| cache_built_mapped_vi256 | 1 | PASS | 43 | successful proof by k-induction. |

Totals: 5 checks; PASS 5; 
