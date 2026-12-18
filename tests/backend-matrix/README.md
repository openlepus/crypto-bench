# Isolating architecture and backend effects

This experiment measures the identical Core-only shuffle recurrence and its direct-lane control across x86-64/ARM64 and MoonBit's LLVM/C (`native`) backends. The kernel is copied verbatim from [the minimal reproduction](../../repro/shuffle/align.mbt). There is no SHA-512, password loop, third-party cryptography library, private SIMD copy, patched implementation or emulation in these measurements. CLI arguments supply the loop count and seed at runtime. Every result must equal the direct-lane checksum.

Both backends use the same pinned compiler/Core `1.0.0-rc2+5c9cb3262-nightly` and CLI `0.1.20261215`. LLVM uses optimization level 2 with an explicit target triple. The C backend emits one shared C file, transferred unchanged to both architectures and compiled using native Clang 18 at `-O2`. The label `native` refers to MoonBit's C backend; Clang also uses LLVM internally. This compares MoonBit backend paths, not LLVM versus a different C optimizer. Both paths link the same SDK runtime sources compiled at `-O2`, allocator configuration, clock probe and host linker. CPU and tool versions are recorded.

The architecture jobs execute directly on GitHub's x86-64 and ARM64 runners. x86-64 additionally compiles the same generated C with `-mssse3`, controlling for the ISA guard on the SDK's native shuffle implementation. The default C build adds no ISA flags; ARM64's baseline includes NEON. Within each host, twelve rounds rotate all backend/kernel combinations, with six samples per process (72 observations per row). Cross-host absolute timings are not CPU-normalized; compare the shuffle/direct-lane gap and allocation behavior within each host. Instrumented durations are excluded from the timing summary.

The normal binary measures time. A separate executable wraps `malloc` at link time and records request counts and sizes. C-generated code inlines `moonbit_malloc`; wrapping only that symbol would miss its allocations. Wrapping the underlying system allocator uniformly observes the kernel's regular-object requests from generated code/runtime objects for both backends. Requested sizes here include the object header: a 104-byte closure payload requests 112 bytes in this SDK. These counters differ from the earlier regular-payload counters and do not describe all allocator activity inside shared libraries, retained memory or peak usage. The measured recurrence performs no array allocation or I/O. Reset/clock/count access and output have the same placement in both backends.

The generated C source, architecture-specific LLVM objects and final binaries are hashed. Full disassembly is retained in CI artifacts for inspection. An unchanged source kernel with a direct-lane control isolates the generic shuffle path; the results should not be generalized to all of Core or all cryptographic operations.

## Local smoke check

With the pinned LLVM-enabled x86 SDK and Clang/LLD/LLVM tools on `PATH`, from the repository root:

```sh
moon run tools/compiler.mbtx --target llvm -- install /tmp/matrix-moonc
CRYPT_LLVM_TARGET=x86_64-unknown-linux-gnu CRYPT_MOONC=/tmp/matrix-moonc moon run tests/backend-matrix/prepare.mbtx -- /tmp/shuffle-matrix
moon run tests/backend-matrix/link.mbtx -- /tmp/shuffle-matrix
moon run tests/backend-matrix/measure.mbtx -- /tmp/shuffle-matrix 12
```

Use a fresh output directory. The workflow compiles a second LLVM object with `aarch64-unknown-linux-gnu` and transfers the first generation's shared C file to both native hosts. ARM64 does not generate LLVM code locally because the pinned ARM SDK disables that backend. Foreign-library initialization and CLI setup occur before measurement for both backends.
