extends "res://tests/framework/test_case.gd"


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _assert_wave_status(sim: BattleSim, total: int, cleared_count: int, active_index: int, next_index: int, next_in_ticks: int, message: String = "") -> void:
	var status: Dictionary = sim.get_wave_status()
	assert_eq(int(status["total"]), total, message)
	assert_eq(int(status["cleared_count"]), cleared_count, message)
	assert_eq(int(status["active_index"]), active_index, message)
	assert_eq(int(status["next_index"]), next_index, message)
	assert_eq(int(status["next_in_ticks"]), next_in_ticks, message)


func _wave_signature(events: Array[SimEvent], type: StringName) -> Array[String]:
	var signature: Array[String] = []
	for event in _events_of(events, type):
		signature.append("%d@%d" % [int(event.data["wave_index"]), event.tick])
	return signature


func test_waves_emit_lifecycle_events_and_win_only_when_all_are_cleared() -> void:
	var sim := BattleSim.new(1, {
		"starting_lumen": 1000,
		"lumen_enabled": false,
		"waves": [
			{
				"start_tick": 5,
				"spawns": [
					{"delay": 0, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1, "hp": 20},
					{"delay": 3, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1, "hp": 20},
				],
			},
			{
				"start_tick": 50,
				"spawns": [
					{"delay": 0, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1, "hp": 20},
				],
			},
		],
	})

	# Initial wave bookkeeping.
	assert_eq(sim.waves.size(), 2)
	assert_eq(sim.waves[0], {
		"index": 1, "start_tick": 5, "total_spawns": 2, "spawned": 0, "alive": 0, "started": false, "cleared": false,
	})
	assert_eq(sim.waves[1], {
		"index": 2, "start_tick": 50, "total_spawns": 1, "spawned": 0, "alive": 0, "started": false, "cleared": false,
	})
	_assert_wave_status(sim, 2, 0, 0, 1, 5, "before any wave starts")

	# Thistle Slinger at (0, 0), planted tick 1. Shots fire at ticks 5, 89, 173.
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	sim.advance(4)  # tick 4: nothing has started
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_WAVE_STARTED).size(), 0)
	assert_eq(sim.waves[0]["started"], false)
	assert_eq(sim.get_wave_status()["next_in_ticks"], 1)

	sim.tick()  # tick 5: wave 1 starts and spawns enemy 1; the thistle fires the same tick
	var events: Array[SimEvent] = sim.drain_events()
	var started: Array[SimEvent] = _events_of(events, BattleSim.EVENT_WAVE_STARTED)
	assert_eq(started.size(), 1)
	assert_eq(started[0].tick, 5)
	assert_eq(int(started[0].data["wave_index"]), 1)
	assert_eq(int(started[0].data["total_waves"]), 2)
	assert_eq(int(started[0].data["enemy_count"]), 2)
	assert_eq(int(started[0].data["start_tick"]), 5)
	var spawned: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(int(spawned[0].data["enemy_id"]), 1)
	assert_eq(int(spawned[0].data["wave_index"]), 1)
	assert_eq(int(spawned[0].data["hp"]), 20)
	assert_eq(spawned[0].data["kind"], &"gloamling")
	assert_eq(_events_of(events, BattleSim.EVENT_PROJECTILE_FIRED).size(), 1, "flora act on the tick an enemy spawns")
	assert_eq(sim.waves[0]["spawned"], 1)
	assert_eq(sim.waves[0]["alive"], 1)
	assert_eq(sim.waves[0]["started"], true)
	assert_eq(sim.waves[0]["cleared"], false)
	_assert_wave_status(sim, 2, 0, 1, 2, 45, "wave 1 active, wave 2 upcoming")

	sim.advance(2)  # tick 7: first shot still in flight (tick-7 distance is 243)
	events = sim.drain_events()
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].pos_x, 997)
	assert_eq(sim.waves[0]["spawned"], 1, "the delayed spawn is not out yet")
	assert_eq(sim.waves[0]["alive"], 1)
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_DIED).size(), 0)

	sim.tick()  # tick 8: enemy 1 dies (shot fired at tick 5 hits at tick 8, x = 800);
	# enemy 2 spawns on the same tick (delay 3).
	events = sim.drain_events()
	spawned = _events_of(events, BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(int(spawned[0].data["enemy_id"]), 2)
	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 8)
	assert_eq(int(died[0].data["enemy_id"]), 1)
	assert_eq(sim.waves[0]["spawned"], 2)
	assert_eq(sim.waves[0]["alive"], 1, "both spawned, one still marching")
	assert_eq(sim.waves[0]["cleared"], false, "not cleared while an enemy is alive")
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].id, 2)
	assert_eq(sim.enemies[0].wave_index, 1)

	sim.advance(42)  # tick 50: wave 2 starts while wave 1 is still active
	events = sim.drain_events()
	started = _events_of(events, BattleSim.EVENT_WAVE_STARTED)
	assert_eq(started.size(), 1)
	assert_eq(started[0].tick, 50)
	assert_eq(int(started[0].data["wave_index"]), 2)
	assert_eq(int(started[0].data["enemy_count"]), 1)
	spawned = _events_of(events, BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(int(spawned[0].data["enemy_id"]), 3)
	assert_eq(int(spawned[0].data["wave_index"]), 2)
	assert_eq(sim.waves[0]["alive"], 1)
	assert_eq(sim.waves[1]["started"], true)
	assert_eq(sim.waves[1]["spawned"], 1)
	assert_eq(sim.waves[1]["alive"], 1)
	assert_eq(_events_of(events, BattleSim.EVENT_WAVE_CLEARED).size(), 0)
	assert_eq(sim.is_won, false)

	# Next shots: tick 89 (hits tick 91) and tick 173 (hits tick 174).
	sim.advance(40)  # tick 90
	assert_eq(sim.current_tick, 90)
	assert_eq(sim.waves[0]["alive"], 1)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_DIED).size(), 0, "second shot misses at tick 90 (208 units)")

	sim.tick()  # tick 91: enemy 2 dies; wave 1 has spawned all and has none alive → cleared
	events = sim.drain_events()
	died = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 91)
	assert_eq(int(died[0].data["enemy_id"]), 2)
	var cleared: Array[SimEvent] = _events_of(events, BattleSim.EVENT_WAVE_CLEARED)
	assert_eq(cleared.size(), 1)
	assert_eq(cleared[0].tick, 91)
	assert_eq(int(cleared[0].data["wave_index"]), 1)
	assert_eq(int(cleared[0].data["total_waves"]), 2)
	assert_eq(sim.waves[0]["alive"], 0)
	assert_eq(sim.waves[0]["cleared"], true)
	assert_eq(sim.waves[1]["cleared"], false)
	assert_eq(sim.is_won, false, "wave 2 is still active")
	assert_eq(_events_of(events, BattleSim.EVENT_BATTLE_WON).size(), 0)
	_assert_wave_status(sim, 2, 1, 2, 0, -1, "wave 1 cleared, wave 2 active, none upcoming")

	sim.advance(82)  # tick 173: third shot fired at enemy 3; miss at tick 173 (distance 212)
	events = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_DIED).size(), 0)
	assert_eq(_events_of(events, BattleSim.EVENT_PROJECTILE_FIRED).size(), 1)
	assert_eq(sim.is_won, false)

	sim.tick()  # tick 174: final kill → wave 2 cleared → battle won
	events = sim.drain_events()
	died = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 174)
	assert_eq(int(died[0].data["enemy_id"]), 3)
	cleared = _events_of(events, BattleSim.EVENT_WAVE_CLEARED)
	assert_eq(cleared.size(), 1)
	assert_eq(cleared[0].tick, 174)
	assert_eq(int(cleared[0].data["wave_index"]), 2)
	var won: Array[SimEvent] = _events_of(events, BattleSim.EVENT_BATTLE_WON)
	assert_eq(won.size(), 1)
	assert_eq(won[0].tick, 174)
	assert_eq(int(won[0].data["tick"]), 174)
	assert_eq(int(won[0].data["waves"]), 2)
	assert_eq(events[events.size() - 1].type, BattleSim.EVENT_BATTLE_WON, "wave_cleared precedes battle_won")
	assert_eq(sim.waves[1]["cleared"], true)
	assert_eq(sim.is_won, true)
	assert_eq(sim.won_tick, 174)
	assert_eq(sim.is_lost, false)
	assert_eq(sim.is_finished(), true)
	assert_eq(sim.enemies_killed, 3)
	assert_eq(sim.enemies_removed, 3)
	assert_eq(sim.enemies.size(), 0)
	_assert_wave_status(sim, 2, 2, 0, 0, -1, "all waves cleared")

	# The sim is frozen after victory: ticks and commands are no-ops.
	var final_hash: String = sim.get_state_hash()
	var log_size: int = sim.get_command_log().size()
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 8})
	sim.advance(30)
	assert_eq(sim.current_tick, 174)
	assert_eq(sim.get_state_hash(), final_hash)
	assert_eq(sim.pending_event_count(), 0)
	assert_eq(sim.get_command_log().size(), log_size)
	assert_eq(sim.lumen, 900)


