///|
test "shuffle and direct lane selection agree across counts and bit patterns" {
  for count in [0, 1, 2, 3, 15, 16, 127, 1000] {
    for seed in [0UL, 1UL, 0x0123456789abcdefUL, 0xffffffffffffffffUL] {
      assert_eq(shuffled(count, seed), lanes(count, seed))
    }
  }
}
