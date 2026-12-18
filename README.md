# Crypto benchmarks

SHA-512-crypt with 5,000 rounds, a 48-byte synthetic password and 16-byte salt. The tables show native ARM64 execution; QEMU results and full methods remain in the linked reports. All values are subsequent-call nearest-rank quantiles, excluding process startup.

## Original library comparison

[GitHub Actions run 50268591871](https://github.com/openlepus/crypto-bench/actions/runs/50268591871), Neoverse-V3, 16 fresh processes and 80 subsequent samples per provider. [Raw samples](results/2026-12-18/native.csv).

| Provider | Native p50 (ms) |
|---|---:|
| musl `crypt_r` | 4.531 |
| libxcrypt `crypt_r` | 2.111 |
| mooncrypt 0.5.4, streaming | 5.472 |
| mooncrypt 0.5.4, buffered | 5.989 |
| Core scalar control | 2.558 |
| mooncry 0.95.0 | 6.549 |
| mb-hash 0.1.0, binary-safe adapter | 6.425 |
| **Core default** | 41.608 |

**Core default was the outlier:** 41.608 ms versus 2.558 ms for its scalar control. The native result ruled out an emulator-only explanation for that gap.

## How malloc located the problem

A separate [Actions allocation experiment](https://github.com/openlepus/crypto-bench/actions/runs/50271931007) used a `moonbit_malloc` counter and traced 72 `i8x16_shuffle` calls per SHA-512 compression block. The generic fallback captures two vectors and sixteen indices in a callback with a 104-byte payload, excluding its header. Replacing only the alignment/endian helpers removed exactly **723,816 regular allocations** per password calculation: 10,053 blocks × 72 shuffles. A [Core-only recurrence](repro/shuffle/README.md) reproduced one allocation per shuffle, versus none for equivalent lane selection.

The counts locate the expensive fallback path; they do not assign all elapsed time to malloc alone. Closure release and scalar byte reconstruction remain part of that path. [Detailed discovery history](docs/investigation.md).

## Fix

The [Core patch](patches/core-i8x16-shuffle.patch) replaces the captured callback with direct byte selection and packing into two UInt64 words. It preserves the intrinsic annotation, public API, SHA-512 algorithm and 5,000 rounds. The benchmark applies it to a temporary SIMD copy; the installed SDK stays unchanged. [Patch and regression tests](patches/README.md).

## Rerun: patched Core alongside every library

[GitHub Actions run 50293472621](https://github.com/openlepus/crypto-bench/actions/runs/50293472621), **Neoverse-N2**, Ubuntu 24.04 ARM64. Build: Ubuntu 24.04 x86-64, MoonBit/Core `1.0.0-rc2+5c9cb3262-nightly`, CLI `0.1.20261215`, release LLVM optimization level 2, target `aarch64-unknown-linux-gnu`. Native linking and libxcrypt use Clang/LLD 18; musl uses `musl-gcc`. Runtime and C references use `-O2`.

All nine providers reran together: 18 fresh processes each, 90 subsequent samples per row, rotated/reversed order and checked outputs. The original and patched Core rows use the same password loop and compiler settings. Mooncrypt's streaming row reuses its Hasher; buffered MoonBit rows share the one-shot adapter. mb-hash uses its binary-safe UInt API.

| Provider | Native p50 (ms) | Native p95 (ms) |
|---|---:|---:|
| musl `crypt_r` | 4.532 | 4.550 |
| libxcrypt `crypt_r` | 2.305 | 2.326 |
| mooncrypt 0.5.4, streaming | 6.639 | 6.695 |
| mooncrypt 0.5.4, buffered | 7.423 | 7.477 |
| Core scalar control | 3.101 | 3.124 |
| mooncry 0.95.0 | 8.030 | 8.073 |
| mb-hash 0.1.0, binary-safe adapter | 7.876 | 7.940 |
| **Core default** | 49.524 | 49.830 |
| **Core patched** | 2.857 | 2.880 |

**Core: 49.524 → 2.857 ms, 17.33× faster in the same run.** Use this matched comparison for the improvement; do not divide values across the two different runner CPUs. [Raw samples, versions, correctness logs and hashes](results/2026-12-18-all-libraries-patched/README.md).

## Reproduce

```sh
gh workflow run crypt.yml --ref main
```

This builds all providers, including `core` and `patched`, then runs native ARM64 and same-binary QEMU comparisons. [Manual commands and adapter details](docs/investigation.md#run).

## Affected environments

The [Actions target/backend/ISA matrix](https://github.com/openlepus/crypto-bench/actions/runs/50285108605) uses the same pinned MoonBit/Core and CLI above. Every MoonBit build is `--release`; C uses **Clang 18.1.3**, with matching runtime objects compiled at `-O2` and the system allocator.

| Target / MoonBit backend | Compiler options | Allocation-heavy shuffle fallback? |
|---|---|---|
| `x86_64-unknown-linux-gnu` / LLVM | `-llvm-opt 2`, default CPU/features | **Yes** |
| `aarch64-unknown-linux-gnu` / LLVM | `-llvm-opt 2`, default CPU/features | **Yes** |
| x86-64 Linux / C (`native`) | Clang `-O2`, default ISA without SSSE3 | **Yes** |
| x86-64 Linux / C (`native`) | Clang `-O2 -mssse3` | No: native shuffle |
| ARM64 Linux / C (`native`) | Clang `-O2`, baseline NEON | No: native shuffle |

No LTO or `-march=native` is enabled. Other compiler releases, optimization levels, CPU-feature settings and Wasm/JS performance were not measured. The problem follows fallback selection, not ARM64 or LLVM alone. [Matrix data, exact flags and assembly](results/2026-12-18-backend-matrix/README.md).
