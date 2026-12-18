extends SceneTree
## Headless playthrough of the M1 greybox level by the deterministic bot.
##
## Usage:
##   godot --headless --path . --script res://tools/greybox_demo.gd
##
## Proves the shipped M1 level is completable by a simple rules-only player and
## prints a summary plus the final state hash (exit 0 on victory, 1 otherwise).

const SEED: int = 424242


func _init() -> void:
	var config: Dictionary = M1Catalog.greybox_level()
	var sim := BattleSim.new(SEED, config)
	var event_counts: Dictionary = {}

	for _t in range(1, GreyboxBot.MAX_TICKS + 1):
		if sim.is_finished():
			break
		GreyboxBot.step(sim)
		sim.tick()
		for event in sim.drain_events():
			event_counts[event.type] = int(event_counts.get(event.type, 0)) + 1

	print("=== Gloamgarden M1 greybox bot playthrough ===")
	print("level: %s" % str(config.get("name", "?")))
	print("seed: %d | bot plan entries: %d" % [SEED, GreyboxBot.PLAN.size()])
	print("result: %s at tick %d (%.1f s simulated)" % [
		"VICTORY" if sim.is_won else ("DEFEAT" if sim.is_lost else "UNFINISHED"),
		sim.current_tick, SimConstants.ticks_to_seconds(sim.current_tick),
	])
	print("waves cleared: %d/%d | enemies spawned: %d, killed: %d | Wardstones triggered: %d" % [
		int(sim.get_wave_status().get("cleared_count", 0)), sim.waves.size(),
		sim.enemies_spawned, sim.enemies_killed, sim.wardstones_triggered_count,
	])
	print("flora planted: %d, lost: %d, standing: %d | Lumen collected: %d" % [
		sim.flora_planted_count, sim.flora_lost_count, sim.flora.size(), sim.lumen_collected_total,
	])
	print("commands executed: %d" % sim.get_command_log().size())
	print("events:")
	for event_name in event_counts:
		print("  %-24s %d" % [String(event_name), int(event_counts[event_name])])
	print("state hash: %s" % sim.get_state_hash())
	quit(0 if sim.is_won else 1)
