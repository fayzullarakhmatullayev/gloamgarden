extends "res://tests/framework/test_case.gd"


func test_known_pcg32_reference_vector() -> void:
	# pcg32_srandom_r(&rng, 42, 54) reference outputs from pcg-random.org.
	var rng := SimRng.new(42, 54)
	var expected: Array[int] = [
		0xA15C02B7, 0x7B47F409, 0xBA1D3330,
		0x83D2F293, 0xBFA4784B, 0xCBED606E,
	]
	for i in expected.size():
		assert_eq(rng.next_u32(), expected[i], "PCG32 output #%d" % i)


func test_same_seed_and_stream_produce_identical_sequences() -> void:
	var a := SimRng.new(123456, 7)
	var b := SimRng.new(123456, 7)
	for i in 32:
		assert_eq(a.next_u32(), b.next_u32(), "draw %d" % i)


func test_different_seed_or_stream_changes_sequence() -> void:
	var base := SimRng.new(100, 0)
	var other_seed := SimRng.new(101, 0)
	var other_stream := SimRng.new(100, 1)
	var base_draws: Array[int] = []
	var seed_draws: Array[int] = []
	var stream_draws: Array[int] = []
	for _i in 8:
		base_draws.append(base.next_u32())
		seed_draws.append(other_seed.next_u32())
		stream_draws.append(other_stream.next_u32())
	assert_ne(seed_draws, base_draws, "different seed must change the sequence")
	assert_ne(stream_draws, base_draws, "different stream must change the sequence")


func test_next_u32_stays_in_unsigned_32_bit_range() -> void:
	var rng := SimRng.new(1, 0)
	for _i in 200:
		var value: int = rng.next_u32()
		assert_ge(value, 0)
		assert_lt(value, 4294967296)


func test_next_int_respects_bounds() -> void:
	var rng := SimRng.new(77, 0)
	var seen: Dictionary = {}
	for _i in 600:
		var value: int = rng.next_int(6)
		assert_ge(value, 0)
		assert_lt(value, 6)
		seen[value] = true
	assert_eq(seen.size(), 6, "all outcomes should appear over 600 draws")
	assert_eq(rng.next_int(1), 0)
	assert_eq(rng.next_int(0), 0)


func test_range_int_respects_bounds() -> void:
	var rng := SimRng.new(9, 3)
	for _i in 200:
		var value: int = rng.range_int(10, 15)
		assert_ge(value, 10)
		assert_lt(value, 15)
	assert_eq(rng.range_int(5, 5), 5, "empty range returns min")
	assert_eq(rng.range_int(7, 2), 7, "inverted range returns min")


func test_next_float_is_uniform_enough_and_bounded() -> void:
	var rng := SimRng.new(2024, 0)
	var total: float = 0.0
	var draws: int = 4000
	for _i in draws:
		var value: float = rng.next_float()
		assert_ge(value, 0.0)
		assert_lt(value, 1.0)
		total += value
	var mean: float = total / float(draws)
	assert_in_range(mean, 0.46, 0.54, "mean of 4000 uniforms should be near 0.5")


func test_range_float_respects_bounds() -> void:
	var rng := SimRng.new(11, 2)
	for _i in 200:
		var value: float = rng.range_float(-2.0, 3.0)
		assert_ge(value, -2.0)
		assert_lt(value, 3.0)


func test_state_save_restore_and_clone() -> void:
	var rng := SimRng.new(555, 9)
	rng.next_u32()
	rng.next_u32()

	# Snapshot BEFORE consuming the reference draws.
	var snapshot: Dictionary = rng.get_state()
	var clone: SimRng = rng.clone()

	var expected: Array[int] = []
	for _i in 5:
		expected.append(rng.next_u32())

	for i in expected.size():
		assert_eq(clone.next_u32(), expected[i], "clone draw %d" % i)

	var restored := SimRng.new(0, 0)
	restored.set_state(int(snapshot["state"]), int(snapshot["inc"]))
	for i in expected.size():
		assert_eq(restored.next_u32(), expected[i], "set_state draw %d" % i)
