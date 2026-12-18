///|
extern "C" fn tick() -> Int64 = "sample_usec"

///|
extern "C" fn reset() -> Unit = "probe_reset"

///|
extern "C" fn calls() -> Int64 = "probe_calls"

///|
extern "C" fn payload_bytes() -> Int64 = "probe_bytes"

///|
#export_name("crypt_bench")
pub fn crypt_bench() -> Unit {
  let args = @env.args()
  let mode = args[1]
  let count = @string.parse_int(args[2]) catch { _ => abort("Invalid count") }
  let seed = @string.parse_uint64(args[3]) catch { _ => abort("Invalid seed") }
  let expected = @shuffle.lanes(count, seed)
  for sample in 0..<6 {
    reset()
    let start = tick()
    let result = match mode {
      "shuffle" => @shuffle.shuffled(count, seed)
      "lanes" => @shuffle.lanes(count, seed)
      _ => abort("Unknown mode")
    }
    let elapsed = tick() - start
    let allocations = calls()
    let bytes = payload_bytes()
    guard result == expected else { abort("Checksum mismatch") }
    println("OBS \{mode} \{sample} \{elapsed} \{allocations} \{bytes} \{count}")
  }
}
