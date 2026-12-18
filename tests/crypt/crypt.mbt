fn sha512_crypt(mode : String, password : BytesView, salt : Bytes) -> Bytes {
  let h = @buffer.Buffer(capacity=256)
  fn finish() -> Bytes {
    let digest = hash(mode, h.to_bytes())
    h.reset()
    digest
  }
  h.write_bytesview(password)
  h.write_bytesview(salt)
  h.write_bytesview(password)
  let alternate = finish()
  h.write_bytesview(password)
  h.write_bytesview(salt)
  h.write_bytesview(alternate[:password.length()])
  for bits = password.length(); bits > 0; bits = bits >> 1 {
    h.write_bytesview(if bits % 2 == 0 { password } else { alternate[:] })
  }
  let mut digest = finish()
  for _ in 0..<password.length() {
    h.write_bytesview(password)
  }
  let p = finish()[:password.length()]
  for _ in 0..<(16 + digest[0].to_int()) {
    h.write_bytesview(salt)
  }
  let s = finish()[:salt.length()]
  for i in 0..<5000 {
    h.write_bytesview(if i % 2 == 0 { digest[:] } else { p })
    if i % 3 != 0 {
      h.write_bytesview(s)
    }
    if i % 7 != 0 {
      h.write_bytesview(p)
    }
    h.write_bytesview(if i % 2 == 0 { p } else { digest[:] })
    digest = finish()
  }
  // SHA-512-crypt transposes 21 triples, then encodes the final octet.
  let alphabet = b"./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
  let out = @buffer.Buffer(capacity=86)
  for i in 0..<21 {
    let a = i * 22 % 63
    let b = (a + 21) % 63
    let c = (a + 42) % 63
    let word = (digest[a].to_int() << 16) |
      (digest[b].to_int() << 8) |
      digest[c].to_int()
    for shift in [0, 6, 12, 18] {
      out.write_byte(alphabet[(word >> shift) & 63])
    }
  }
  out.write_byte(alphabet[digest[63].to_int() & 63])
  out.write_byte(alphabet[digest[63].to_int() >> 6])
  out.to_bytes()
}
