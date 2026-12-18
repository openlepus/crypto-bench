# Allocation-free Core byte-shuffle fallback

`core-i8x16-shuffle.patch` is a proposed source change for MoonBit Core, including two regression tests. It applies to the pinned SDK's Core `1.0.0-rc2+5c9cb3262-nightly` and to upstream Core commit `8b563c62242c4355d387a5471dd5adb74ddabc2e`. The original `simd/simd_memory.mbt` is identical at these two revisions.

The change replaces `pack_u8x16_by(fn (...) { ... })` in `i8x16_shuffle` with sixteen direct byte selections packed into two UInt64 words. It retains the intrinsic annotation, public signature and existing index selection semantics. There are no SHA-512-specific cases and no forced inlining. Backends that implement the intrinsic can continue selecting it; fallback execution no longer requires a captured callback object.

The tests exercise all 32 valid source indices in every output lane with four byte patterns, including high-bit bytes. They also check the constant alignment and endian permutations used by SHA-512. The existing SIMD suite adds randomized runtime-index coverage. The patch changes no public interfaces.

Apply it from a clean Core checkout:

```sh
git apply /absolute/path/to/crypto-bench/patches/core-i8x16-shuffle.patch
moon check simd --deny-warn
moon test simd --release --target llvm,wasm,wasm-gc,js --deny-warn
```

Use the pinned x86-64 nightly SDK with LLVM enabled. The compiler's general LLVM experimental warning is expected. This patch was also tested in an upstream Core checkout at the revision above.

For the controlled benchmark, the preparation script copies the SDK's SIMD package into a temporary module and applies this exact patch. `patched` is an unchanged private copy of Core SHA-512 importing that package; `shuffle_fixed` is the unchanged minimal recurrence importing that package. `unpatched` and `shuffle_copy` use an unchanged private SIMD copy to control for copying and renaming. `copy` and `shuffle` retain the stock package, while `both` retains the previous SHA-specific workaround. The installed SDK is never edited. Staging acknowledges only the experimental API alert for the renamed SIMD package and its clients.

```sh
CRYPT_EMIT_OBJECT=1 moon run tests/core-simd/prepare.mbtx -- /tmp/core-shuffle-fix
moon -C /tmp/core-shuffle-fix/module test simd --release --target llvm,wasm,wasm-gc,js --deny-warn
moon run tests/core-simd/link.mbtx -- /tmp/core-shuffle-fix
moon run tests/core-simd/measure.mbtx -- /tmp/core-shuffle-fix 8
```

The last two commands require Clang, LLD and LLVM tools on `PATH`, and execute on the same architecture as the generated object. The existing Core SIMD workflow cross-compiles on x86-64 and measures directly on the ARM64 runner. Timing and allocation counters use separate binaries. Counts cover regular `moonbit_malloc` calls and their requested payload bytes, excluding array allocation and allocator metadata.

This is a Core fallback fix. It does not implement native LLVM shuffle lowering and does not modify the compiler. An upstream submission is a separate step.
