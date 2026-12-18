# Core SHA-512 slowdown reduced to byte shuffle

The dominant cost in this pinned LLVM/Core combination is the generic `i8x16_shuffle` fallback used by SHA-512's message schedule and endian conversion. It retains a heap closure, reference release and scalar byte-selection/repacking work. Replacing just those two helpers eliminates the observed gap to the scalar implementation while retaining the paired-word message schedule.

[Run 50271931007](https://github.com/openlepus/crypto-bench/actions/runs/50271931007) passed on native ARM64, with a four-core Neoverse-N2 r0p0 runner. Source revision: `b25b3f7d64c779e43bca33f5b7233baa4e4cc5b1`. Compiler and Core: `1.0.0-rc2+5c9cb3262-nightly`; CLI: `0.1.20261215`; LLVM optimization level 2. This is a different CPU and measurement protocol from the earlier Neoverse-V3 run, so compare controls within this experiment rather than subtracting the old absolute times.

## Small reproduction

The [independent module](../../repro/shuffle/README.md) has no SHA-512 or third-party cryptography dependency. Its [28-line kernel](../../repro/shuffle/align.mbt) compares the following equivalent selections in the same data-dependent recurrence:

```mbt
// Result: high UInt64 lane of a, low UInt64 lane of b.
@simd.i8x16_shuffle(
  a, b, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
)

// Same bits, directly selecting the two lanes.
@simd.i64x2_const(
  @simd.i64x2_extract_lane(a, 1), @simd.i64x2_extract_lane(b, 0),
)
```

The kernel checks changing state and exposes its checksum. Its LLVM and Wasm correctness tests pass across counts and bit patterns. On this ARM64 runner:

| One million iterations | Uninstrumented p50 | Regular allocations | Requested payload bytes |
|---|---:|---:|---:|
| Public byte shuffle | 32.014 ms | 1,000,000 | 104,000,000 |
| Direct lane selection | 0.507 ms | 0 | 0 |

The allocation measurements come from a separate executable. They count `moonbit_malloc` regular-object calls, not arrays, headers, allocator overhead or peak live memory. The 104 MB above is cumulative requested payload. Instrumented durations are excluded from timing summaries.

## Connection to SHA-512

The stock LLVM build selects `State::compress_fixed_simd`. For each 128-byte compression block, its source performs:

- Eight `bswap64x2` byte shuffles when loading the initial words.
- Thirty-two `schedule_pair` expansions, each performing two `align64x2` byte shuffles: 64 more.
- A total of 72 generic byte shuffles per block.

The private-copy control uses the original SDK files unchanged. Other controls change only alignment, only byte-swap, both, or select the existing scalar implementation. Full digest checks cover binary inputs and padding/block boundaries; the complete password calculation must match the existing OpenSSL-generated setup-card vector.

The uninstrumented password timings are medians of 48 observations per provider, with eight rotated fresh processes and six warmed calculations per process. The calculation still uses 5,000 SHA-512-crypt rounds, a 48-byte password and a 16-byte salt.

| Provider | SHA-512-crypt p50 | Regular allocation calls per calculation | Requested regular payload bytes |
|---|---:|---:|---:|
| Stock Core | 27.097 ms | 728,823 | 75,597,168 |
| Unchanged private copy | 27.122 ms | 728,823 | 75,597,168 |
| Replace alignment only | 5.777 ms | 85,431 | 8,684,400 |
| Replace byte-swap only | 24.351 ms | 648,399 | 67,233,072 |
| Replace both helpers | 2.878 ms | 5,007 | 320,304 |
| Existing scalar implementation | 3.104 ms | 5,007 | 320,304 |

Both substitutions remove exactly 723,816 regular allocations and 75,276,864 requested payload bytes per calculation. This matches 10,053 compression blocks times 72 shuffle closures of 104 bytes. Alignment alone removes 643,392 allocations, matching 64 per block; byte-swap alone removes 80,424, matching eight per block. The unchanged private copy reproduces the stock time and counts, excluding a mere package-copy effect.

The smaller hash batches reproduce the effect without any password loop. A single 48-byte SHA-512 digest has p50 2.697 us for stock Core, 0.290 us with both substitutions, and 0.307 us for scalar. Stock records 73 regular allocations per digest, versus one in the two fast controls: one common object plus 72 shuffle closures. A 128-byte input processes two blocks, and a 1,024-byte input processes nine; the stock counts are respectively 145 and 649, matching `1 + 72 * blocks`.

## Generated-code evidence

Core's `simd_memory.mbt` implements the byte-shuffle fallback with a closure over two vectors and sixteen lane indices, passed to `pack_u8x16_by` in `lanes.mbt`. The pinned LLVM output does not replace this route with a cheap constant-lane shuffle.

The [ARM64 excerpts](arm64-excerpts.txt) show the generic helper requesting `0x68` (104) bytes from `moonbit_malloc`, storing closure data, doing scalar byte extraction/repacking and calling `moonbit_decref`. This ARM64 build has inlined/devirtualized the callback evaluations: **there is no `blr` in the generic shuffle function**. Sixteen source-level callback evaluations must not be described as sixteen retained indirect calls on this target. The remaining closure allocation, generic runtime indices and scalar repacking are sufficient to reproduce the large slowdown.

With both substitutions, the compression routine contains no allocation or generic byte-shuffle call; scalar byte swaps lower to ARM `rev`. The original paired-word schedule remains and is slightly faster than the separate scalar implementation here. This evidence implicates the fallback/selection/lowering combination, not inherently slow SIMD hardware or an expensive password-loop wrapper.

## Scope and upstream follow-up

This is a performance reproduction for the pinned release, not a claim about all compiler versions or all SIMD operations. It identifies the expensive route but does not separately apportion time among allocation, reference counting, argument passing and scalar byte processing. Timing and allocation counts are measured separately, with binary checksums checked before and after each series.

Possible upstream remedies are to lower the constant byte-shuffle intrinsic efficiently on LLVM, avoid closure construction in the fallback, specialize these SHA-512 helpers, or select the existing scalar SHA-512 path for LLVM until the expensive route improves. The private substitutions here are causal controls, not a complete production patch or cryptographic audit.

Reproduction commands are in the [minimal module](../../repro/shuffle/README.md) and [causal experiment](../../tests/core-simd/README.md). Retained evidence: [raw CSV](samples.csv), [all p50/p95 tables](summary.md), [CPU information](cpu.txt), and [assembly excerpts](arm64-excerpts.txt). The workflow artifact `core-simd-evidence` contains the full disassembly and symbol table for 14 days.

```text
Uninstrumented bench: e5052118834355a512eb5924f618dd4f0305866f84149ff8bf3bc79dc815a278
Allocation bench:     74457cc61eb3d2e3948dd450694fb100d2b7b19ff170005a2f0a4a5e64bb87db
```
