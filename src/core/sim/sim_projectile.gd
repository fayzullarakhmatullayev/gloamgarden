class_name SimProjectile
extends RefCounted
## Pure-data projectile state for direct shots ("thistle") and lobbed shots ("ember").

var id: int = 0
var kind: StringName = &""       ## "thistle" (direct) or "ember" (lobbed)
var lane: int = 0
var pos_x: int = 0               ## current position (direct shots move; lobbed lerp start->impact)
var start_x: int = 0
var impact_x: int = 0            ## lobbed shots: landing position (tracks the target while alive)
var speed: int = 0               ## direct shots: units per tick
var damage: int = 0
var source_flora_id: int = 0
var target_id: int = -1          ## lobbed shots: tracked enemy id (-1 if none)
var flight_ticks_left: int = 0   ## lobbed shots: ticks remaining until impact
var total_flight_ticks: int = 0  ## lobbed shots: initial flight duration (for view interpolation)
var splash_radius: int = 0
var ignores_armor: bool = false
var hits_air: bool = false       ## direct shots only: can collide with flying enemies
var is_lobbed: bool = false
var alive: bool = true
