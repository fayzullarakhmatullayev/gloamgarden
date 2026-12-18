extends "res://tests/framework/test_case.gd"

## Drives the greybox level with the shared deterministic bot (GreyboxBot).

func _run_greybox(seed_value: int) -> Dictionary:
	var sim := BattleSim.new(seed_value, M1Catalog.greybox_level())
	var history: Array[String] = []
	var event_signature: Array[String] = []
	for _t in range(1, GreyboxBot.MAX_TICKS + 1):
		if sim.is_finished():
			break
		GreyboxBot.step(sim)
		sim.tick()
		for event in sim.drain_events():
			event_signature.append("%d:%s" % [event.tick, event.type])
		if sim.current_tick % 600 == 0:
			history.append(sim.get_state_hash())
	return {
		"sim": sim,
		"hash": sim.get_state_hash(),
		"history": history,
		"events": event_signature,
		"log": sim.get_command_log(),
	}


func _replay(seed_value: int, log: Array[Dictionary], final_tick: int) -> Dictionary:
	var replay := BattleSim.new(seed_value, M1Catalog.greybox_level())
	var event_signature: Array[String] = []
	var log_index: int = 0
	for t in range(1, final_tick + 1):
		while log_index < log.size() and int(log[log_index]["tick"]) == t:
			replay.enqueue_command(log[log_index]["command"])
			log_index += 1
		replay.tick()
		for event in replay.drain_events():
			event_signature.append("%d:%s" % [event.tick, event.type])
	return {
		"sim": replay,
		"hash": replay.get_state_hash(),
		"events": event_signature,
		"replayed_commands": log_index,
	}


func test_greybox_bot_run_twice_is_identical_and_replayable() -> void:
	var a: Dictionary = _run_greybox(424242)
	var sim_a: BattleSim = a["sim"]
	assert_true(sim_a.is_won, "bot should win the greybox level (tick=%d, lost=%s, tick=%d, cleared waves=%d/%d, killed=%d, spawned=%d)" % [
		sim_a.current_tick, str(sim_a.is_lost), sim_a.lost_tick,
		int(sim_a.get_wave_status().get("cleared_count", -1)), sim_a.waves.size(),
		sim_a.enemies_killed, sim_a.enemies_spawned,
	])
	assert_false(sim_a.is_lost)
	assert_true(sim_a.won_tick > 6600, "victory cannot happen before the last wave starts")
	if not sim_a.is_won:
		return

	assert_eq(sim_a.waves.size(), 4)
	for wave in sim_a.waves:
		assert_eq(wave["cleared"], true)
		assert_eq(int(wave["alive"]), 0)
		assert_eq(int(wave["spawned"]), int(wave["total_spawns"]))
	assert_eq(sim_a.enemies_spawned, 28)
	assert_eq(sim_a.enemies_killed, 28, "bot wins by killing, not by Wardstone sweeps or breaches")
	assert_eq(sim_a.enemies_removed, 28)
	assert_eq(sim_a.wardstones_triggered_count, 0)
	assert_eq(sim_a.lost_tick, -1)
	assert_gt(float(sim_a.flora_planted_count), 0.0)
	assert_gt(float(sim_a.lumen_collected_total), 0.0)

	# Second identical run.
	var b: Dictionary = _run_greybox(424242)
	assert_eq(a["hash"], b["hash"], "identical seed + bot must produce the same final hash")
	assert_eq(a["history"], b["history"], "checkpoint hashes every 600 ticks must match")
	assert_eq(a["events"], b["events"], "event streams must match")
	assert_eq(a["log"], b["log"], "command logs must match")
	assert_eq((a["history"] as Array).size(), sim_a.current_tick / 600)

	# Replaying only the command log reproduces the exact same battle.
	var log: Array[Dictionary] = a["log"]
	assert_gt(float(log.size()), 0.0)
	var replayed: Dictionary = _replay(424242, log, sim_a.current_tick)
	assert_eq(int(replayed["replayed_commands"]), log.size(), "every logged command was replayed")
	assert_eq(replayed["hash"], a["hash"], "replayed final hash must match")
	assert_eq(replayed["events"], a["events"], "replayed event stream must match")
	var replay_sim: BattleSim = replayed["sim"]
	assert_eq(replay_sim.current_tick, sim_a.current_tick)
	assert_eq(replay_sim.is_won, true)
	assert_eq(replay_sim.won_tick, sim_a.won_tick)
	assert_eq(replay_sim.get_command_log(), log)


