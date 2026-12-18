class_name SliceBot
extends RefCounted
## Deterministic scripted player for the M2 Hearthgarden slice levels.
##
## Used by tests and tools only (never by the shipped simulation). Each tick it
## collects every Lumen drop, fires Heartwood abilities when a simple heuristic
## says they are worth it, and queues the first build-order entry that is
## currently plantable. Given the same seed and plan it always produces the
## same command log.

const LB: StringName = &"lanternbud"
const TH: StringName = &"thistle_slinger"
const BW: StringName = &"bramble_bulwark"
const CB: StringName = &"cinderbloom"
const FF: StringName = &"frostfern"
const TB: StringName = &"twinbell"
const CT: StringName = &"caltrop_creeper"
const HR: StringName = &"heartroot"

## Build orders: [flora kind, lane, column]. Duplicate entries for the same cell
## are intentional: the bot replants a destroyed blocker when the card is ready.
const PLANS: Dictionary = {
	&"hearthgarden_1_1": [
		[TH, 2, 2],
		[LB, 2, 0],
		[LB, 1, 0],
		[TH, 1, 2],
		[LB, 3, 1],
		[TB, 0, 1],      # high ground; covers lanes 0-1
		[TB, 3, 2],      # covers lanes 2-4
		[LB, 4, 0],
		[TH, 4, 3],      # high ground
		[FF, 2, 4],
		[TH, 3, 3],
		[LB, 0, 0],
		[TB, 1, 1],      # covers lanes 0-2
		[BW, 2, 5],
		[BW, 3, 5],
		[BW, 1, 5],
		[BW, 0, 5],
		[BW, 4, 5],
		[TH, 0, 3],
		[TH, 1, 3],
		[TH, 3, 4],
		[TH, 0, 4],
		[TH, 4, 4],
		[TH, 1, 4],
		[TH, 2, 5],
		[LB, 2, 1],
		[LB, 4, 1],
		[TB, 2, 1],
		[BW, 2, 5],
		[BW, 3, 5],
		[BW, 1, 5],
		[BW, 0, 5],
		[BW, 4, 5],
	],
	&"hearthgarden_1_2": [
		[TH, 2, 3],
		[LB, 2, 0],
		[LB, 1, 0],
		[TH, 1, 2],
		[LB, 3, 1],
		[TB, 0, 1],      # high ground; covers lanes 0-1
		[TB, 4, 2],      # covers lanes 3-4
		[CB, 2, 1],
		[FF, 2, 4],
		[TH, 4, 1],
		[LB, 4, 0],
		[TH, 3, 2],
		[TH, 0, 3],
		[BW, 2, 5],
		[BW, 1, 4],
		[CT, 1, 5],
		[BW, 3, 4],
		[CT, 3, 5],
		[CT, 0, 4],
		[TH, 4, 3],
		[CT, 4, 5],
		[TB, 1, 2],
		[TH, 2, 1],
		[TH, 1, 3],
		[TH, 3, 3],      # high ground
		[CB, 1, 1],
		[CB, 4, 1],
		[CB, 0, 2],
		[CB, 3, 1],
		[TB, 2, 3],
		[BW, 2, 5],
		[BW, 1, 4],
		[BW, 3, 4],
	],
	&"hearthgarden_1_3": [
		[TH, 2, 2],
		[LB, 2, 0],
		[LB, 1, 0],
		[TH, 1, 3],
		[LB, 3, 1],
		[TB, 0, 1],      # high ground; covers lanes 0-1
		[TH, 4, 2],
		[TB, 4, 1],      # covers lanes 3-4
		[TH, 3, 2],      # high ground
		[CB, 2, 1],
		[HR, 2, 4],
		[FF, 2, 5],
		[LB, 4, 0],
		[BW, 1, 4],
		[CT, 1, 5],
		[BW, 3, 4],
		[CT, 3, 5],
		[TH, 0, 3],
		[CT, 0, 4],
		[TH, 4, 3],
		[CT, 4, 5],
		[BW, 2, 6],      # first wall in the Stag's lane
		[TB, 1, 2],
		[TH, 2, 1],
		[CB, 4, 1],
		[TB, 3, 3],
		[CB, 0, 2],
		[CB, 3, 1],
		[TH, 0, 4],
		[TH, 4, 5],
		[LB, 2, 3],
		[BW, 2, 6],
		[BW, 2, 5],
		[BW, 1, 4],
		[BW, 3, 4],
	],
	&"hearthgarden_1_4": [
		[TH, 2, 3],
		[LB, 2, 0],
		[LB, 1, 1],
		[TH, 1, 3],
		[LB, 3, 0],      # shade plot
		[TB, 0, 4],      # high ground; covers lanes 0-1
		[TH, 4, 2],
		[TB, 4, 4],      # high ground; covers lanes 3-4
		[TH, 3, 2],
		[CB, 2, 1],
		[HR, 2, 5],
		[FF, 2, 6],
		[LB, 4, 0],
		[BW, 1, 5],
		[CT, 1, 6],
		[BW, 3, 4],
		[CT, 3, 5],
		[TH, 0, 3],
		[CT, 0, 5],
		[TH, 4, 3],
		[CT, 4, 5],
		[BW, 2, 7],      # the right-hand pond forces walls forward
		[TB, 1, 2],
		[TH, 2, 1],
		[CB, 4, 2],
		[TB, 3, 2],
		[CB, 0, 2],
		[CB, 3, 1],
		[TH, 0, 6],
		[TH, 4, 6],
		[LB, 4, 3],
		[BW, 2, 7],
		[BW, 2, 6],
		[BW, 2, 8],
		[BW, 1, 5],
		[BW, 3, 4],
		[BW, 0, 6],
		[BW, 4, 5],
	],
	&"hearthgarden_1_5": [
		[TH, 2, 3],
		[LB, 2, 0],
		[LB, 1, 0],
		[TH, 1, 3],
		[LB, 3, 0],      # shade plot
		[TB, 0, 0],      # high ground; covers lanes 0-1
		[TH, 4, 2],
		[TB, 4, 1],      # high ground; covers lanes 3-4
		[TH, 3, 2],
		[CB, 2, 2],
		[HR, 2, 4],
		[FF, 2, 6],
		[LB, 4, 0],
		[BW, 1, 4],
		[CT, 1, 7],
		[BW, 3, 4],
		[CT, 3, 6],
		[TH, 0, 3],
		[CT, 0, 6],
		[TH, 4, 3],
		[CT, 4, 5],
		[BW, 2, 6],      # first wall in front of the stone plot's lane
		[TB, 1, 4],
		[TH, 2, 4],      # occupied once Heartroot lands; falls through to later rows
		[CB, 4, 3],
		[TB, 3, 3],
		[CB, 0, 2],
		[CB, 3, 1],
		[TH, 0, 7],
		[TH, 4, 7],
		[LB, 2, 7],
		[BW, 2, 6],
		[BW, 2, 7],
		[BW, 1, 4],
		[BW, 3, 4],
		[BW, 0, 5],
		[BW, 4, 4],
	],
	&"hearthgarden_1_6": [
		[TH, 2, 3],
		[LB, 2, 0],
		[LB, 1, 0],
		[TH, 1, 3],
		[LB, 3, 0],      # shade plot
		[TB, 0, 0],      # high ground; covers lanes 0-1
		[TH, 4, 2],
		[TB, 4, 1],      # high ground; covers lanes 3-4
		[TH, 3, 3],
		[CB, 2, 1],
		[HR, 2, 4],
		[FF, 2, 6],
		[LB, 4, 0],
		[BW, 1, 5],
		[CT, 1, 7],
		[BW, 3, 4],
		[CT, 3, 5],
		[TH, 0, 4],
		[CT, 0, 6],
		[TH, 4, 4],
		[CT, 4, 6],
		[BW, 2, 6],      # first wall in the Stag's lane
		[TB, 1, 2],
		[TH, 2, 1],
		[CB, 4, 3],
		[TB, 3, 3],
		[CB, 0, 2],
		[CB, 3, 1],
		[TH, 0, 7],
		[TH, 4, 7],
		[LB, 3, 1],
		[BW, 2, 6],
		[BW, 2, 7],
		[BW, 1, 5],
		[BW, 3, 4],
		[BW, 0, 6],
		[BW, 4, 6],
		[BW, 2, 8],
	],
}

