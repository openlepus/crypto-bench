# Minimal LLVM byte-shuffle performance reproduction

This module uses only MoonBit Core. There is no SHA-512, password loop, third-party library or I/O in the measured recurrence. `align.mbt` contains two equivalent loops. The first selects bytes 8 through 23 from two concatenated vectors, exactly as SHA-512's `align64x2` does. The second constructs the same result from the high UInt64 lane of the first vector and the low lane of the second. Both then perform the same lane addition. A seed and loop count come from command-line arguments, and the resulting checksum is checked and printed.

Use compiler/Core `1.0.0-rc2+5c9cb3262-nightly` and CLI `0.1.20261215`. The direct LLVM command uses the LLVM-enabled x86-64 SDK; native ARM64 evidence is produced by the cross-compile/link workflow because this pinned ARM64 SDK disables LLVM generation:

```sh
moon -C repro/shuffle test --release --target llvm,wasm --deny-warn
moon -C repro/shuffle run cmd/main --release --target llvm -- 1000000 1
moon -C repro/shuffle run cmd/main --release --target wasm -- 1000000 1
```

The same checksum is required. The driver alternates execution order and prints six samples. Wasm execution uses moonrun and can include tiered compilation; do not compare its early and warm samples as if they were one native execution environment. This reproduction acknowledges the experimental `simd` API with a targeted warning setting.

On the pinned LLVM backend, inspect the compiled code for calls to `moonbit_malloc`, reference release and scalar byte extraction associated with the `pack_u8x16_by` fallback. The fallback builds a closure and reconstructs the vector one byte at a time. The native ARM64 experiment inlines/devirtualizes the byte callbacks, but retains the closure allocation and the generic scalar selection/repacking routine. Indirect-call counts therefore depend on the generated target code; sixteen source callback evaluations do not imply sixteen retained machine calls. A cheap register-lane selection would avoid that work. The intrinsic annotation alone does not establish that LLVM selected a native vector instruction.

The larger [causal experiment](../../tests/core-simd/README.md) counts allocations and substitutes only the two shuffle helpers inside private copies of SHA-512. It connects this small symptom to the observed password-hash slowdown. The performance of this recurrence is not a general benchmark of SIMD hardware.
