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

## Entry 8: TSVC_2, with and without the hint

**Goal:** look for genuine speed-ups from the hint on a standard benchmark (about 150 loops), instead of only my own tests.

**Machine / OS / LLVM:** as Entry 1

**Builds:** (TSVC_2 from UoB-HPC, all clang -O3 -fstrict-aliasing -march=native)
- No hint: tsvc_vec_default (TSVC's normal build)
- With hint: tsvc_hint_default (same flags plus -fpass-plugin=build/libMyPass.so)
- Fast-math: tsvc_vec_relaxed (TSVC's own build). Used as a check, because the hint also lets the vectoriser reorder floating-point sums

**Method:** ran no hint and with hint twice each (round 1 and round 2), plus fast-math once. both_rounds.py compares them. A loop only counts if it is more than 10% faster or slower in both rounds. For each loop that counts, I checked the vectoriser remarks with and without the hint.

**Correctness check:** TSVC prints a checksum per loop. Same checksum with and without the hint for all real wins and losses below. Most of the fast-math-like loops changed checksum.

| Group | Loops | Hint effect (round 1 / round 2) |
|---|---|---|
| Real wins | s253, s272, s278, s128, s274, s491, s351 | 1.51x/1.50x, 1.39x/1.23x, 1.34x/1.33x, 1.27x/1.29x, 1.28x/1.24x, 1.17x/1.25x, 1.18x/1.18x |
| Real losses | s2101, s441, s2710 | 0.79x/0.77x, 0.75x/0.83x, 0.86x/0.88x |
| Same as fast-math | vsumr, vdotr, s311, s312, s313, s317, s319 | speed-up matches fast-math |
| Noise | about 38 loops | faster in one round, slower in the other (e.g. vas 0.61x then 1.64x) |

**Hint effect:** 1.17x to 1.51x on 7 loops, 0.75x to 0.88x on 3 loops, nothing real on the rest.

**Findings:**
- For all 10 real wins and losses, the remark without the hint is "vectorization is not beneficial", and with the hint "vectorized loop" (width 4, width 2 for s351). So the hint changed the decision exactly where the cost model said no. It was too cautious for 7 loops and right for 3.
- s173 looked like a win, but gets the same decision (width 4, interleave 4) both ways, so it is noise.
- The fast-math-like loops are sums. The hint let them be reordered, like -ffast-math, which is not a new effect and changes the result slightly.
- Code: s253 and s272 have an if with one small path, and in TSVC's data that if is always true (s253: a = 1 vs b = 0.000001; s272: e = 2 vs t = 1). s441 has a three-way if, and s2710 has nested ifs (four paths). s2101 reads the diagonal aa[i][i], so its data is not side by side (like Entry 6/7).
- All these ifs are perfectly predictable in TSVC's data, so branch prediction does not explain the wins and losses.
- Only 2 rounds, so the exact numbers are rough.

## Entry 9: how much of the loop goes into the if

**Goal:** check whether the hint stops paying when fewer elements go into the if (s253's loop body, one variable changed).

**Machine / OS / LLVM:** as Entry 1

**Builds:** (benchmarks/branchfrac/branchfrac.cpp, N = 200000, 1000 repetitions. The if checks m[i], and the first pct% of elements pass, kept in one block so the branch is easy to predict)
- Off: clang++ -O3 -fno-vectorize branchfrac.cpp → runFracOff
- No hint: clang++ -O3 branchfrac.cpp → runFracNoHint (remark on the if loop: "the cost-model indicates that vectorization is not beneficial")
- With hint: clang++ -O3 -fpass-plugin=build/libMyPass.so branchfrac.cpp → runFracHint (remark: "vectorized loop (vectorization width: 4, interleaved count: 1)")

**Method:** scripts/run_branchfrac.sh (pct = 0, 25, 50, 75, 100; one warm-up run each, then 30 runs), scripts/analyse_branchfrac.py (medians)

**Correctness check:** check value (c[N/2]) the same for all three builds (1001 at 100%, 1 at 0%) ✓

| % into the if | Off | No hint | With hint | Hint effect |
|---|---|---|---|---|
| 0% | 99 ms | 98 ms | 65 ms | 1.51x |
| 25% | 111 ms | 113 ms | 74 ms | 1.53x |
| 50% | 129 ms | 127.5 ms | 80 ms | 1.59x |
| 75% | 145 ms | 144 ms | 89.5 ms | 1.61x |
| 100% | 160 ms | 160 ms | 97 ms | 1.65x |

**Hint effect:** 1.51x to 1.65x at every percentage.

**Findings:**
- The hint wins at every percentage, even 0%. For a loop with one small path in the if, the cost model's "not beneficial" is wrong whatever the data is.
- I expected it to lose at low percentages, because the vector code computes the if's work for all 4 lanes and throws away what is not needed. It does not lose, because that work is tiny here (one multiply, one subtract), and checking 4 elements at once saves more.
- Off and No hint are the same, so without the hint this loop stays scalar.
- With the hint, the time still goes up with the percentage (65 → 97 ms), but half as fast as scalar (98 → 160 ms).
- So the TSVC losses (s441, s2710) are probably about having more paths with more work each, not about how often the if is taken. Next: the same loop with 1, 2, 3 and 4 paths. Also check the assembly to see how the stores inside the if are done.

---
## Entry 10: how many paths in the if

**Goal:** Entry 9 showed one small path always wins. Check whether more paths (more work thrown away by the vector code) make the hint lose, like s441 and s2710 in TSVC.

**Machine / OS / LLVM:** as Entry 1

**Builds:** (benchmarks/branchpaths/branchpaths.cpp, N = 200000, 1000 repetitions. Four loops with 1, 2, 3 and 4 paths. Each element takes exactly one path, with the elements split into equal sorted blocks like s441. Each path adds a different product of b = 0.5, c = 0.25, d = 0.125 to a[i])
- Off: clang++ -O3 -fno-vectorize branchpaths.cpp → runPathsOff
- No hint: clang++ -O3 branchpaths.cpp → runPathsNoHint (remarks: 1 and 2 paths vectorized anyway; 3 and 4 paths "the cost-model indicates that vectorization is not beneficial")
- With hint: clang++ -O3 -fpass-plugin=build/libMyPass.so branchpaths.cpp → runPathsHint (all four "vectorized loop (vectorization width: 4)")

**Method:** scripts/run_branchpaths.sh (paths = 1 to 4; one warm-up run each, then 30 runs), scripts/analyse_branchpaths.py (medians)

**Correctness check:** a[0] and a[N-1] the same for all three builds (1 path: 126 126, 2: 126 251, 3: 126 63.5, 4: 126 63.5) ✓

| Paths | Off | No hint | With hint | Hint effect |
|---|---|---|---|---|
| 1 | 126 ms | 76 ms | 74 ms | 1.03x |
| 2 | 106 ms | 43 ms | 43 ms | 1.00x |
| 3 | 139 ms | 130 ms | 111 ms | 1.17x |
| 4 | 137 ms | 137 ms | 143.5 ms | 0.95x |

**Hint effect:** none at 1 and 2 paths (already vectorised), 1.17x at 3 paths, 0.95x at 4 paths.

**Findings:**
- 1 and 2 paths work as a control. The cost model vectorises them anyway, and the hint changes nothing.
- The cost model refuses both 3 and 4 paths. Forcing it pays at 3 paths and loses at 4, so the real break-even is between 3 and 4 paths and the cost model gives up one path too early here.
- This supports the idea from Entry 9: the more paths the vector code computes and throws away, the less forcing vectorisation is worth.
- It does not match s441 though. My 3-path loop is almost s441's body, but it wins 1.17x here while s441 lost (0.75x to 0.83x). Differences: s441 compares floats (d[i] < 0, d[i] == 0) and mine compares ints, and TSVC's arrays (32000 elements) fit in cache while mine (200000) do not. Next: change these one at a time.
---
## Entry 11: why s441 loses (compare type vs array size)

**Goal:** my 3-path loop (Entry 10) won 1.17x but s441, with almost the same body, lost in TSVC. Test the two differences: int vs float comparison, and array size (TSVC's 32000 elements fit in cache, my 200000 do not).

**Machine / OS / LLVM:** as Entry 1

**Builds:** (benchmarks/s441like/s441like.cpp. Two 3-path loops with the same work in each path: paths3_int compares m[i] == 0 / == 1, paths3_float compares d[i] < 0 / == 0 like s441. Elements split into three sorted blocks. REPS = 200000000 / N so total work is the same at both sizes)
- Off: clang++ -O3 -fno-vectorize, at N = 200000 (big) and -DN=32000 (small) → runS441Off_big / _small
- No hint: clang++ -O3 → runS441NoHint_big / _small (remarks: both loops "the cost-model indicates that vectorization is not beneficial")
- With hint: clang++ -O3 -fpass-plugin=build/libMyPass.so → runS441Hint_big / _small (both loops "vectorized loop (vectorization width: 4, interleaved count: 1)")

**Method:** scripts/run_s441like.sh (2 sizes x 2 compare types x 3 builds; one warm-up run each, then 30 runs), scripts/analyse_s441like.py (medians)

**Correctness check:** a[0] and a[N-1] the same for all three builds (big: 126 63.5, small: 782.25 391.625) ✓

| Size | Compare | Off | No hint | With hint | Hint effect |
|---|---|---|---|---|---|
| 200000 | int | 127.5 ms | 128 ms | 112 ms | 1.14x |
| 200000 | float | 125 ms | 125 ms | 150 ms | 0.83x |
| 32000 | int | 124 ms | 123 ms | 110 ms | 1.12x |
| 32000 | float | 124 ms | 124 ms | 149 ms | 0.83x |

**Hint effect:** 1.12x to 1.14x with int compares, 0.83x with float compares, at both sizes.

**Findings:**
- Array size makes no difference, so cache is not why s441 loses.
- The compare type decides it. With float compares (like s441) the hint loses 0.83x, which matches s441 in TSVC (0.75x to 0.83x). With int compares, the same loop wins.
- The scalar versions (Off, No hint) take the same time with ints or floats. Only the vector version gets slower with floats (112 → 150 ms), so the vectoriser makes worse code for the float compares.
- The cost model says "not beneficial" for both loops, but that is wrong for the int one and right for the float one. It cannot tell them apart.
- Next: look at the assembly of both loops to see what the vector code does differently.
---
## Entry 12: assembly of the s441-like loops

**Goal:** find out why the vector version of paths3_float is slower than paths3_int (Entry 11).

**Machine / OS / LLVM:** as Entry 1

**Method:** clang++ -O3 -fpass-plugin=build/libMyPass.so -S s441like.cpp, then cut out paths3_int and paths3_float with awk (150 and 155 lines).

**Findings:**
- In both loops only the maths is vectorised (one fmla.4s per path, 4 lanes at once). There is no blend (bsl/bif) and no 4-wide store. For each path, every lane is checked with a scalar branch and stored on its own (st1.s {v}[lane]). So per 4 elements: 3 vector computations, 12 lane checks, up to 4 single-lane stores. NEON has no masked store, so LLVM does the stores one lane at a time.
- This explains Entry 9 (more lanes passing, more single-lane stores, so the hint's time goes up with the percentage) and Entry 10 (each extra path adds 4 more checks, and by 4 paths that overhead beats the gain).
- Int version: each lane's m value is copied out of the vector register once (4 copies) and reused for all three paths with plain integer compares.
- Float version: each path builds its own mask (fcmle/fcmlt/fcmeq, mvn, xtn, and) and copies the lanes out again, giving 12 lane copies plus about 8 extra mask instructions per 4 elements. Moving values from vector to normal registers is slow, which is the extra 38 ms (112 → 150 ms).
- The scalar loop does one compare chain and one store per element either way, so it is the same speed for ints and floats.
---

