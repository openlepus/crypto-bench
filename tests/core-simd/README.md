# Connecting the minimal shuffle reproduction to SHA-512

This experiment tests whether Core's byte-shuffle fallback accounts for the SHA-512 slowdown. It uses only the pinned SDK sources; no community cryptography dependencies are downloaded.

`prepare.mbtx` creates these providers in a fresh temporary module:

| Provider | Change from pinned Core |
|---|---|
| `stock` | Public `crypto/sha512.sum512` |
| `copy` | Private copy of the original scalar and SIMD files, unchanged |
| `align` | Replace only `align64x2` byte shuffle with two UInt64 lane selections |
| `bswap` | Replace only `bswap64x2` byte shuffle with scalar UInt64 byte swaps |
| `both` | Apply both substitutions; retain the SIMD message-schedule structure |
| `scalar` | Select Core's existing scalar implementation, omitting the SIMD file |
| `unpatched` | Unchanged SHA-512 and SIMD sources in private packages; controls for copying/renaming SIMD |
| `patched` | Unchanged SHA-512 importing the private SIMD package with the generic shuffle patch |

The exact original helper text must match before a substitution is applied. Copyright headers and the rest of each SHA-512 implementation are preserved. The `align`, `bswap` and `both` cases are experimental controls. The proposed generic Core fix and regression tests are in [patches](../../patches/README.md).

The driver verifies full digests on binary inputs across padding/block boundaries and checks the existing OpenSSL-generated password record. It measures 1,000 hashes of 48, 128 and 1,024 bytes, and one complete 5,000-round SHA-512-crypt calculation. It also imports the two loops from the independent [minimal reproduction](../../repro/shuffle/README.md), measuring one million iterations each. `shuffle_copy` runs the unchanged recurrence against the unchanged private SIMD package; `shuffle_fixed` runs it against the patched package. Correctness setup and output are outside timing. These are warmed batch measurements, not cold-start measurements.

The same LLVM object is linked twice. `bench` measures time without allocation instrumentation. `bench-count` uses `--wrap=moonbit_malloc` to count regular-object allocation calls and their requested payload sizes. Instrumented durations are retained but excluded from timing summaries. The counts do not include `moonbit_malloc_array`, allocation headers, allocator metadata or peak live memory. Six instrumented samples must have identical counts. The byte-shuffle loop should make one regular allocation per iteration while the equivalent lane loop makes none.

The native ARM64 workflow cross-compiles with the LLVM-enabled x86 SDK, then links and runs directly on the ARM runner. It records CPU information, symbol sizes, full disassembly, normal/instrumented binary checksums and raw CSV. Eight timing rounds rotate the starting provider among twelve cases. Each process produces six samples, giving 48 timing observations per provider/workload. Allocation counts come from a separate process per provider, with six repetitions.

Local x86-64 reproduction, with the pinned SDK selected and Clang/LLD/LLVM tools on `PATH`:

```sh
moon run tools/compiler.mbtx --target llvm -- install /tmp/core-repro-moonc
CRYPT_EMIT_OBJECT=1 CRYPT_MOONC=/tmp/core-repro-moonc moon run tests/core-simd/prepare.mbtx -- /tmp/core-repro
moon run tests/core-simd/link.mbtx -- /tmp/core-repro
moon run tests/core-simd/measure.mbtx -- /tmp/core-repro 8
```

For ARM64, set `CRYPT_LLVM_TARGET=aarch64-unknown-linux-gnu` on the x86 prepare command, transfer `core_repro.o`, and run the link and measure commands on ARM64 with the matching SDK. The `Core SIMD reproduction` workflow implements that sequence. Time and allocation effects should be assessed on the same runner, and numerical results should not be projected onto a router SoC.