## Safety cap: every slice level should end well before 8 minutes (28,800 ticks).
const MAX_TICKS: int = 28800


static func step(sim: BattleSim, level_id: StringName) -> void:
	for drop in sim.lumen_drops:
		sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
	_maybe_use_abilities(sim)
	var plan: Array = PLANS.get(level_id, [])
	for action in plan:
		var kind: StringName = action[0]
		var lane: int = int(action[1])
		var column: int = int(action[2])
		var rejection: StringName = sim.get_plant_rejection(kind, lane, column)
		if rejection == &"":
			sim.enqueue_command({"type": "plant_flora", "flora": String(kind), "lane": lane, "column": column})
			break
		if rejection == &"not_enough_lumen":
			# Save up for the next unfinished build-order entry instead of
			# spending the Lumen on cheaper entries further down the plan.
			break
		# card_recharging / cell_occupied / not_plantable / not_in_loadout:
		# nothing to do for this entry right now, try the next one.


static func _maybe_use_abilities(sim: BattleSim) -> void:
	if sim.has_ability(&"dawnlance") and sim.get_ability_cooldown_remaining(&"dawnlance") == 0:
		var best_lane: int = -1
		var best_x: int = 999999
		var counts: Dictionary = {}
		for enemy in sim.enemies:
			if not enemy.alive:
				continue
			counts[enemy.lane] = int(counts.get(enemy.lane, 0)) + 1
			if enemy.pos_x < best_x:
				best_x = enemy.pos_x
				best_lane = enemy.lane
		if best_lane >= 0 and (best_x <= 4500 or int(counts.get(best_lane, 0)) >= 3):
			# Hold the lance for the boss if it is already in a lane and healthy.
			var boss_lane: int = -1
			for enemy in sim.enemies:
				if enemy.alive and enemy.behavior == &"charger":
					boss_lane = enemy.lane
					break
			var lane_to_hit: int = boss_lane if boss_lane >= 0 else best_lane
			sim.enqueue_command({"type": "use_ability", "ability": "dawnlance", "lane": lane_to_hit})

	if sim.has_ability(&"raincall") and sim.get_ability_cooldown_remaining(&"raincall") == 0:
		var missing: int = 0
		for plant in sim.flora:
			if plant.alive:
				missing += maxi(plant.max_hp - plant.hp, 0)
		var threat: bool = false
		var any_alive: bool = false
		for enemy in sim.enemies:
			if not enemy.alive:
				continue
			any_alive = true
			if enemy.pos_x <= 2200:
				threat = true
				break
		if any_alive and (threat or missing >= 60):
			sim.enqueue_command({"type": "use_ability", "ability": "raincall"})