func test_wardstone_sweep_decrements_wave_alive_and_can_win_the_battle() -> void:
	# Both waves start on tick 1. Three enemies in lane 0; the armed Wardstone
	# sweeps all three on tick 2, clearing both waves and winning without a kill.
	var sim := BattleSim.new(1, {
		"lumen_enabled": false,
		"waves": [
			{
				"start_tick": 1,
				"spawns": [
					{"delay": 0, "lane": 0, "kind": "gloamling", "x": 3, "speed": 2},
					{"delay": 0, "lane": 0, "kind": "gloamling", "x": 200, "speed": 2},
				],
			},
			{
				"start_tick": 1,
				"spawns": [
					{"delay": 0, "lane": 0, "kind": "gloamling", "x": 500, "speed": 2},
				],
			},
		],
	})
	sim.tick()  # tick 1: both waves start, all enemies spawn and step forward
	assert_eq(sim.waves[0]["spawned"], 2)
	assert_eq(sim.waves[0]["alive"], 2)
	assert_eq(sim.waves[1]["spawned"], 1)
	assert_eq(sim.waves[1]["alive"], 1)
	assert_eq(sim.enemies.size(), 3)
	assert_eq(sim.enemies[0].pos_x, 1)
	_assert_wave_status(sim, 2, 0, 1, 0, -1, "all waves already started")
	sim.drain_events()

	sim.tick()  # tick 2: enemy 1 steps past 0; Wardstone sweeps the whole lane
	var events: Array[SimEvent] = sim.drain_events()
	var triggered: Array[SimEvent] = _events_of(events, BattleSim.EVENT_WARDSTONE_TRIGGERED)
	assert_eq(triggered.size(), 1)
	assert_eq(triggered[0].tick, 2)
	assert_eq(int(triggered[0].data["lane"]), 0)
	assert_eq(int(triggered[0].data["trigger_enemy_id"]), 1)
	assert_eq(triggered[0].data["enemy_ids"], [1, 2, 3])
	var removed: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_REMOVED)
	assert_eq(removed.size(), 3)
	for event in removed:
		assert_eq(event.tick, 2)
		assert_eq(event.data["reason"], "wardstone")
	assert_eq(_events_of(events, BattleSim.EVENT_LANE_BREACHED).size(), 0)
	assert_eq(_wave_signature(events, BattleSim.EVENT_WAVE_CLEARED), ["1@2", "2@2"])
	var won: Array[SimEvent] = _events_of(events, BattleSim.EVENT_BATTLE_WON)
	assert_eq(won.size(), 1)
	assert_eq(won[0].tick, 2)
	assert_eq(int(won[0].data["waves"]), 2)
	assert_eq(events[events.size() - 1].type, BattleSim.EVENT_BATTLE_WON)

	assert_eq(sim.enemies.size(), 0)
	assert_eq(sim.waves[0]["alive"], 0)
	assert_eq(sim.waves[0]["cleared"], true)
	assert_eq(sim.waves[1]["alive"], 0)
	assert_eq(sim.waves[1]["cleared"], true)
	assert_eq(sim.enemies_killed, 0)
	assert_eq(sim.enemies_removed, 3)
	assert_eq(sim.wardstones_triggered_count, 1)
	assert_eq(sim.get_wardstone(0).armed, false)
	assert_eq(sim.get_wardstone(0).triggered_tick, 2)
	assert_eq(sim.is_won, true)
	assert_eq(sim.won_tick, 2)
	assert_eq(sim.is_lost, false)


