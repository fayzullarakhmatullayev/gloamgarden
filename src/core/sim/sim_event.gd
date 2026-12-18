class_name SimEvent
extends RefCounted
## One presentation-facing event emitted by the simulation.
## Events are drained by the view layer and never fed back into sim logic.

var type: StringName
var tick: int
var data: Dictionary


func _init(event_type: StringName = &"", event_tick: int = 0, event_data: Dictionary = {}) -> void:
	type = event_type
	tick = event_tick
	data = event_data
