class_name SimRng
extends RefCounted
## Deterministic PCG32 random number generator owned by the simulation.
##
## We do not use the engine's RNG in the sim: rules must produce identical
## sequences across platforms, engine upgrades, and replays. PCG32 is a small,
## well-tested algorithm with a known reference vector (covered by unit tests).
##
## Reference: https://www.pcg-random.org/ (pcg32_srandom + pcg32_random_r).

const PCG_MULTIPLIER: int = 6364136223846793005
const U32_RANGE: int = 4294967296
const MASK32: int = 0xFFFFFFFF

var _state: int = 0
var _inc: int = 1
var _seed_value: int = 0
var _stream: int = 0


func _init(seed_value: int = 0, stream: int = 0) -> void:
	_seed_value = seed_value
	_stream = stream
	_inc = (stream << 1) | 1
	_state = 0

	# PCG seeding: advance once, add the seed, advance again.
	next_u32()
	_state = _state + seed_value
	next_u32()


## Returns the next unsigned 32-bit value as a non-negative int (0..2^32-1).
func next_u32() -> int:
	var old_state: int = _state
	_state = old_state * PCG_MULTIPLIER + _inc

	var xorshifted: int = _logical_rshift(_logical_rshift(old_state, 18) ^ old_state, 27) & MASK32
	var rot: int = _logical_rshift(old_state, 59) & 31
	return (_logical_rshift(xorshifted, rot) | ((xorshifted << ((32 - rot) & 31)) & MASK32)) & MASK32


## Uniform integer in [0, bound), using rejection sampling to avoid modulo bias.
func next_int(bound: int) -> int:
	if bound <= 1:
		return 0
	if bound > U32_RANGE:
		push_error("SimRng.next_int: bound %d exceeds the 32-bit range" % bound)
		return 0
	var threshold: int = U32_RANGE % bound
	while true:
		var value: int = next_u32()
		if value >= threshold:
			return value % bound
	return 0


## Uniform integer in [min_value, max_exclusive). Returns min_value if empty.
func range_int(min_value: int, max_exclusive: int) -> int:
	if max_exclusive <= min_value:
		return min_value
	return min_value + next_int(max_exclusive - min_value)


## Uniform float in [0, 1).
func next_float() -> float:
	return float(next_u32()) / float(U32_RANGE)


## Uniform float in [min_value, max_value).
func range_float(min_value: float, max_value: float) -> float:
	return min_value + (max_value - min_value) * next_float()


func get_state() -> Dictionary:
	return {"state": _state, "inc": _inc}


func state_value() -> int:
	return _state


func inc_value() -> int:
	return _inc


func set_state(state: int, inc: int) -> void:
	_state = state
	_inc = inc


func clone() -> SimRng:
	var copy := SimRng.new(_seed_value, _stream)
	copy.set_state(_state, _inc)
	return copy


## Logical (zero-filling) right shift on a 64-bit signed GDScript int.
static func _logical_rshift(value: int, shift: int) -> int:
	if shift <= 0:
		return value
	if shift >= 64:
		return 0
	return (value >> shift) & ((1 << (64 - shift)) - 1)
