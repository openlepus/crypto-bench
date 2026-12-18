///|
/// SHA-512's align64x2 byte selection, in a data-dependent recurrence.
pub fn shuffled(count : Int32, seed : UInt64) -> UInt64 {
  let mut a = @simd.i64x2_const(seed, seed + 1UL)
  let mut b = @simd.i64x2_const(seed + 2UL, seed + 3UL)
  for _ in 0..<count {
    a = @simd.i8x16_shuffle(
      a, b, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23,
    )
    b = @simd.i64x2_add(a, b)
  }
  @simd.i64x2_extract_lane(a, 0) ^ @simd.i64x2_extract_lane(b, 1)
}

///|
/// Identical recurrence, selecting the same two UInt64 lanes directly.
pub fn lanes(count : Int32, seed : UInt64) -> UInt64 {
  let mut a = @simd.i64x2_const(seed, seed + 1UL)
  let mut b = @simd.i64x2_const(seed + 2UL, seed + 3UL)
  for _ in 0..<count {
    a = @simd.i64x2_const(
      @simd.i64x2_extract_lane(a, 1),
      @simd.i64x2_extract_lane(b, 0),
    )
    b = @simd.i64x2_add(a, b)
  }
  @simd.i64x2_extract_lane(a, 0) ^ @simd.i64x2_extract_lane(b, 1)
}
