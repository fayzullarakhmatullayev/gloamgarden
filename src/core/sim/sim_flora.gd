class_name SimFlora
extends RefCounted
## Pure-data flora state. Behavior (production, targeting, firing) lives in BattleSim.

var id: int = 0
var kind: StringName = &""
var lane: int = 0
var column: int = 0
var pos_x: int = 0          ## column center in position units
var hp: int = 0
var max_hp: int = 0
var alive: bool = true
var attack_cooldown: int = 0   ## ticks remaining before the next shot is allowed
var produce_timer: int = 0     ## ticks until the next Lumen drop (producers only; -1 otherwise)
