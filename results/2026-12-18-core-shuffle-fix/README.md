# Core shuffle fallback fix on native ARM64

The proposed [Core patch](../../patches/core-i8x16-shuffle.patch) removes the callback closure from `simd.i8x16_shuffle`'s generic fallback. It directly packs sixteen selected bytes into two UInt64 words, preserving the intrinsic annotation and public API. It changes no SHA-512 source, adds no SHA-specific permutations and requires no forced inlining.

## Evidence

The measurement source is `f4cfc1bc8117285a49108fb54b827637d1fda02e`, in [PR #6](https://github.com/openlepus/crypto-bench/pull/6). The [native ARM64 run](https://github.com/openlepus/crypto-bench/actions/runs/50280980873) cross-compiled with the pinned x86-64 LLVM SDK, then linked and executed directly on GitHub's `ubuntu-24.04-arm` runner, reporting Neoverse-N2. This is a cloud ARM virtual machine, without QEMU in the measured path; it is not a router-SoC measurement. Compiler/Core is `1.0.0-rc2+5c9cb3262-nightly`, CLI `0.1.20261215`, optimization level 2.

Each provider/workload has 48 timing observations from eight processes with six samples each. The starting provider rotates across twelve cases. A separately linked executable records regular `moonbit_malloc` calls and requested payload bytes; six repeated instrumented samples must agree. Instrumented durations are excluded from the timing summary. Array allocations, allocation headers, allocator metadata and peak live memory are outside these counters.

The full [summary](summary.md), [raw samples](samples.csv), [binary checksums](binaries.sha256) and [CPU record](cpu.txt) are retained here. The run's artifact additionally contains full ARM64 disassembly and symbol sizes. See the [benchmark method and commands](../../tests/core-simd/README.md) and [patch application instructions](../../patches/README.md).

## Results

For complete SHA-512-crypt, with the same 48-byte synthetic password, 16-byte salt and 5,000 rounds:

| Provider | p50 ms | p95 ms | Regular allocations | Requested payload bytes |
|---|---:|---:|---:|---:|
| Public stock Core | 27.028 | 27.111 | 728,823 | 75,597,168 |
| Private unchanged SHA-512 and SIMD copies | 27.078 | 27.395 | 728,823 | 75,597,168 |
| Generic shuffle fallback patch | 2.896 | 2.932 | 5,007 | 320,304 |
| Previous SHA-specific helper workaround | 2.871 | 2.898 | 5,007 | 320,304 |
| Core scalar control | 3.115 | 3.138 | 5,007 | 320,304 |

The generic fix is 9.33 times as fast as stock Core on this workload and removes 723,816 regular allocations, requesting 75,276,864 fewer payload bytes. The count equals 10,053 compressed blocks times 72 shuffles per block. Copying and renaming the unchanged SIMD package retains the original behavior, so private package staging does not explain the improvement. The generic patch reaches the previous specialized workaround's performance range and is about 7% faster than the scalar control in this run.

| Minimal recurrence, one million iterations | p50 ms | p95 ms | Regular allocations |
|---|---:|---:|---:|
| Stock shuffle | 31.864 | 32.038 | 1,000,000 |
| Unchanged private SIMD shuffle | 32.177 | 32.356 | 1,000,000 |
| Patched generic shuffle | 0.504 | 0.566 | 0 |
| Equivalent direct lane selection | 0.500 | 0.541 | 0 |

The recurrence uses changing values and consumes a checked checksum. Both unchanged shuffle cases request 104 payload bytes per iteration. The patched recurrence is about 63 times as fast as stock here and reaches the direct-lane control's performance range. For a single 48-byte SHA-512 message, batch p50 falls from 2.684 to 0.291 microseconds and regular allocations fall from 73 to one (the digest).

## Correctness and scope

All 55 SIMD tests, including the two new deterministic regression tests, pass separately on LLVM, Wasm, Wasm-GC and JS. The new cases cover every valid source byte in every destination lane with four byte patterns, plus the two SHA-512 permutations. The patch was also tested in the actual upstream Core checkout at `8b563c62242c4355d387a5471dd5adb74ddabc2e`; the original shuffle source is identical to the pinned SDK. Its 11 SHA-512 tests pass on all four backends. Generated SIMD interfaces retain the same API.

Every benchmark provider checks complete SHA-512 digests for sixteen binary message lengths around padding and block boundaries. Every measured password calculation must match the synthetic OpenSSL-generated SHA-512-crypt record. The recurrence checks its consumed checksum against the equivalent lane loop.

This validates a Core fallback repair for the observed LLVM slowdown. It does not implement native LLVM shuffle lowering, establish SIMD instruction selection or characterize performance on every backend. Wasm and JS were checked for correctness; their performance was not measured. The patch is retained in this independent repository and has not been submitted upstream or integrated into OpenLepus authentication.
