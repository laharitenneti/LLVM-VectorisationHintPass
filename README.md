# LLVM Vectorisation Hint Pass

A custom out-of-tree LLVM pass that finds innermost loops and attaches `llvm.loop.vectorize.enable` metadata to their latch terminators. The hint tells LLVM's loop vectoriser to skip its cost-model ("is it worth it?") decision. It does not bypass the legality checks ("is it safe?").

This is written as a learning exercise in LLVM's New Pass Manager infrastructure, and is not intended for production-level use.

> **Correction (30 November 2026).** An earlier version of this README credited a 5.26x speedup to the pass. It came from running LLVM's loop vectoriser: the "without pass" build skipped the vectoriser entirely. A control run with the vectoriser but without the hint was just as fast, and the generated code was identical apart from the metadata. The first version of the pass also only visited top-level loops, so the hint sat on the outer loop, where the vectoriser never looks. That version is kept under the tag `v0-top-level-loops-only`. Details are in `docs/experiment-log.md` and in [LLVM #14](https://dev.to/lahari_tenneti_4a8a082e9c/llvm-14-correction-controls-a-bug-fix-and-a-speedup-that-wasnt-43i1).

---

## What it does

The pass uses `LoopAnalysis` to visit every loop in a function and keeps only innermost loops, since that is where the loop vectoriser works. For each one, it builds a self-referential `MDNode` carrying the vectorisation hint, merges it with any existing loop metadata, and attaches it to the latch branch instruction.

It skips loops that:
- have no single latch, or whose latch doesn't end in a branch;
- already carry a vectorisation directive (a programmer's `#pragma clang loop`, or an earlier run of this pass).

The vectoriser still decides how to vectorise a loop (width, interleaving), and still refuses loops it can't vectorise safely.

---

## Build

Requires LLVM 21+ and CMake 3.15+.

```bash
mkdir build && cd build
cmake -G Ninja -DLLVM_DIR=$(llvm-config --cmakedir) ..
ninja
```

---

## Usage

```bash
# 1. Compile to raw IR
clang++ -S -emit-llvm -O0 -Xclang -disable-O0-optnone -fno-discard-value-names input.cpp -o raw.ll

# 2. Canonicalise
opt -passes='mem2reg,loop-simplify,loop-rotate' raw.ll -S -o canonical.ll

# 3. Run the pass and vectoriser
opt -load-pass-plugin=./build/libMyPass.so -passes="my-pass,loop-vectorize" -S canonical.ll -o vectorized.ll

# 4. Compile to binary
clang++ -O0 vectorized.ll -o output
```

To see why the vectoriser did or didn't vectorise a loop, add `-pass-remarks=loop-vectorize -pass-remarks-missed=loop-vectorize` to step 3.

---

## Benchmarks

All results on Apple M-series, LLVM 21.1.4, 30 runs per variant after one warm-up run. Each benchmark compares three builds of the same IR:
- **Vectoriser off:** no `loop-vectorize`
- **Vectoriser on, no hint:** the control
- **Vectoriser on, with hint:** this pass, then `loop-vectorize`

### Matrix addition

**Workload:** 1000×1000 matrix addition, 1000 iterations (1 billion floating-point additions). Binaries built from IR with `clang++ -O0`.

| Variant | Median | Min | Max | Stdev |
|---|---|---|---|---|
| Vectoriser off | 1138 ms | 1132 ms | 1157 ms | 5.21 ms |
| Vectoriser on, no hint | 216 ms | 209 ms | 222 ms | 2.91 ms |
| Vectoriser on, with hint | 216.5 ms | 213 ms | 398 ms | 33.95 ms |

**The vectoriser gives a 5.27x speedup. The hint adds nothing (1.00x):** LLVM already vectorises this loop on its own, and the `matrix_add` IR with and without the hint is identical apart from the metadata. (The 398 ms is a single outlier run.)

The assembly shows the vectoriser's effect. Without it, the inner loop emits `fadd s0, s0, s1` (one float at a time). With it, the loop emits `fadd.4s v0, v0, v4` (four floats at once in 128-bit NEON registers), interleaved four times to process 16 elements per iteration.

### Strided loop (stride 8)

**Workload:** `C[i*8] = A[i*8] + B[i*8]`, N = 200000, 1000 iterations.

Without the hint, LLVM declines this loop ("the cost-model indicates that vectorization is not beneficial"). With the hint, it vectorises it at width 2.

| Variant | Back end | Median | Stdev |
|---|---|---|---|
| Vectoriser off | `clang++ -O0` | 375 ms | 4.90 ms |
| Vectoriser on, no hint | `clang++ -O0` | 375.5 ms | 25.04 ms |
| Vectoriser on, with hint | `clang++ -O0` | 318 ms | 8.67 ms |
| Vectoriser off | `clang++ -O3` | 313.5 ms | 22.84 ms |
| Vectoriser on, no hint | `clang++ -O3` | 313.5 ms | 36.74 ms |
| Vectoriser on, with hint | `clang++ -O3` | 317.5 ms | 21.33 ms |

**With `-O0` machine code the hint looks 1.18x faster. With `-O3` it gives nothing (0.99x).** The apparent gain came from poorly optimised scalar code, and LLVM's cost model was right to decline the loop.

Raw timing data is in `results/raw/`, and the full method and remarks are in `docs/experiment-log.md` (Entries 3 to 7).

---

## Repository structure

```
benchmarks/
  matrix_add/            — matrix addition benchmark
  strided/               — stride-8 benchmark
experiments/             — earlier 1D array experiments
results/
  raw/                   — matrix add timing CSVs (entry2/ holds the original Oct 2026 data)
  raw/strided/           — strided timings, -O0 back end
  raw/strided_o3/        — strided timings, -O3 back end
  ir/                    — IR artifacts
  assembly/              — assembly artifacts
docs/
  experiment-log.md      — methodology and results log
scripts/
  run_benchmark.sh       — 30-run timing, matrix add
  run_strided.sh         — 30-run timing, strided (-O0)
  run_strided_o3.sh      — 30-run timing, strided (-O3)
  analyse.py             — statistics; usage: python3 scripts/analyse.py [results folder]
MyPass.cpp               — pass source
```

---

## Limitations

- The hint overrides the cost model unconditionally. On the loops tested so far, it either changes nothing or overrides a decision LLVM got right.
- The pass tags every innermost loop, including loops that can never be vectorised (for example, ones containing a function call). With the hint, clang warns that it could not perform the requested transformation.
- Without fast-math, LLVM keeps floating-point reductions (e.g. `s += a[i] * b[i]`) in order. The hint counts as permission to reorder them, which can change results. The pass does not yet check for this.
- Most benchmarks build machine code with `clang++ -O0`, which can make scalar code look slower than it really is. The strided results show why speedups should also be checked with `-O3`.
- All results are from one machine (Apple M-series).
- The earlier 1D array results in `experiments/` used the same flawed baseline (vectoriser off versus vectoriser on with the hint), so they measure the vectoriser too.
