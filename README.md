# LLVM Vectorisation Hint Pass

A custom out-of-tree LLVM pass that finds innermost loops and attaches `llvm.loop.vectorize.enable` metadata to their latch terminators. The hint tells LLVM's loop vectoriser to skip its cost-model ("is it worth it?") decision. It does not bypass the legality checks ("is it safe?").

This is written as a learning exercise in LLVM's New Pass Manager infrastructure, and is not intended for production-level use.

> **Correction (30 November 2026).** An earlier version of this README credited the 5.26x speedup below to the pass. It came from running LLVM's loop vectoriser: the "without pass" build skipped the vectoriser entirely. A control run with the vectoriser but without the hint was just as fast, and the generated code was identical apart from the metadata. The first version of the pass also only visited top-level loops, so the hint sat on the outer loop, where the vectoriser never looks. That version is kept under the tag `v0-top-level-loops-only`. Details are in `docs/experiment-log.md` and blog posts #12–#14.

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

---

## Benchmark: matrix addition

**Workload:** 1000×1000 matrix addition, 1000 iterations (1 billion floating-point additions). Apple M-series, LLVM 21.1.4. All IR variants compiled to machine code with `clang++ -O0`.

| Variant | Median | Min | Max | Stdev | Runs |
|---|---|---|---|---|---|
| Vectoriser off | 1141 ms | 1135 ms | 1173 ms | 7.37 ms | 30 |
| Vectoriser on, no hint (control) | ~220–237 ms | — | — | — | 3 (30-run measurement pending) |
| Vectoriser on, with hint | 217 ms | 213 ms | 259 ms | 10.53 ms | 30 |
| clang -O3 (reference) | ~140 ms | — | — | — | 1 |

**The vectoriser gives a 5.26x speedup on this loop. The hint adds nothing here:** LLVM already vectorises this loop on its own, and the `matrix_add` IR with and without the hint is identical apart from the metadata.

The assembly shows the vectoriser's effect. Without it, the inner loop emits `fadd s0, s0, s1` (one float at a time). With it, the loop emits `fadd.4s v0, v0, v4` (four floats at once in 128-bit NEON registers), interleaved four times to process 16 elements per iteration.

A hint can only matter on loops the cost model rejects. Testing those (strided access, short trip counts, conditional stores, floating-point reductions) is the next step.

Raw timing data and the analysis script are in `results/raw/` and `scripts/`.

---

## Repository structure

```
benchmarks/matrix_add/   — benchmark source
experiments/             — earlier 1D array experiments
results/
  raw/                   — per-run timing CSVs
  ir/                    — IR artifacts
  assembly/              — assembly artifacts
docs/
  experiment-log.md      — methodology and results log
scripts/
  run_benchmark.sh       — 30-run timing script
  analyse.py             — statistical analysis
MyPass.cpp               — pass source
```

---

## Limitations

- The hint overrides the cost model unconditionally. On loops the cost model rejects, forcing vectorisation can make code slower.
- Without fast-math, LLVM keeps floating-point reductions (e.g. `s += a[i] * b[i]`) in order. The hint counts as permission to reorder them, which can change results. The pass does not yet check for this.
- The earlier 1D array results in `experiments/` used the same flawed baseline (vectoriser off versus vectoriser on with the hint), so they measure the vectoriser too.
