class_name SimStateHash
extends RefCounted
## Order-sensitive state fingerprint for determinism tests and replay checks.
##
## This is NOT a cryptographic hash. It runs two independent 32-bit FNV-1a lanes
## over a canonical stream of 32-bit words and returns 16 hex characters, which
## is plenty to catch any divergence in simulation state.

const OFFSET_A: int = 2166136261
const OFFSET_B: int = 3735928559  # 0xDEADBEEF, second lane
const PRIME: int = 16777619
const MASK32: int = 0xFFFFFFFF

var _a: int = OFFSET_A
var _b: int = OFFSET_B


func begin() -> void:
	_a = OFFSET_A
	_b = OFFSET_B


func add_u32(value: int) -> void:
	var v: int = value & MASK32
	for i in 4:
		var byte_a: int = (v >> (i * 8)) & 0xFF
		var byte_b: int = (v >> ((3 - i) * 8)) & 0xFF
		_a = ((_a ^ byte_a) * PRIME) & MASK32
		_b = ((_b ^ (byte_b ^ 0x5A)) * PRIME) & MASK32


func add_int(value: int) -> void:
	add_u32(value & MASK32)
	add_u32((value >> 32) & MASK32)


func add_bool(value: bool) -> void:
	add_u32(1 if value else 0)


func add_string(value: String) -> void:
	add_u32(value.length())
	for i in value.length():
		add_u32(value.unicode_at(i))


func to_hex() -> String:
	return "%08x%08x" % [_a & MASK32, _b & MASK32]