func test_greybox_bot_with_other_seed_also_wins_and_diverges() -> void:
	# A second seed changes only sky-drop placement; the bot must still win.
	var a: Dictionary = _run_greybox(424242)
	var c: Dictionary = _run_greybox(7)
	var sim_c: BattleSim = c["sim"]
	assert_true(sim_c.is_won, "bot should win with seed 7 too (tick=%d, lost=%s, tick=%d, cleared=%d/%d, killed=%d)" % [
		sim_c.current_tick, str(sim_c.is_lost), sim_c.lost_tick,
		int(sim_c.get_wave_status().get("cleared_count", -1)), sim_c.waves.size(), sim_c.enemies_killed,
	])
	assert_ne(c["hash"], a["hash"], "different sky-drop seed should produce a different run")


func test_scripted_m1_commands_replay_identically() -> void:
	# A small hand-written session mixing plants, a shovel, Lumen collection and
	# a wave, replayed purely from the command log.
	var config := {
		"starting_lumen": 500,
		"lumen_enabled": true,
		"lumen_first_tick": 20,
		"lumen_interval_ticks": 100,
		"lumen_ttl_ticks": 150,
		"waves": [
			{
				"start_tick": 60,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": "gloamling"},
					{"delay": 30, "lane": 2, "kind": "skitter"},
					{"delay": 60, "lane": 4, "kind": "gloamling"},
				],
			},
		],
	}
	# Sky drops spawn at ticks 20, 120, 220, 320, 420, 520, 620 and expire 150
	# ticks later (drop ids 1..7). The Lanternbud planted at tick 41 produces its
	# first drop at tick 520 (id 8). Commands run before sky drops are placed, so
	# drops 4 and 5 (both alive on tick 421) are collected one tick after id 5
	# spawns.
	var script: Dictionary = {
		1: [
			{"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 2},
			{"type": "plant_flora", "flora": "bramble_bulwark", "lane": 2, "column": 3},
		],
		25: [{"type": "collect_lumen", "drop_id": 1}],
		40: [{"type": "shovel", "lane": 2, "column": 3}],
		41: [
			{"type": "plant_flora", "flora": "cinderbloom", "lane": 2, "column": 3},
			{"type": "plant_flora", "flora": "lanternbud", "lane": 2, "column": 0},
		],
		130: [{"type": "collect_lumen", "drop_id": 2}],
		301: [{"type": "plant_flora", "flora": "thistle_slinger", "lane": 2, "column": 1}],
		421: [{"type": "collect_lumen", "drop_id": 4}, {"type": "collect_lumen", "drop_id": 5}],
	}

	var original := BattleSim.new(99, config)
	var original_events: Array[String] = []
	for t in range(1, 640):
		if script.has(t):
			for command in script[t]:
				original.enqueue_command(command)
		original.tick()
		for event in original.drain_events():
			original_events.append("%d:%s" % [event.tick, event.type])

	var log: Array[Dictionary] = original.get_command_log()
	assert_eq(log.size(), 10, "every scripted command is logged, accepted or rejected")
	assert_eq(original.flora_planted_count, 5, "all five plants were accepted")
	assert_eq(original.flora_lost_count, 1, "the shoveled bulwark counts as lost")
	assert_eq(original.flora.size(), 4)
	assert_eq(original.lumen, 150, "500 - 150 + 25 - 200 + 25 - 100 + 50")
	assert_eq(original.enemies_spawned, 3)

	var replay := BattleSim.new(99, config)
	var replay_events: Array[String] = []
	var log_index: int = 0
	for t in range(1, 640):
		while log_index < log.size() and int(log[log_index]["tick"]) == t:
			replay.enqueue_command(log[log_index]["command"])
			log_index += 1
		replay.tick()
		for event in replay.drain_events():
			replay_events.append("%d:%s" % [event.tick, event.type])

	assert_eq(log_index, log.size())
	assert_eq(replay.get_state_hash(), original.get_state_hash())
	assert_eq(replay_events, original_events)
	assert_eq(replay.get_command_log(), log)

	# And a twin run of the same script matches too.
	var twin := BattleSim.new(99, config)
	for t in range(1, 640):
		if script.has(t):
			for command in script[t]:
				twin.enqueue_command(command)
		twin.tick()
		twin.drain_events()
	assert_eq(twin.get_state_hash(), original.get_state_hash())
