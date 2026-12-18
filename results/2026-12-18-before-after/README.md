# Fresh before/after benchmark

[Run 50290909571](https://github.com/openlepus/crypto-bench/actions/runs/50290909571) passed on source `5d003618de47dbb966d281bdf92294e53fcc76fe`. This reruns the unchanged benchmark before the README reorganization.

- Compile: Ubuntu 24.04 x86-64, MoonBit/Core `1.0.0-rc2+5c9cb3262-nightly`, CLI `0.1.20261215`, release LLVM optimization level 2, target `aarch64-unknown-linux-gnu`.
- Execute: Ubuntu 24.04 ARM64, Neoverse-V3, native GitHub VM without QEMU. Clang/LLD 18 links the matching SDK runtime at `-O2`.
- Compare `stock` with `patched` for the identical SHA-512-crypt workload: 5,000 rounds, 48-byte synthetic password and 16-byte salt. Compare `shuffle` with `shuffle_fixed` for the identical million-iteration recurrence. Each row has 48 uninstrumented timing samples across eight processes, with rotated provider order and checked outputs.

| Workload | Original p50 | Patched p50 | Speedup |
|---|---:|---:|---:|
| SHA-512-crypt | 17.656 ms | 2.143 ms | 8.24× |
| Shuffle, 1,000,000 iterations | 21.922 ms | 0.433 ms | 50.63× |

Regular allocations per password calculation fall from 728,823 to 5,007; the shuffle recurrence falls from one million to zero. Counts and requested regular payload sizes come from a separately instrumented executable; its durations are excluded from the timing summary. Counts exclude arrays, headers, allocator overhead and peak live memory.

The preparation script applies the [exact patch](../../patches/core-i8x16-shuffle.patch) to a temporary SIMD copy, preserving the SHA-512 code and installed SDK. Unchanged private-copy and scalar controls remain in the full results. The workflow's LLVM/Wasm kernel checks and four-backend SIMD tests pass, and every measured checksum, digest batch and password record is checked.

Retained evidence: [full p50/p95 summary](summary.md), [raw CSV](samples.csv), [CPU](cpu.txt), [binary hashes](binaries.sha256), [run metadata](run.json). Full disassembly and symbol sizes are in the run's `core-simd-evidence` artifact. This runner differs from earlier Neoverse-N2 measurements; compare original and patched results within this run.

[Manual reproduction](../../tests/core-simd/README.md) · [Discovery history](../../docs/investigation.md) · [TL;DR](../../README.md)
