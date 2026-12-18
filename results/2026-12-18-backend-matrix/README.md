# Which architecture/backend combinations retain the shuffle closure?

The allocation-heavy behavior follows the generic Core shuffle fallback. In these pinned builds, LLVM retains it on both architectures, and C retains it on baseline x86-64 without SSSE3. ARM64 C selects the SDK's NEON implementation; enabling SSSE3 on x86-64 C also selects a native implementation and removes the allocation. The issue is therefore neither ARM64-only nor LLVM-only, and ARM64 plus Core alone is not sufficient to predict it.

## Controlled results

[Run 50285108605](https://github.com/openlepus/crypto-bench/actions/runs/50285108605), source `da96333683c23d298119d6ed70209af70be269e0`, passed all three jobs. Compiler/Core is `1.0.0-rc2+5c9cb3262-nightly`, CLI `0.1.20261215`; C uses Clang 18.1.3. LLVM and C use optimization level 2. x86-64 reported Intel Xeon 6975P-C; ARM64 reported Neoverse-N2. Both execute natively on GitHub cloud VMs.

The workload is one million iterations of the unchanged [Core-only recurrence](../../repro/shuffle/align.mbt), with runtime CLI count/seed and checked consumed checksum. Each row has 72 timing samples. Its equivalent direct-lane recurrence is the within-host control. These are separate CPUs, so absolute times across architectures do not measure architecture efficiency.

| Architecture | MoonBit backend / target features | Shuffle p50 ms | Direct lanes p50 ms | Shuffle malloc calls | Lane malloc calls | Allocation-heavy fallback? |
|---|---|---:|---:|---:|---:|---|
| x86-64 | LLVM, generic x86-64 | 9.404 | 0.264 | 1,000,000 | 0 | Yes |
| x86-64 | C, default ISA (no SSSE3 flag) | 8.563 | 0.561 | 1,000,000 | 0 | Yes |
| x86-64 | C, `-mssse3` | 0.528 | 0.533 | 0 | 0 | No |
| ARM64 | LLVM, generic AArch64 | 14.514 | 0.509 | 1,000,000 | 0 | Yes |
| ARM64 | C, baseline NEON | 1.774 | 1.180 | 0 | 0 | No |

The three allocating cases each request 112,000,000 bytes: 104-byte closure payload plus an 8-byte object header per iteration. These are underlying system `malloc` request sizes, not the regular-payload counter used in the earlier SHA-512 experiment. The ARM64 C shuffle still costs more than its direct-lane control, but it does not show the million-closure allocation pathology.

## Why ISA flags change the C result

The generated C includes `moonbit_simd.h`. It maps `Moonbit_simd_i8x16_shuffle` to Core's generated fallback only when the SDK header has not already defined that macro. The pinned header provides an AArch64 NEON implementation and an x86 implementation guarded by `__SSSE3__`. The default x86-64 Clang invocation does not enable that feature, even though the runner CPU supports it. `-mssse3` changes this selection without changing the source kernel or Core.

Disassembly confirms the distinction: the default x86-64 C measured loop calls `malloc(112)` and releases the captured object; the ARM64 C loop uses `tbl` plus vector addition with no allocation call. The x86-64 SSSE3 build specializes this fixed alignment to `palignr` and vector addition, also with no allocation. See the retained [source and assembly excerpts](path-excerpts.txt); complete disassemblies are in the CI artifact. The LLVM paths retain their allocation, corroborated by the independent counter binary.

The allocation-free Core patch repairs fallback execution where no native shuffle implementation is selected. Implementing native LLVM lowering is a separate possible improvement. This matrix does not test all CPU feature settings, compiler versions, other C compilers, Wasm/JS performance or all Core APIs. It does not measure patched-C performance; the earlier ARM64 LLVM report measures the patch's end-to-end SHA-512 effect.

## Removing confounding factors

There is no mooncrypt or other community library, SHA-512, password loop, private SIMD copy, patch or emulator in the measured kernel. Both architecture jobs use the exact same generated C file and SDK SIMD header, verified by matching SHA-256 hashes. Both C compilers report Clang 18.1.3. Only the explicit SSSE3 control adds an ISA flag. Runtime sources, allocator configuration, probe placement and optimization level are held fixed within each host.

Timing and allocation instrumentation use different executables. Counting at `malloc` handles C's inlined regular-object allocator as well as LLVM's out-of-line allocator. Counts cover requests from linked generated/runtime objects, not all allocations inside shared libraries or peak live memory. All six instrumented samples must agree. The normal binaries must report zero counter activity. Binary hashes must match before and after measurement.

Raw samples, p50/p95 tables, environment and hashes are retained under [x86_64](x86_64/summary.md) and [aarch64](aarch64/summary.md). The [method and reproduction commands](../../tests/backend-matrix/README.md) explain cross-generation and native linking. The changing inputs and checksum prevent replacing the loop with an unused constant result.
