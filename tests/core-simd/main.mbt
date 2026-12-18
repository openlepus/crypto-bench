///|
extern "C" fn tick() -> Int64 = "sample_usec"

///|
extern "C" fn reset() -> Unit = "probe_reset"

///|
extern "C" fn calls() -> Int64 = "probe_calls"

///|
extern "C" fn payload_bytes() -> Int64 = "probe_bytes"

///|
fn hash(mode : String, data : Bytes) -> Bytes {
  match mode {
    "stock" => @core.sum512(data[:])
    "copy" => @copy.sum512(data[:])
    "align" => @align.sum512(data[:])
    "bswap" => @bswap.sum512(data[:])
    "both" => @both.sum512(data[:])
    "scalar" => @scalar.sum512(data[:])
    "patched" => @patched.sum512(data[:])
    "unpatched" => @unpatched.sum512(data[:])
    _ => abort("Unknown mode")
  }
}

///|
fn check(mode : String) -> Unit {
  for
    n in [
      0, 1, 48, 63, 64, 110, 111, 112, 113, 127, 128, 129, 255, 256, 257, 1024,
    ] {
    let data = Bytes::from_array(Array::makei(n, i => (i % 256).to_byte()))
    guard hash(mode, data) == @core.sum512(data[:]) else {
      abort("Hash mismatch")
    }
  }
}

///|
fn main {
  let mode = @env.args()[1]
  if mode == "shuffle" ||
    mode == "lanes" ||
    mode == "shuffle_fixed" ||
    mode == "shuffle_copy" {
    let expected = @shuffle.lanes(1000000, 1UL)
    for sample in 0..<6 {
      reset()
      let start = tick()
      let result = if mode == "shuffle" {
        @shuffle.shuffled(1000000, 1UL)
      } else if mode == "shuffle_fixed" {
        @shuffle_fixed.shuffled(1000000, 1UL)
      } else if mode == "shuffle_copy" {
        @shuffle_copy.shuffled(1000000, 1UL)
      } else {
        @shuffle.lanes(1000000, 1UL)
      }
      let us = tick() - start
      let allocations = calls()
      let bytes = payload_bytes()
      guard result == expected else { abort("Shuffle mismatch") }
      println("OBS \{mode} \{sample} \{us} \{allocations} \{bytes} 1000000")
    }
    return
  }
  check(mode)
  for n in [48, 128, 1024] {
    let data = Bytes::from_array(Array::makei(n, i => (i % 256).to_byte()))
    let expected = @core.sum512(data[:])
    for sample in 0..<6 {
      reset()
      let start = tick()
      let mut sum = 0
      for i in 0..<1000 {
        let digest = hash(mode, data)
        sum += digest[i % 64].to_int()
      }
      let us = tick() - start
      let allocations = calls()
      let bytes = payload_bytes()
      let mut reference = 0
      for i in 0..<1000 {
        reference += expected[i % 64].to_int()
      }
      guard sum == reference else { abort("Batch mismatch") }
      println("OBS sha\{n} \{sample} \{us} \{allocations} \{bytes} 1000")
    }
  }
  let expected = b"hPVHUjj.WkyhRiqp7p3tbWOsvshqXCC6KyDh7KJQdlM39dABsDdSmWavf/Qv3opUJiHq4IH2urKlymTdRz0yu/"
  for sample in 0..<6 {
    reset()
    let start = tick()
    let result = sha512_crypt(
      mode, b"0123456789abcdef0123456789abcdef0123456789abcdef", b"abcdefghijklmnop",
    )
    let us = tick() - start
    let allocations = calls()
    let bytes = payload_bytes()
    guard result == expected else { abort("Crypt mismatch") }
    println("OBS crypt \{sample} \{us} \{allocations} \{bytes} 1")
  }
}
