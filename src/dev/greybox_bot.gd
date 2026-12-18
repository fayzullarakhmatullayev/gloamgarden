class_name GreyboxBot
extends RefCounted
## Deterministic scripted player for the M1 greybox level.
##
## Used by tests and tools only (never by the shipped simulation). Each tick it
## collects every Lumen drop and, if possible, queues the first build-order
## entry that is currently plantable. Given the same seed and plan it always
## produces the same command log.

## Build order: [flora kind, lane, column].
const PLAN: Array[Array] = [
	[&"thistle_slinger", 2, 2],
	[&"lanternbud", 2, 0],
	[&"lanternbud", 1, 0],
	[&"lanternbud", 3, 0],
	[&"thistle_slinger", 1, 2],
	[&"thistle_slinger", 3, 2],
	[&"lanternbud", 0, 0],
	[&"lanternbud", 4, 0],
	[&"thistle_slinger", 0, 2],
	[&"thistle_slinger", 4, 2],
	[&"bramble_bulwark", 2, 4],
	[&"bramble_bulwark", 1, 4],
	[&"bramble_bulwark", 3, 4],
	[&"thistle_slinger", 2, 3],
	[&"thistle_slinger", 1, 3],
	[&"thistle_slinger", 3, 3],
	[&"cinderbloom", 2, 1],
	[&"bramble_bulwark", 0, 4],
	[&"bramble_bulwark", 4, 4],
	[&"thistle_slinger", 0, 3],
	[&"thistle_slinger", 4, 3],
	[&"cinderbloom", 1, 1],
	[&"cinderbloom", 3, 1],
	[&"cinderbloom", 0, 1],
	[&"cinderbloom", 4, 1],
]

## Safety cap: the greybox level should end well before 15,000 ticks (250 s).
const MAX_TICKS: int = 15000


static func step(sim: BattleSim) -> void:
	for drop in sim.lumen_drops:
		sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
	for action in PLAN:
		var kind: StringName = action[0]
		var lane: int = int(action[1])
		var column: int = int(action[2])
		if sim.get_plant_rejection(kind, lane, column) == &"":
			sim.enqueue_command({"type": "plant_flora", "flora": String(kind), "lane": lane, "column": column})
			break
