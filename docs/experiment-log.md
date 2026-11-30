# Experiment Log

---

## Entry 1 — Baseline reproduction

**Date:** 2026-10-18
**Git commit:** 692ad2e
**Machine:** Apple M-series (arm64)
**OS:** macOS 26.3.1
**LLVM/Clang version:** Homebrew clang 21.1.4
**Target triple:** arm64-apple-darwin25.3.0

**Benchmark:** 1000×1000 matrix addition, 1000 iterations (1 billion additions)
**Input:** A[i][j] = i + j, B[i][j] = i * j
**Correctness check:** C[500][500] = 251000 ✓ (both variants)

**Pipeline — with pass:**
1. clang++ -S -emit-llvm -O0 -Xclang -disable-O0-optnone -fno-discard-value-names
2. opt -passes='mem2reg,loop-simplify,loop-rotate'
3. opt -load-pass-plugin=./build/libMyPass.so -passes="my-pass,loop-vectorize"
4. clang++ -O0 → binary

**Pipeline — without pass:**
1. Same steps 1–2
2. clang++ -O0 directly from canonical IR → binary

**Timing (single run):**
- With pass: 227 ms
- Without pass: 1149 ms
- Speedup: ~5.1x

**IR artifacts:** results/ir/
**Assembly artifacts:** results/assembly/

**Notes:**
- Original reported figures were 271ms / 1134ms from an earlier run
- Variation between runs is expected; rigorous multi-run timing is next
- runO3 (clang++ -O3 directly) clocks ~140ms for context

---

## Entry 2 — 30-run statistical benchmark

**Date:** 2026-10-18
**Git commit:** db6ad8b
**Benchmark:** 1000×1000 matrix addition, 1000 iterations (1 billion additions)
**Runs:** 30 per variant
**Correctness check:** C[500][500] = 251000 ✓ (both variants)

**Results:**

| Variant      | Median  | Min     | Max     | Stdev   |
|-------------|---------|---------|---------|---------|
| With pass   | 217 ms  | 213 ms  | 259 ms  | 10.53ms |
| Without pass| 1141 ms | 1135 ms | 1173 ms | 7.37ms  |

**Speedup:** 5.26x faster with pass
**Correction (2026-11-30):** this speedup is the effect of the loop vectoriser, not the hint. "Without pass" also skipped the vectoriser. See Entry 3.
**Runtime reduction:** 81%

**Notes:**
- Run 1 of with-pass was 255ms (likely cache warmup), settled to ~215-220ms after
- Without-pass results highly stable across all 30 runs
- Single-run figures from Entry 1 (227ms / 1149ms) consistent with these medians

---

## Entry 3 — Control: vectoriser without the hint

**Date:** 2026-11-23
**Git commit:** cbb8786 (pass unchanged since Entry 2)
**Machine / OS / LLVM:** as Entry 1
**Benchmark:** as Entry 2

**Why:** Entries 1–2 compared "vectoriser off" against "pass + vectoriser", so two things changed at once. This run isolates the hint.

**Pipeline — control (vectoriser, no hint):**
1. Same steps 1–2 as Entry 1
2. opt -passes='loop-vectorize' -pass-remarks=loop-vectorize -pass-remarks-missed=loop-vectorize
3. clang++ -O0 → binary (runVecNoHint)

**Correctness check:** 251000 ✓

**Timing:**
- First run after compiling: 426 ms (cold; discarded)
- Next three runs: 233, 218, 237 ms
- Compare: with pass 217 ms median (Entry 2), vectoriser off 1141 ms median (Entry 2)

**Vectoriser remarks:**
- Without hint: two loops vectorised (width 4, interleave 4); one loop not vectorised
- With hint: the same two loops vectorised (width 4, interleave 4); the timing loop in main reported "call instruction cannot be vectorized" and "loop not vectorized (Force=true)"

**IR comparison (matrix_add, extracted with llvm-extract):**
Identical apart from one metadata node, !13 = !{!"llvm.loop.vectorize.enable", i1 true}. No difference in the vector code.

**Findings:**
1. The 5.26x in Entry 2 is the effect of running the loop vectoriser. The hint did not change the generated code for this loop.
2. The pass visited only top-level loops (`for (Loop *L : LI)`), so in matrix_add the hint sat on the outer i loop. The vectoriser works on the inner j loop, which it vectorised on its own.
3. The hint is read (Force=true appears), but on loops LLVM already vectorises it changes nothing.

**Next:** fix the pass to tag innermost loops; time a proper three-variant comparison (vectoriser off / on without hint / on with hint) for 30 runs; test loops the cost model rejects.

---

## Entry 4 — Innermost-loop fix

**Date:** 2026-11-30
**Git commit:** 632c325 (previous version tagged v0-top-level-loops-only)

**Changes to MyPass.cpp:**
- Visits every loop with `LI.getLoopsInPreorder()` and tags only `L->isInnermost()` loops
- Skips loops that already carry a vectorise directive (`llvm.loop.vectorize.*` or `llvm.loop.isvectorized`)
- Skips functions with no loops before printing

**Check — matrix_add, run once:**
Innermost loop for.body3 (depth 2) tagged. In main, for.body3 (depth 2) and for.body17 (depth 1, the timing loop) tagged.

**Check — pass run twice (`-passes='my-pass,my-pass'`):**
The second run skipped every loop: "Already has a vectorize directive; skipping".

**Not yet done:** 30-run three-variant timing for matrix_add; the other kernels (strided, short trip count, conditional store, float reduction).
