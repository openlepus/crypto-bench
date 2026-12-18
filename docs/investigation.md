# Investigation and benchmark details

Discovery history, provider definitions and detailed reproduction methods. See [README](../README.md) for the short before/after result. Run commands below from the repository root.

Reproducible password-hash measurements for MoonBit on native ARM64, with QEMU user execution of the same binaries on the same runner. The first workload is SHA-512-crypt with 5,000 rounds, a 48-byte synthetic password and a 16-byte salt. This repository does not change OpenLepus authentication or ship a cryptographic library.

The ARM64 job uses GitHub's `ubuntu-24.04-arm` runner. Its programs execute ARM64 instructions directly on ARM hardware. The runner is a cloud virtual machine, not a router board. The comparison records the CPU, toolchain and C library versions instead of assuming a particular processor.

## How the issue was discovered and isolated

**1. Start with slow password verification.** OpenLepus's SHA-512-crypt investigation began with the existing mooncrypt-based password calculation. The synthetic workload uses 5,000 rounds, so it repeatedly hashes short messages and magnifies the cost of each hash and update. The round count belongs to this password-record workload; it does not by itself establish a library defect. This repository extracts that calculation so providers can be checked against the same password vectors without HTTP, TLS or device management in the timed path.

**2. Separate library costs from emulation.** The [first comparison](../results/2026-12-18/README.md), introduced in [PR #2](https://github.com/openlepus/crypto-bench/pull/2), measures several MoonBit implementations and C references on native ARM64, then runs the same binaries through QEMU user on the same runner. The existing mooncrypt usage measured 5.479 ms natively versus 47.079 ms under QEMU user. Emulation amplified the cost, but Core's default SHA-512 path was also much slower than its scalar control on native hardware. That second observation motivated a separate investigation; the results do not establish a universal mooncrypt slowdown.

**3. Change one part of Core at a time.** The [causal experiment](../results/2026-12-18-core-simd/README.md) in [PR #4](https://github.com/openlepus/crypto-bench/pull/4) compares unchanged private copies, the scalar implementation, and substitutions for just the alignment and endian-swap helpers. Both helpers call `i8x16_shuffle`; together they perform 72 shuffles per compression block. Replacing both helpers retains the paired-word message schedule while reducing SHA-512-crypt from 27.097 to 2.878 ms on that runner, close to its 3.104 ms scalar control. This narrows the cause to the shuffle route rather than the password loop or SIMD hardware in general.

**4. Reduce the symptom to a small kernel and count allocations.** A [28-line Core-only reproduction](../repro/shuffle/README.md) compares byte selection with equivalent direct UInt64 lane selection in the same changing-value recurrence. Both consume and check their checksum. There is no SHA-512, third-party cryptography or I/O inside the loop. The allocating fallback captures two vectors and sixteen indices in a callback passed to `pack_u8x16_by`. Separate timing and allocation executables connect that small symptom back to the password calculation: 10,053 compression blocks × 72 shuffles account for exactly 723,816 extra regular allocations. ARM64 LLVM disassembly retains the allocation and scalar repacking even though the callbacks are inlined/devirtualized; sixteen source callback evaluations do not imply sixteen retained indirect calls.

**5. Repair the generic fallback and verify the original workload.** [PR #6](https://github.com/openlepus/crypto-bench/pull/6) supplies an applicable [Core patch and regression tests](../patches/README.md). It directly selects and packs the bytes into two UInt64 words, preserving the intrinsic annotation and API without forced inlining or SHA-specific cases. The [native ARM64 validation](../results/2026-12-18-core-shuffle-fix/README.md) measures 27.028 ms for stock Core and 2.896 ms with the patch, versus 3.115 ms for scalar. Regular allocations fall from 728,823 to 5,007. Unchanged private SIMD copies reproduce the original behavior, excluding copying or renaming as the explanation. The patch remains an experiment in this repository; it has not been integrated into OpenLepus authentication or merged into upstream Core.

**6. Identify the affected combinations, including ISA selection.** The [architecture/backend/ISA matrix](../results/2026-12-18-backend-matrix/README.md) in [PR #8](https://github.com/openlepus/crypto-bench/pull/8) removes password hashing, private SIMD packages, patches and emulation. It uses the same Core-only kernel, matching generated C and SDK SIMD header hashes, and an explicit x86 SSSE3 control. In the pinned builds, LLVM on both x86-64 and ARM64 and baseline x86-64 C retain one closure per shuffle. ARM64 C uses the SDK's NEON implementation; x86-64 C with `-mssse3` also selects a native shuffle and allocates nothing in the recurrence. The slow behavior follows the selected fallback path, not architecture or backend alone.

Each linked report retains its own CPU, exact source revision, method and raw samples. Different stages use different runner CPUs and benchmark contexts, so compare controls within a stage rather than treating their absolute times as a single time series. The findings are scoped to the pinned toolchain and measured paths; they do not characterize every Core operation, compiler release or router SoC. Correctness checks cover the exercised vectors and backends, not a cryptographic audit.

## What is compared

| Provider | Source |
|---|---|
| `stream` | OpenLepus's existing SHA-512-crypt loop, reusing mooncrypt 0.5.4's Hasher |
| `mooncrypt` | mooncrypt 0.5.4 through the common buffered one-shot adapter |
| `core` | Pinned MoonBit Core's default SHA-512 selection |
| `scalar` | Private copy of the same Core scalar SHA-512, enabled by removing its scalar conditional-compilation guards and omitting SIMD sources |
| `patched` | Unchanged Core SHA-512 sources importing a private SIMD copy with the generic shuffle fallback patch |
| `mooncry` | cc06b/mooncry 0.95.0, commit `1d6b7bf3f835b1875d16ae1fc67f65f1fc561d39` |
| `mbhash` | Tigls/mb-hash 0.1.0, commit `f3b307470e0945fb94d99f86ba4b5eebf58c311e` in moonbit-crypto/mb-crypto |
| `musl` | Static C `crypt_r` reference, using the runner's musl package |
| `libxcrypt` | C `crypt_r` reference, using the runner's libxcrypt package |

All buffered MoonBit cases use the same SHA-512-crypt loop. Input and digest conversion costs are included. `stream` is a separate practical baseline because it reuses a Hasher and feeds each component directly. The scalar Core row is an experiment, not an unmodified public selection option.

mb-hash's `digest_bytes` helper drops zero bytes. Its timed adapter instead preserves every byte through the public `digest(Array[UInt])` API and serializes the returned words. The preflight reproduces the byte-helper discrepancy and checks the working adapter.

The [all-library rerun](../results/2026-12-18-all-libraries-patched/README.md), measured in [Actions run 50293472621](https://github.com/openlepus/crypto-bench/actions/runs/50293472621), adds `patched` to the same provider comparison. It uses 18 fresh processes per provider so all nine providers complete two rotated/reversed ordering cycles. Its headline values use 90 subsequent samples per provider; the original report below retains its original 16-process method. Original and patched Core are compared within the new run, not across different runner CPUs.

## Method

The SDK and Core are pinned to `1.0.0-rc2+5c9cb3262-nightly`, with CLI `0.1.20261215`. MoonBit and C measurements use release builds with optimization level 2. The pinned ARM64 SDK does not enable LLVM code generation, so an x86-64 job cross-compiles the ARM64 object. The ARM64 job links it with the matching SDK runtime and runs the result directly. Upstream snapshots are downloaded at fixed revisions and verified by SHA-256 before source staging. Sources and generated binaries stay in a temporary directory.

In the original password-hash comparison, each provider starts in a fresh process for each of 16 rounds, with six calculations per process. The first calculation and the five subsequent calculations are summarized separately. Provider order rotates, then reverses. Every timed result must match an existing synthetic OpenSSL-generated password record. Separate preflight checks cover the SHA-512 `abc` digest, binary messages across padding and block boundaries, and a second password vector. The later causal and matrix experiments use the sampling protocols documented in their own reports.

Timing includes the complete SHA-512-crypt calculation and final encoding. It excludes process startup, Basic Auth, files, HTTP and TLS. C timings also include the final string comparison. First-call samples do not imply cold hardware caches. Quantiles use nearest rank: 16 first-call and 80 subsequent samples per provider and execution mode. P95 with 16 first-call samples is the largest observation.

The runner first executes each binary directly, then executes the same binaries through `qemu-aarch64 -cpu cortex-a57`. Binary checksums are recorded before and after each series. Dynamic libraries and CPU feature selection can still affect paths; this comparison does not isolate every difference between full-system emulation and native hardware. It also cannot predict router-SoC timing.

## Run

The workflows are available under **Actions** and can be dispatched from `main`. Pull requests changing each experiment also run its workflow.

| Workflow | Question | Evidence artifacts |
|---|---|---|
| ARM64 password hashes | How do providers compare natively and under same-binary QEMU execution? | `arm64-password-hashes` |
| Core SIMD reproduction | Do the two shuffle helpers explain the SHA-512 gap, and does the generic patch repair it? | `core-simd-evidence` |
| Core shuffle architecture and backend matrix | Which architecture, backend and ISA combinations select the allocating fallback? | `backend-matrix-x86_64`, `backend-matrix-aarch64` |

Runs retain evidence artifacts for 14 days. The checked-in reports preserve the cited samples and relevant environment information beyond artifact expiry; workflow artifacts also include larger generated-code evidence where applicable.

For manual reproduction, install the pinned x86-64 SDK, set `MOON_HOME` and put its `bin` directory on `PATH`. From the repository root, choose a fresh absolute output directory and emit the ARM64 object:

```sh
moon run tools/compiler.mbtx --target llvm -- install /tmp/crypt-moonc
CRYPT_LLVM_TARGET=aarch64-unknown-linux-gnu CRYPT_EMIT_OBJECT=1 CRYPT_MOONC=/tmp/crypt-moonc moon run tests/crypt/prepare.mbtx -- /tmp/crypt-build
```

Copy `/tmp/crypt-build/cryptbench.o` to `/tmp/crypt-bench/cryptbench.o` on ARM64. On that machine, install the matching ARM64 SDK, Clang/LLD/LLVM tools, libcrypt development headers, musl tools and QEMU user. Set its `MOON_HOME` and `PATH`, then link and measure from this checkout:

```sh
moon run tests/crypt/link.mbtx -- /tmp/crypt-bench
moon run tests/crypt/measure.mbtx -- /tmp/crypt-bench native 18
moon run tests/crypt/measure.mbtx -- /tmp/crypt-bench qemu 18
```

For a local x86-64 smoke check without musl tools, set `CRYPT_SKIP_MUSL=1` while preparing and pass an explicit provider list excluding `musl` to the measurement script. Native and emulated results should only be compared when they come from the same machine and binaries.

## Provenance

The password loop and initial harness were extracted from OpenLepus's local performance investigation, following [OpenLepus #166](https://github.com/openlepus/openlepus/issues/166). [OpenLepus #173](https://github.com/openlepus/openlepus/issues/173) tracks the request for native ARM64 evidence. Only synthetic test credentials are used. Code in this repository is Apache-2.0; downloaded dependencies retain their own licenses.
