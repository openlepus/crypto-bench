# Crypto benchmarks

Reproducible password-hash measurements for MoonBit on native ARM64, with QEMU user execution of the same binaries on the same runner. The first workload is SHA-512-crypt with 5,000 rounds, a 48-byte synthetic password and a 16-byte salt. This repository does not change OpenLepus authentication or ship a cryptographic library.

The ARM64 job uses GitHub's `ubuntu-24.04-arm` runner. Its programs execute ARM64 instructions directly on ARM hardware. The runner is a cloud virtual machine, not a router board. The comparison records the CPU, toolchain and C library versions instead of assuming a particular processor.

The [18 December 2026 native ARM64 results](results/2026-12-18/README.md) include raw samples and a same-binary QEMU user comparison. The existing mooncrypt usage measured 5.479 ms natively versus 47.079 ms under QEMU user on that runner; the Core scalar experiment measured 2.566 ms natively.

The follow-up [Core SIMD investigation](results/2026-12-18-core-simd/README.md) reduces its slowdown to a [28-line public byte-shuffle reproduction](repro/shuffle/README.md). On native Neoverse-N2, replacing just two shuffle helpers reduced SHA-512-crypt from 27.097 to 2.878 ms and removed 723,816 regular allocations per calculation.

The [generic Core fallback fix](results/2026-12-18-core-shuffle-fix/README.md) replaces the shuffle's captured callback with direct packing of its selected bytes. An applicable [Core patch and regression tests](patches/README.md) and native ARM64 controls validate the change without editing SHA-512 or the installed SDK.

The [architecture/backend/ISA matrix](results/2026-12-18-backend-matrix/README.md) isolates the affected paths: the pinned LLVM builds on x86-64 and ARM64, plus baseline x86-64 C, retain one closure per shuffle. ARM64 C uses NEON; x86-64 C with SSSE3 enabled also avoids the fallback. This behavior depends on the selected implementation path, rather than ARM64 or LLVM alone.

## What is compared

| Provider | Source |
|---|---|
| `stream` | OpenLepus's existing SHA-512-crypt loop, reusing mooncrypt 0.5.4's Hasher |
| `mooncrypt` | mooncrypt 0.5.4 through the common buffered one-shot adapter |
| `core` | Pinned MoonBit Core's default SHA-512 selection |
| `scalar` | Private copy of the same Core scalar SHA-512, enabled by removing its scalar conditional-compilation guards and omitting SIMD sources |
| `mooncry` | cc06b/mooncry 0.95.0, commit `1d6b7bf3f835b1875d16ae1fc67f65f1fc561d39` |
| `mbhash` | Tigls/mb-hash 0.1.0, commit `f3b307470e0945fb94d99f86ba4b5eebf58c311e` in moonbit-crypto/mb-crypto |
| `musl` | Static C `crypt_r` reference, using the runner's musl package |
| `libxcrypt` | C `crypt_r` reference, using the runner's libxcrypt package |

All buffered MoonBit cases use the same SHA-512-crypt loop. Input and digest conversion costs are included. `stream` is a separate practical baseline because it reuses a Hasher and feeds each component directly. The scalar Core row is an experiment, not an unmodified public selection option.

mb-hash's `digest_bytes` helper drops zero bytes. Its timed adapter instead preserves every byte through the public `digest(Array[UInt])` API and serializes the returned words. The preflight reproduces the byte-helper discrepancy and checks the working adapter.

## Method

The SDK and Core are pinned to `1.0.0-rc2+5c9cb3262-nightly`, with CLI `0.1.20261215`. MoonBit and C measurements use release builds with optimization level 2. The pinned ARM64 SDK does not enable LLVM code generation, so an x86-64 job cross-compiles the ARM64 object. The ARM64 job links it with the matching SDK runtime and runs the result directly. Upstream snapshots are downloaded at fixed revisions and verified by SHA-256 before source staging. Sources and generated binaries stay in a temporary directory.

Each provider starts in a fresh process for each of 16 rounds, with six calculations per process. The first calculation and the five subsequent calculations are summarized separately. Provider order rotates, then reverses. Every timed result must match an existing synthetic OpenSSL-generated password record. Separate preflight checks cover the SHA-512 `abc` digest, binary messages across padding and block boundaries, and a second password vector.

Timing includes the complete SHA-512-crypt calculation and final encoding. It excludes process startup, Basic Auth, files, HTTP and TLS. C timings also include the final string comparison. First-call samples do not imply cold hardware caches. Quantiles use nearest rank: 16 first-call and 80 subsequent samples per provider and execution mode. P95 with 16 first-call samples is the largest observation.

The runner first executes each binary directly, then executes the same binaries through `qemu-aarch64 -cpu cortex-a57`. Binary checksums are recorded before and after each series. Dynamic libraries and CPU feature selection can still affect paths; this comparison does not isolate every difference between full-system emulation and native hardware. It also cannot predict router-SoC timing.

## Run

Use **Actions → ARM64 password hashes** to inspect a run or dispatch a new one after the workflow reaches the default branch. A pull request changing the benchmark also runs it. Each run publishes an environment record, correctness logs, binary checksums, raw CSV and p50/p95 tables in the `arm64-password-hashes` artifact, retained for 14 days.

For manual reproduction, install the pinned x86-64 SDK, set `MOON_HOME` and put its `bin` directory on `PATH`. From the repository root, choose a fresh absolute output directory and emit the ARM64 object:

```sh
moon run tools/compiler.mbtx --target llvm -- install /tmp/crypt-moonc
CRYPT_LLVM_TARGET=aarch64-unknown-linux-gnu CRYPT_EMIT_OBJECT=1 CRYPT_MOONC=/tmp/crypt-moonc moon run tests/crypt/prepare.mbtx -- /tmp/crypt-build
```

Copy `/tmp/crypt-build/cryptbench.o` to `/tmp/crypt-bench/cryptbench.o` on ARM64. On that machine, install the matching ARM64 SDK, Clang/LLD/LLVM tools, libcrypt development headers, musl tools and QEMU user. Set its `MOON_HOME` and `PATH`, then link and measure from this checkout:

```sh
moon run tests/crypt/link.mbtx -- /tmp/crypt-bench
moon run tests/crypt/measure.mbtx -- /tmp/crypt-bench native 16
moon run tests/crypt/measure.mbtx -- /tmp/crypt-bench qemu 16
```

For a local x86-64 smoke check without musl tools, set `CRYPT_SKIP_MUSL=1` while preparing and pass an explicit provider list excluding `musl` to the measurement script. Native and emulated results should only be compared when they come from the same machine and binaries.

## Provenance

The password loop and initial harness were extracted from OpenLepus's local performance investigation, following [OpenLepus #166](https://github.com/openlepus/openlepus/issues/166). [OpenLepus #173](https://github.com/openlepus/openlepus/issues/173) tracks the request for native ARM64 evidence. Only synthetic test credentials are used. Code in this repository is Apache-2.0; downloaded dependencies retain their own licenses.
