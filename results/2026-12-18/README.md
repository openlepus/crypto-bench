# Native ARM64 and emulated SHA-512-crypt

Measured in [GitHub Actions run 50268591871](https://github.com/openlepus/crypto-bench/actions/runs/50268591871). Both jobs passed. The branch source was `d89e35480b591e59d6f80ce10593f4ea7a9ccbd0`; Actions checked out test merge `7a342bc615cc6301007472e19cf7a4e524721ea6`.

The ARM runner reported four Neoverse-V3 cores, revision r0p1, on Ubuntu 24.04 with Linux 7.0.0-1020-azure. This is native instruction execution in a cloud VM, not a router-board measurement. The pinned MoonBit compiler and Core were `1.0.0-rc2+5c9cb3262-nightly`; the ARM object was emitted by the x86-64 SDK at LLVM optimization level 2 and linked on ARM64 with the matching runtime. Native C tools included Clang 18. QEMU user was 8.2.2, configured as Cortex-A57. musl was 1.2.4-2 and libxcrypt was 4.4.36 (`libcrypt1` package `1:4.4.36-4build1`).

Every provider computed the same SHA-512-crypt record: 5,000 rounds, a 48-byte synthetic password and a 16-byte salt. Sixteen fresh processes supplied one first-call and five subsequent samples each, per provider and execution mode. All 1,536 timed results matched the expected record. Separate correctness preflights passed in both modes. Binary SHA-256 manifests were equal between the native and emulated series and unchanged after measurement.

## First-call medians

Times are milliseconds. These values exclude process startup. See the [main methodology](../../README.md) for adapter differences, timing boundaries and limitations.

| Provider | Native ARM64 | Same binary through QEMU user |
|---|---:|---:|
| musl `crypt_r` | 4.542 | 16.655 |
| libxcrypt `crypt_r` | 2.126 | 6.694 |
| mooncrypt, existing streaming use | 5.479 | 47.079 |
| mooncrypt, common buffered adapter | 6.002 | 56.618 |
| Core scalar experiment | 2.566 | 15.448 |
| mooncry, common buffered adapter | 6.562 | 65.135 |
| mb-hash, binary-safe adapter | 6.440 | 58.794 |
| Core default selection | 41.904 | 496.556 |

QEMU user increased mooncrypt's current streaming first-call median by about 8.6 times, versus about 3.7 times for musl. The mooncrypt/musl ratio was 1.21 in native execution and 2.83 under QEMU user. The emulator therefore changes relative costs as well as total duration.

The Core scalar experiment took about 1.21 times libxcrypt's native median and was faster than this musl reference. It was about 2.14 times faster than the existing mooncrypt streaming calculation. The Core default path remained about 16.3 times slower than its scalar experiment under native execution, so the default-path slowdown is not explained solely by emulation. These measurements confirm the symptom, not a complete explanation of SIMD lowering costs.

The community candidates were close to mooncrypt's buffered adapter under native execution. They did not outperform the existing streaming use in this workload. mb-hash includes the conversions required to avoid its byte helper's zero-byte filtering.

Do not subtract these numbers from earlier full-system QEMU boots to calculate emulator overhead. Those tests used a different host, QEMU version, guest OS and a statically linked musl MoonBit executable. The binary here uses glibc's runtime environment; the musl C reference is a separate static binary. Dynamic-library CPU feature selection and the Cortex-A57 emulated CPU also affect the same-runner comparison. Physical router CPUs require their own measurements.

## Retained evidence

- [Native p50/p95 table](native.md) and [raw microsecond samples](native.csv).
- [QEMU user p50/p95 table](qemu.md) and [raw microsecond samples](qemu.csv).
- The workflow's `arm64-password-hashes` artifact retains full CPU/toolchain metadata, both correctness logs and binary checksum manifests for 14 days. The source and sample data above remain in Git.

Measured binaries:

```text
bench       bde48cdf57e90993081ce57fcec8acde7ddef67e1e7a3130c1c1b5bdde2ada50
libxcrypt   7f5f1ddd515d36b9fc32bc08d72e0ea3e9589918e9b3373b607bdb8c32124e24
musl        55d5a6c94f207a0c23ba2ab06065a2bed6eef303a7686b8760cd65c28852d6a2
```