func test_breach_loses_before_waves_can_be_marked_cleared() -> void:
	# Lane 0's Wardstone is already spent. The only wave-1 enemy breaches on
	# tick 1, even though all its spawns are out and no enemy remains alive:
	# defeat must prevent wave_cleared and battle_won.
	var sim := BattleSim.new(1, {
		"lumen_enabled": false,
		"wardstones_armed": [false, true, true, true, true],
		"waves": [
			{
				"start_tick": 1,
				"spawns": [{"delay": 0, "lane": 0, "kind": "gloamling", "x": 1, "speed": 2}],
			},
			{
				"start_tick": 100,
				"spawns": [{"delay": 0, "lane": 1, "kind": "gloamling", "x": 1000}],
			},
		],
	})
	sim.tick()  # tick 1
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_LANE_BREACHED).size(), 1)
	var breach: SimEvent = _events_of(events, BattleSim.EVENT_LANE_BREACHED)[0]
	assert_eq(breach.tick, 1)
	assert_eq(int(breach.data["lane"]), 0)
	assert_eq(int(breach.data["enemy_id"]), 1)
	assert_eq(breach.data["kind"], &"gloamling")
	assert_eq(_events_of(events, BattleSim.EVENT_WAVE_CLEARED).size(), 0)
	assert_eq(_events_of(events, BattleSim.EVENT_BATTLE_WON).size(), 0)

	assert_eq(sim.is_lost, true)
	assert_eq(sim.lost_tick, 1)
	assert_eq(sim.breached_lane, 0)
	assert_eq(sim.is_won, false)
	assert_eq(sim.won_tick, -1)
	assert_eq(sim.waves[0]["spawned"], 1)
	assert_eq(sim.waves[0]["alive"], 0, "the breaching enemy left the field")
	assert_eq(sim.waves[0]["cleared"], false)
	assert_eq(sim.waves[1]["started"], false)
	assert_eq(sim.enemies.size(), 0)

	var frozen_hash: String = sim.get_state_hash()
	sim.advance(200)
	assert_eq(sim.current_tick, 1, "defeat freezes the sim")
	assert_eq(sim.get_state_hash(), frozen_hash)
	assert_eq(sim.is_won, false)
	assert_eq(sim.waves[1]["started"], false)


