///|
extern "C" fn tick() -> Int64 = "sample_usec"

///|
fn words_to_bytes(words : FixedArray[UInt64]) -> Bytes {
  Bytes::from_array(
    Array::makei(64, i => {
      ((words[i / 8] >> ((7 - i % 8) * 8)) & 255UL).to_byte()
    }),
  )
}

///|
fn hash(mode : String, data : Bytes) -> Bytes {
  match mode {
    "mooncrypt" => @sha2.hash(data[:], kind=Sha512)
    "core" => @core.sum512(data[:])
    "patched" => @patched.sum512(data[:])
    "scalar" => @scalar.sum512(data[:])
    "mooncry" => @cry.sha512(data)
    "mbhash" => {
      // The public digest_bytes helper drops zero bytes. Preserve all bytes
      // through the public UInt-array API and count this conversion's cost.
      let input = Array::makei(data.length(), i => data[i].to_uint())
      words_to_bytes(@mbhash.Sha512::digest(input))
    }
    _ => abort("Unknown hash: " + mode)
  }
}

///|
fn validate(mode : String) -> Unit {
  let actual_mode = if mode == "stream" { "mooncrypt" } else { mode }
  let known = "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f"
  guard @hex.encode(hash(actual_mode, b"abc")) == known else {
    abort("SHA-512 abc mismatch")
  }
  for
    n in [
      0, 1, 2, 63, 64, 110, 111, 112, 113, 127, 128, 129, 255, 256, 257, 4096,
    ] {
    let data = Bytes::from_array(Array::makei(n, i => (i % 256).to_byte()))
    guard hash(actual_mode, data) == @sha2.hash(data[:], kind=Sha512) else {
      abort("Binary boundary mismatch: \{mode} \{n}")
    }
  }
  let expected = b"ghQ6Rhatj/sug12c6v8Ao/bXUoyJ1O1SqdumufgGEO3b3NYPvm/dSWDKWfNm1VxFoFiy/cw9eRaY0xu4GDQSU/"
  let value = if mode == "stream" {
    streaming_crypt(b"hello", b"salt")
  } else {
    sha512_crypt(mode, b"hello", b"salt")
  }
  guard value == expected else { abort("Short crypt mismatch") }
}

///|
fn main {
  let args = @env.args()
  let mode = args[1]
  if mode == "check" {
    for
      name in [
        "mooncrypt", "stream", "scalar", "core", "patched", "mbhash", "mooncry",
      ] {
      validate(name)
      println("CHECK \{name} OK")
    }
    let bad = words_to_bytes(@mbhash.Sha512::digest_bytes(b"a\x00b"))
    println(
      "MBHASH_HELPER_PRESERVES_ZERO \{bad == @sha2.hash(b"a\x00b", kind=Sha512)}",
    )
    return
  }
  let password = b"0123456789abcdef0123456789abcdef0123456789abcdef"
  let salt = b"abcdefghijklmnop"
  let expected = b"hPVHUjj.WkyhRiqp7p3tbWOsvshqXCC6KyDh7KJQdlM39dABsDdSmWavf/Qv3opUJiHq4IH2urKlymTdRz0yu/"
  for i in 0..<6 {
    let start = tick()
    let value = if mode == "stream" {
      streaming_crypt(password, salt)
    } else {
      sha512_crypt(mode, password, salt)
    }
    let elapsed = tick() - start
    guard value == expected else { abort("Crypt mismatch: " + mode) }
    println("COST moon \{i} \{elapsed} 0")
  }
}
