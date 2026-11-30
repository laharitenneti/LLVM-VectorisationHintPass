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
**Runtime reduction:** 81%

**Correction (2026-11-30):** this speedup is the effect of the loop vectoriser, not the hint. "Without pass" also skipped the vectoriser. See Entries 3 and 5.

**Notes:**
- Run 1 of with-pass was 255ms (likely cache warmup), settled to ~215-220ms after
- Without-pass results highly stable across all 30 runs
- Single-run figures from Entry 1 (227ms / 1149ms) consistent with these medians
- Raw data from this entry is kept in results/raw/entry2/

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

---

## Entry 5 — Matrix add, 30 runs with the control

**Date:** 2026-11-30
**Git commit:** 910c50c (pass as in Entry 4)
**Machine / OS / LLVM:** as Entry 1
**Pipeline:** as Entry 1 for "off" and "with hint"; as Entry 3 for "no hint". All binaries built from IR with clang++ -O0.
**Method:** scripts/run_benchmark.sh (one warm-up run of each binary, then 30 runs; each run executes the three binaries in the same order), scripts/analyse.py
**Correctness check:** 251000 ✓ (all three)

| Variant | Median | Min | Max | Stdev |
|---|---|---|---|---|
| Vectoriser off | 1138 ms | 1132 ms | 1157 ms | 5.21 ms |
| Vectoriser on, no hint | 216 ms | 209 ms | 222 ms | 2.91 ms |
| Vectoriser on, with hint | 216.5 ms | 213 ms | 398 ms | 33.95 ms |

**Vectoriser effect:** 5.27x. **Hint effect:** 1.00x.

**Notes:**
- One outlier in the hint runs (run 4, 398 ms) inflates the stdev; the median is unaffected.
- Confirms Entry 3 with 30 runs: the speedup is the vectoriser's. LLVM already vectorises this loop, so the hint adds nothing.

---

## Entry 6 — Strided kernel (stride 8), old pipeline

**Date:** 2026-11-30
**Git commit:** 82f8bac (pass as in Entry 4)
**Machine / OS / LLVM:** as Entry 1
**Benchmark:** benchmarks/strided/strided.cpp, C[i*8] = A[i*8] + B[i*8], N = 200000, 1000 repetitions
**Pipeline:** as Entry 5 (clang++ -O0 from IR); binaries runStridedOff, runStridedNoHint, runStridedHint
**Method:** scripts/run_strided.sh (one warm-up run each, then 30 runs), scripts/analyse.py results/raw/strided
**Correctness check:** C[8000] = 6 ✓ (all three). Note: this checks a single element only.

**Vectoriser remarks for strided_add:**
- No hint: "the cost-model indicates that vectorization is not beneficial"
- With hint: "vectorized loop (vectorization width: 2, interleaved count: 1)"

| Variant | Median | Min | Max | Stdev |
|---|---|---|---|---|
| Vectoriser off | 375 ms | 363 ms | 381 ms | 4.90 ms |
| Vectoriser on, no hint | 375.5 ms | 364 ms | 497 ms | 25.04 ms |
| Vectoriser on, with hint | 318 ms | 303 ms | 342 ms | 8.67 ms |

**Vectoriser effect:** 1.00x (LLVM declined the loop, so "off" and "no hint" run the same scalar code). **Hint effect:** 1.18x.

**Notes:**
- First loop where the hint changed the generated code: it overrode the cost model's "not beneficial".
- Binaries built from IR with clang++ -O0, so the scalar code is unoptimised. Checked in Entry 7.

---

## Entry 7 — Strided kernel, same IR built with -O3

**Date:** 2026-11-30
**Git commit:** 82f8bac
**Machine / OS / LLVM:** as Entry 1

**Builds:**
- Off: clang++ -O3 -fno-vectorize -fno-slp-vectorize strided_canonical.ll → runStridedOffO3
- No hint: clang++ -O3 strided_nohint.ll → runStridedNoHintO3 (remark: "the cost-model indicates that vectorization is not beneficial")
- With hint: clang++ -O3 strided_hint.ll → runStridedHintO3 (strided_add already vectorised, width 2)

**Method:** scripts/run_strided_o3.sh (one warm-up run each, then 30 runs), scripts/analyse.py results/raw/strided_o3
**Correctness check:** C[8000] = 6 ✓ (all three). Single element only, as in Entry 6.

| Variant | Median | Min | Max | Stdev |
|---|---|---|---|---|
| Vectoriser off | 313.5 ms | 283 ms | 388 ms | 22.84 ms |
| Vectoriser on, no hint | 313.5 ms | 289 ms | 494 ms | 36.74 ms |
| Vectoriser on, with hint | 317.5 ms | 287 ms | 383 ms | 21.33 ms |

**Hint effect:** 0.99x (4 ms, within the spread).

**Findings:**
1. At -O3 the scalar loop (about 314 ms) is as fast as the forced vector loop. The 1.18x in Entry 6 came from poor -O0 code, not from vectorisation.
2. LLVM's cost model was right to decline this loop.
3. With the hint, clang warns "loop not vectorized: the optimizer was unable to perform the requested transformation" for the timing loop in main (it contains a call). Tagging every innermost loop causes warnings for loops that can never be vectorised.

**Notes:**
- Spread is much larger than in Entry 6 (stdev above 20 ms for all three), so the machine was noisier during this run. The medians are close enough that the conclusion holds.
- The run script executes the binaries in the same order every run (hint, off, no hint). Rotating the order would spread any drift more evenly.

---

## Summary so far (2026-11-30)

| Test | Hint effect | What it means |
|---|---|---|
| Matrix add, -O0 back end (Entry 5) | 1.00x | LLVM already vectorises the loop; the 5.27x is the vectoriser's |
| Strided, -O0 back end (Entry 6) | 1.18x | Hint overrode the cost model; looked like a win |
| Strided, -O3 (Entry 7) | 0.99x | With optimised code the win disappears; the cost model was right |

**Not yet tested:** short trip count, conditional store, floating-point reduction; matrix add built with -O3.
