extends SceneTree
## Human-readable headless simulation run (the M0 "does it tick?" demo).
##
## Usage:
##   godot --headless --path . --script res://tools/sim_demo.gd
##
## Runs a scripted 75-second battle with a simple Lumen-collecting bot twice,
## prints a summary, and verifies both runs produce the same state hash.

const SEED: int = 20261218
const TOTAL_TICKS: int = 60 * 75


func _init() -> void:
	var first: Dictionary = _run_demo()
	var second: Dictionary = _run_demo()

	print("=== Gloamgarden M0 headless sim demo ===")
	print("seed: %d | ticks: %d (%.1f s simulated)" % [SEED, TOTAL_TICKS, float(TOTAL_TICKS) / 60.0])
	print("final tick: %d | lost: %s (tick %d, lane %d)" % [
		int(first["tick"]), str(first["lost"]), int(first["lost_tick"]), int(first["breached_lane"]),
	])
	print("Lumen collected: %d (in bank: %d) | enemies spawned: %d, removed: %d, still marching: %d" % [
		int(first["collected"]), int(first["lumen"]), int(first["spawned"]), int(first["removed"]), int(first["alive"]),
	])
	print("Wardstones triggered: %d | commands logged: %d" % [int(first["wardstones"]), int(first["log"])])
	print("")
	print("events:")
	var counts: Dictionary = first["counts"]
	var event_names: Array = counts.keys()
	event_names.sort()
	for event_name in event_names:
		print("  %-24s %d" % [str(event_name), int(counts[event_name])])
	print("")
	print("state hash (run 1): %s" % str(first["hash"]))
	print("state hash (run 2): %s" % str(second["hash"]))

	var deterministic: bool = str(first["hash"]) == str(second["hash"]) and first["counts"] == second["counts"]
	if deterministic:
		print("determinism check: PASS")
		quit(0)
	else:
		print("determinism check: FAIL")
		quit(1)


func _run_demo() -> Dictionary:
	var sim := BattleSim.new(SEED, _demo_config())
	var counts: Dictionary = {}

	for t in range(1, TOTAL_TICKS + 1):
		# Bot: collect every active drop once per second.
		if t % 60 == 0:
			for drop in sim.lumen_drops:
				sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
		sim.tick()
		for event in sim.drain_events():
			var key: String = str(event.type)
			counts[key] = int(counts.get(key, 0)) + 1

	return {
		"hash": sim.get_state_hash(),
		"tick": sim.current_tick,
		"counts": counts,
		"lumen": sim.lumen,
		"collected": sim.lumen_collected_total,
		"spawned": sim.enemies_spawned,
		"removed": sim.enemies_removed,
		"wardstones": sim.wardstones_triggered_count,
		"alive": sim.enemies.size(),
		"lost": sim.is_lost,
		"lost_tick": sim.lost_tick,
		"breached_lane": sim.breached_lane,
		"log": sim.get_command_log().size(),
	}


func _demo_config() -> Dictionary:
	# Five first-arrivals spend all five Wardstones; three late arrivals follow.
	# The earliest late arrival breaches lane 1 at tick 4224 (~70.4 s).
	return {
		"spawns": [
			{"tick": 60, "lane": 0, "kind": "gloamling", "x": 600, "speed": 3},
			{"tick": 300, "lane": 1, "kind": "skitter", "x": 900, "speed": 4},
			{"tick": 700, "lane": 2, "kind": "barkback", "x": 1800, "speed": 3},
			{"tick": 1000, "lane": 3, "kind": "gloamling", "x": 2100, "speed": 5},
			{"tick": 1500, "lane": 4, "kind": "gloamling", "x": 4500, "speed": 3},
			{"tick": 4150, "lane": 1, "kind": "gloamling", "x": 300, "speed": 4},
			{"tick": 4200, "lane": 2, "kind": "gloamling", "x": 600, "speed": 3},
			{"tick": 4300, "lane": 0, "kind": "gloamling", "x": 400, "speed": 3},
		],
		"lumen_enabled": true,
		"lumen_first_tick": 150,
		"lumen_interval_ticks": 420,
		"lumen_ttl_ticks": 480,
		"lumen_value": 25,
		"lumen_max_drops": 12,
	}
