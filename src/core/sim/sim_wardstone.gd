class_name SimWardstone
extends RefCounted
## One lane's last line of defense. Fires once when an enemy reaches the threshold.

var lane: int = 0
var armed: bool = true
var triggered_tick: int = -1


func _init(p_lane: int = 0, p_armed: bool = true) -> void:
	lane = p_lane
	armed = p_armed
