class_name SimLumenDrop
extends RefCounted
## A Lumen mote resting on the field, waiting to be collected before it fades.

var id: int = 0
var lane: int = 0
var pos_x: int = 0  ## 1/1000 column units
var value: int = 0
var spawn_tick: int = 0
var expires_tick: int = 0
## Where the drop came from: &"sky" or &"lanternbud". Spawn-time metadata (not
## part of the state hash) so presentation can show sky stars falling from the
## top while Lanternbud stars fade in beside the plant.
var source: StringName = &"sky"
var source_flora_id: int = 0
