extends "res://tests/framework/test_case.gd"


func _make_config(lane_offset: int = 0) -> Dictionary:
	var spawns: Array = []
	for i in 36:
		spawns.append({
			"tick": 20 + i * 37,
			"lane": (i * 3 + lane_offset) % 5,
			"kind": ["gloamling", "skitter", "barkback"][i % 3],
			"x": 9500 + (i % 4) * 150,
			"speed": 2 + (i % 4),
			"hp": 60 + i * 7,
		})
	return {
		"spawns": spawns,
		"lumen_enabled": true,
		"lumen_first_tick": 45,
		"lumen_interval_ticks": 75,
		"lumen_ttl_ticks": 300,
		"lumen_value": 25,
		"lumen_max_drops": 6,
	}


## Runs a seeded battle with a deterministic bot: every `collect_every` ticks it
## queues a collect command for each active Lumen drop. Returns the final sim,
## checkpoint hashes, an event signature list, and the executed command log.
func _run_scripted(seed_value: int, ticks: int, collect_every: int) -> Dictionary:
	var sim := BattleSim.new(seed_value, _make_config())
	var history: Array[String] = []
	var event_signature: Array[String] = []

	for t in range(1, ticks + 1):
		if collect_every > 0 and t % collect_every == 0:
			for drop in sim.lumen_drops:
				sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
		sim.tick()
		for event in sim.drain_events():
			event_signature.append("%d:%s" % [event.tick, event.type])
		if t % 100 == 0:
			history.append(sim.get_state_hash())

	return {
		"sim": sim,
		"hash": sim.get_state_hash(),
		"history": history,
		"events": event_signature,
		"log": sim.get_command_log(),
	}


func test_identical_seed_and_commands_produce_identical_state() -> void:
	var a: Dictionary = _run_scripted(42, 900, 30)
	var b: Dictionary = _run_scripted(42, 900, 30)

	var sim_a: BattleSim = a["sim"]
	var sim_b: BattleSim = b["sim"]
	assert_eq(a["hash"], b["hash"], "final state hashes must match")
	assert_eq(a["history"], b["history"], "checkpoint hashes must match")
	assert_eq(a["events"], b["events"], "event streams must match")
	assert_eq(a["log"], b["log"], "command logs must match")

	assert_eq(a["history"].size(), 9)
	assert_ne(a["history"][0], a["history"][8], "the state actually evolves")
	assert_eq(sim_a.current_tick, 900)
	assert_eq(sim_b.current_tick, 900)
	assert_false(sim_a.is_lost)
	# Spawns are at ticks 20, 57, 94, ... so exactly 24 have spawned by tick 900,
	# and the earliest of them is still far from the threshold.
	assert_eq(sim_a.enemies_spawned, 24)
	assert_eq(sim_a.enemies_removed, 0)
	assert_eq(sim_a.enemies.size(), 24)
	assert_eq(sim_a.wardstones_triggered_count, 0)
	assert_gt(float(sim_a.lumen_collected_total), 0.0, "the bot collected Lumen")
	assert_gt(float(a["events"].size()), 0.0, "events were emitted")
	assert_eq(sim_a.get_command_log().size(), a["log"].size())


func test_different_seeds_diverge() -> void:
	var a: Dictionary = _run_scripted(42, 600, 30)
	var b: Dictionary = _run_scripted(43, 600, 30)
	assert_ne(a["hash"], b["hash"], "different seeds must not collide")
	assert_ne(a["history"], b["history"])


func test_replay_from_command_log_reproduces_state_and_events() -> void:
	var ticks: int = 900
	var original: Dictionary = _run_scripted(42, ticks, 30)
	var log: Array[Dictionary] = original["log"]
	assert_gt(float(log.size()), 0.0, "expected a non-empty command log")

	var replay := BattleSim.new(42, _make_config())
	var log_index: int = 0
	var replay_events: Array[String] = []

	for t in range(1, ticks + 1):
		while log_index < log.size() and int(log[log_index]["tick"]) == t:
			replay.enqueue_command(log[log_index]["command"])
			log_index += 1
		replay.tick()
		for event in replay.drain_events():
			replay_events.append("%d:%s" % [event.tick, event.type])

	assert_eq(log_index, log.size(), "every logged command was replayed")
	assert_eq(replay.current_tick, ticks)
	assert_eq(replay.get_state_hash(), original["hash"], "replayed state hash must match")
	assert_eq(replay_events, original["events"], "replayed event stream must match")
	assert_eq(replay.get_command_log(), log, "replay produces the same command log")


func test_state_hash_is_sensitive_to_state_but_not_to_undrained_events() -> void:
	var a := BattleSim.new(7, _make_config())
	var b := BattleSim.new(7, _make_config())
	var c := BattleSim.new(7, _make_config())
	a.advance(50)
	b.advance(50)
	c.advance(50)
	c.drain_events()
	assert_eq(a.get_state_hash(), b.get_state_hash())
	assert_eq(a.get_state_hash(), c.get_state_hash(), "draining presentation events must not change state")
	b.tick()
	assert_ne(b.get_state_hash(), a.get_state_hash(), "one extra tick must change the hash")


func test_command_log_is_a_defensive_copy() -> void:
	var sim := BattleSim.new(11, {
		"lumen_first_tick": 1,
		"lumen_interval_ticks": 1000,
	})
	sim.advance(1)
	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()

	var log_copy: Array[Dictionary] = sim.get_command_log()
	assert_eq(log_copy.size(), 1)
	log_copy[0]["tick"] = 99999
	log_copy[0]["command"]["drop_id"] = -123
	log_copy.clear()

	var fresh: Array[Dictionary] = sim.get_command_log()
	assert_eq(fresh.size(), 1, "mutating a returned log must not affect the sim")
	assert_eq(int(fresh[0]["tick"]), 2)
	assert_eq(int(fresh[0]["command"]["drop_id"]), 1)
	assert_eq(sim.lumen, 25)


func test_long_run_remains_deterministic() -> void:
	var a: Dictionary = _run_scripted(2026, 3600, 45)
	var b: Dictionary = _run_scripted(2026, 3600, 45)
	assert_eq(a["hash"], b["hash"])
	assert_eq(a["history"], b["history"])
	assert_eq(a["events"], b["events"])
	var sim: BattleSim = a["sim"]
	assert_eq(sim.current_tick, 3600)
	assert_false(sim.is_lost)
	assert_eq(sim.enemies_spawned, 36)
	assert_gt(float(sim.lumen_collected_total), 0.0)
