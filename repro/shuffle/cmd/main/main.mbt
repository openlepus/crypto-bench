///|
fn main raise {
  let args = @env.args()
  let count = if args.length() > 1 {
    @string.parse_int(args[1])
  } else {
    1000000
  }
  let seed = if args.length() > 2 { @string.parse_uint64(args[2]) } else { 1UL }
  let expected = @repro.lanes(count, seed)
  for sample in 0..<6 {
    for position in 0..<2 {
      let shuffle = (position + sample) % 2 == 0
      let start = @bench.monotonic_clock_start()
      let result = if shuffle {
        @repro.shuffled(count, seed)
      } else {
        @repro.lanes(count, seed)
      }
      let elapsed_us = @bench.monotonic_clock_end(start)
      guard result == expected else { abort("Shuffle mismatch") }
      let name = if shuffle { "shuffle" } else { "lanes" }
      println("\{name} \{count} \{elapsed_us / 1000.0} ms checksum=\{result}")
    }
  }
}
