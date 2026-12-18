# All-library comparison including patched Core

Measured in [Actions run 50293472621](https://github.com/openlepus/crypto-bench/actions/runs/50293472621), source `83ced49784f2dfc318ad44c31fc4ec05cdae4fca`. Compile and compare jobs passed. The workflow executes directly on Neoverse-N2 ARM64, then reruns the same binaries with QEMU user; the headline table below is native only.

## Native results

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

Core's matched native improvement is **17.33×**: 49.524 → 2.857 ms. These are subsequent-call p50 values from the same executable and host, not ratios against an earlier CPU or Core-only microbenchmark.

## Method and environment

- SHA-512-crypt: 5,000 rounds, 48-byte synthetic password, 16-byte salt. 18 fresh processes per provider and mode, six calculations per process; 18 first-call and 90 subsequent samples per row. Two full nine-provider rotation cycles, with reversed order in the second cycle. Nearest-rank quantiles.
- Compiler/Core `1.0.0-rc2+5c9cb3262-nightly`, CLI `0.1.20261215`; Ubuntu 24.04 x86-64 cross-compiles at LLVM optimization level 2 for `aarch64-unknown-linux-gnu`. ARM64 links the matching runtime at `-O2` with Clang/LLD 18. Native C references use `-O2`. See the exact [environment record](environment.txt), including musl/libxcrypt versions and QEMU configuration.
- mooncrypt 0.5.4, mooncry 0.95.0 at `1d6b7bf3f835b1875d16ae1fc67f65f1fc561d39`, mb-hash 0.1.0 at `f3b307470e0945fb94d99f86ba4b5eebf58c311e`. MoonBit buffered rows share the password loop and one-shot adapter; `stream` separately reuses mooncrypt's Hasher. mb-hash includes the binary-preserving conversion through its public UInt API. C rows use `crypt_r`.
- `core` uses public stock Core. `scalar` selects the existing private scalar control. `patched` copies the unchanged SHA-512 sources and applies only the generic byte-shuffle patch to a private SIMD package. Full digests across sixteen boundary lengths, the `abc` digest, a second password vector and every timed record are checked. Native and QEMU preflights include the new provider. All 1,944 timed password calculations matched the expected record.
- Binary hashes are recorded before/after each series and match between native and QEMU modes. Timing includes calculation and final encoding, excludes process startup and validation setup. First-call samples do not establish cold hardware caches. Different stages' absolute timings are not CPU-normalized.

## Evidence and reproduction

[Native p50/p95](native.md) · [native CSV](native.csv) · [native correctness](native-correctness.log) · [native hashes](native-sha256.txt)

[QEMU p50/p95](qemu.md) · [QEMU CSV](qemu.csv) · [QEMU correctness](qemu-correctness.log) · [QEMU hashes](qemu-sha256.txt) · [run metadata](run.json)

The run measured the full patch before the regression-test file's license comment was expanded for upstream's header policy. The runtime implementation is unchanged; the test file is not compiled into this benchmark. The final history is squashed as requested, so [source fingerprints](source-fingerprints.txt) identify the measured benchmark tree, workflow and compiler wrapper independently of the rewritten commit ID.

Run `gh workflow run crypt.yml --ref main`, or follow the [manual instructions](../../docs/investigation.md#run) with `native 18` and `qemu 18`. [README](../../README.md).
