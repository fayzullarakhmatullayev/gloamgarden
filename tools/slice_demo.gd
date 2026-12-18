extends SceneTree
## Headless playthrough of the three M2 Hearthgarden slice levels using the
## deterministic SliceBot. Exits non-zero if any level is not won.
##
## Usage: godot --headless --path . --script res://tools/slice_demo.gd

const SEEDS: Dictionary = {
	&"hearthgarden_1_1": 1101,
	&"hearthgarden_1_2": 1202,
	&"hearthgarden_1_3": 1303,
	&"hearthgarden_1_4": 1404,
	&"hearthgarden_1_5": 1505,
	&"hearthgarden_1_6": 1606,
}


func _init() -> void:
	var verbose: bool = OS.get_cmdline_user_args().has("--verbose")
	var all_won: bool = true
	for level_id in M2Catalog.level_ids():
		var seed_value: int = int(SEEDS.get(level_id, 1))
		var sim := BattleSim.new(seed_value, M2Catalog.level(level_id))
		var ticks: int = 0
		var split_count: int = 0
		var ability_count: int = 0
		while not sim.is_finished() and ticks < SliceBot.MAX_TICKS:
			SliceBot.step(sim, level_id)
			sim.tick()
			ticks += 1
			for event in sim.drain_events():
				if event.type == &"enemy_split":
					split_count += 1
				elif event.type == &"ability_used":
					ability_count += 1
				if verbose:
					match event.type:
						&"flora_planted":
							print("  [%d] planted %s lane %d col %d" % [event.tick, event.data["kind"], event.data["lane"], event.data["column"]])
						&"wave_started":
							print("  [%d] wave %d/%d started (%d)" % [event.tick, event.data["wave_index"], event.data["total_waves"], event.data["enemy_count"]])
						&"wave_cleared":
							print("  [%d] wave %d cleared" % [event.tick, event.data["wave_index"]])
						&"wardstone_triggered":
							print("  [%d] WARDSTONE lane %d swept %s" % [event.tick, event.data["lane"], str(event.data["enemy_ids"])])
						&"flora_died":
							print("  [%d] flora died: %s lane %d col %d (%s)" % [event.tick, event.data["kind"], event.data["lane"], event.data["column"], event.data["reason"]])
						&"dusk_changed":
							print("  [%d] dusk -> %s" % [event.tick, event.data["name"]])
						&"boss_telegraph":
							print("  [%d] boss telegraph (phase %d)" % [event.tick, event.data["phase"]])
						&"boss_impact":
							print("  [%d] boss impact on %s col %d destroyed=%s" % [event.tick, event.data["flora_id"], event.data["column"], str(event.data["destroyed"])])
						&"boss_phase_changed":
							print("  [%d] boss phase 2 (hp %d)" % [event.tick, event.data["hp"]])
						&"boss_staggered":
							print("  [%d] boss staggered" % [event.tick])
						&"enemy_died":
							if event.data["kind"] == &"rootbound_stag":
								print("  [%d] BOSS DIED" % [event.tick])
						&"ability_used":
							print("  [%d] ability %s" % [event.tick, event.data["ability"]])
		var standing: int = 0
		for plant in sim.flora:
			if plant.alive:
				standing += 1
		var armed: int = 0
		for stone in sim.wardstones:
			if stone.armed:
				armed += 1
		var status: String = "VICTORY" if sim.is_won else ("DEFEAT" if sim.is_lost else "TIMEOUT")
		print("%s: %s at tick %d (%.1f s) | seed %d | planted %d lost %d standing %d | lumen %d | wardstones armed %d/5 | kills %d removed %d | split %d abilities %d | hash %s" % [
			level_id, status, sim.current_tick, float(sim.current_tick) / 60.0, seed_value,
			sim.flora_planted_count, sim.flora_lost_count, standing, sim.lumen,
			armed, sim.enemies_killed, sim.enemies_removed, split_count, ability_count, sim.get_state_hash(),
		])
		if not sim.is_won:
			all_won = false
			if sim.is_lost:
				print("  lost at tick %d in lane %d" % [sim.lost_tick, sim.breached_lane])
	quit(0 if all_won else 1)