func test_invalid_waves_are_ignored_and_wave_spawns_use_enemy_defs() -> void:
	# Valid wave references catalog kinds; bad entries are skipped with warnings.
	var sim := BattleSim.new(1, {
		"lumen_enabled": false,
		"waves": [
			{"start_tick": 0, "spawns": [{"lane": 0, "kind": "gloamling"}]},
			{"start_tick": 5, "spawns": []},
			{"start_tick": 5, "spawns": [{"delay": -1, "lane": 0, "kind": "gloamling"}]},
			{
				"start_tick": 5,
				"spawns": [
					{"delay": 0, "lane": 3, "kind": "skitter"},
					{"delay": 2, "lane": 9, "kind": "gloamling"},
					{"delay": 4, "lane": 1, "kind": "barkback", "hp": 300},
				],
			},
		],
	})
	assert_eq(sim.waves.size(), 1)
	assert_eq(sim.waves[0]["index"], 1)
	assert_eq(sim.waves[0]["total_spawns"], 2, "the invalid lane is dropped, the override kept")
	assert_eq(sim.waves[0]["start_tick"], 5)

	sim.advance(5)  # tick 5
	assert_eq(sim.enemies.size(), 1)
	var skitter: SimEnemy = sim.enemies[0]
	assert_eq(skitter.kind, &"skitter")
	assert_eq(skitter.lane, 3)
	assert_eq(skitter.hp, 60)
	assert_eq(skitter.max_hp, 60)
	assert_eq(skitter.speed, 6)
	assert_eq(skitter.damage, 6)
	assert_eq(skitter.attack_interval_ticks, 20)
	assert_eq(skitter.armor, 0)
	assert_eq(skitter.wave_index, 1)
	assert_eq(skitter.pos_x, 9500 - 6, "spawned and moved on tick 5")

	sim.advance(4)  # tick 9: Barkback (delay 4) spawns
	var barkback: SimEnemy = sim.find_enemy(2)
	assert_ne(barkback, null)
	assert_eq(barkback.kind, &"barkback")
	assert_eq(barkback.lane, 1)
	assert_eq(barkback.hp, 300, "per-spawn hp override wins over the def")
	assert_eq(barkback.max_hp, 300)
	assert_eq(barkback.speed, 2)
	assert_eq(barkback.damage, 14)
	assert_eq(barkback.attack_interval_ticks, 36)
	assert_eq(barkback.armor, 5)
	assert_eq(sim.waves[0]["spawned"], 2)
	assert_eq(sim.waves[0]["alive"], 2)

	# Raw spawns outside waves still work alongside waves and never count
	# toward any wave.
	var mixed := BattleSim.new(2, {
		"lumen_enabled": false,
		"spawns": [{"tick": 3, "lane": 2, "kind": "gloamling"}],
		"waves": [{"start_tick": 5, "spawns": [{"delay": 0, "lane": 0, "kind": "gloamling"}]}],
	})
	mixed.advance(5)
	assert_eq(mixed.enemies.size(), 2)
	assert_eq(mixed.enemies[0].wave_index, 0)
	assert_eq(mixed.enemies[1].wave_index, 1)
	assert_eq(mixed.waves[0]["spawned"], 1)
	assert_eq(mixed.waves[0]["alive"], 1)
