class_name SimEnemy
extends RefCounted
## Pure-data enemy state. Movement, combat, and threshold logic live in BattleSim.

var id: int = 0
var kind: StringName = &"gloamling"
var lane: int = 0
var pos_x: int = 0  ## 1/1000 column units; decreases as the enemy advances
var hp: int = 0
var max_hp: int = 0
var speed: int = 0  ## 1/1000 column units per tick
var damage: int = 10
var attack_interval_ticks: int = 30
var attack_cooldown: int = 0  ## ticks remaining before the next bite is allowed
var armor: int = 0
var wave_index: int = 0       ## 0 = not part of a wave (raw spawn / tests)
var alive: bool = true
