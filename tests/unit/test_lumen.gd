extends "res://tests/framework/test_case.gd"


func _find_events(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func test_lumen_disabled_produces_no_drops_or_events() -> void:
	var sim := BattleSim.new(10, {"lumen_enabled": false, "lumen_first_tick": 5})
	sim.advance(700)
	assert_eq(sim.lumen_drops.size(), 0)
	assert_eq(sim.lumen, 0)
	assert_eq(sim.drain_events().size(), 0)


func test_drop_spawns_on_schedule_with_documented_rng_order() -> void:
	var config := {
		"lumen_first_tick": 10,
		"lumen_interval_ticks": 20,
		"lumen_ttl_ticks": 30,
		"lumen_value": 25,
	}
	var sim := BattleSim.new(123, config)
	sim.advance(9)
	assert_eq(sim.lumen_drops.size(), 0, "no drop before first tick")
	assert_eq(sim.drain_events().size(), 0)

	sim.tick()  # tick 10
	assert_eq(sim.current_tick, 10)
	assert_eq(sim.lumen_drops.size(), 1)
	var drop: SimLumenDrop = sim.lumen_drops[0]
	assert_eq(drop.id, 1)
	assert_eq(drop.value, 25)
	assert_eq(drop.spawn_tick, 10)
	assert_eq(drop.expires_tick, 40)
	assert_eq(drop.source, &"sky", "sky drops are tagged so they fall from the top")
	assert_eq(drop.source_flora_id, 0)

	# RNG order is part of the rules: lane first, then column.
	var reference := SimRng.new(123, 0)
	var expected_lane: int = reference.next_int(5)
	var expected_column: int = reference.next_int(9)
	assert_eq(drop.lane, expected_lane)
	assert_eq(drop.pos_x, SimConstants.column_center_x(expected_column))
	assert_in_range(float(drop.lane), 0.0, 4.0)
	assert_in_range(float(drop.pos_x), 500.0, 8500.0)

	var events: Array[SimEvent] = sim.drain_events()
	var spawned: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 10)
	assert_eq(int(spawned[0].data["drop_id"]), 1)
	assert_eq(int(spawned[0].data["lane"]), expected_lane)
	assert_eq(int(spawned[0].data["x"]), SimConstants.column_center_x(expected_column))
	assert_eq(int(spawned[0].data["expires_tick"]), 40)

	# A second identical sim places the drop in exactly the same cell.
	var twin := BattleSim.new(123, config)
	twin.advance(10)
	assert_eq(twin.lumen_drops.size(), 1)
	assert_eq(twin.lumen_drops[0].lane, drop.lane)
	assert_eq(twin.lumen_drops[0].pos_x, drop.pos_x)


func test_drops_follow_interval_and_expire_after_ttl() -> void:
	var sim := BattleSim.new(5, {
		"lumen_first_tick": 10,
		"lumen_interval_ticks": 20,
		"lumen_ttl_ticks": 30,
	})
	sim.advance(40)  # spawns at 10, 30; id 1 expires at 40
	var ids: Array[int] = []
	for drop in sim.lumen_drops:
		ids.append(drop.id)
	assert_eq(ids, [2], "drop 1 expired at tick 40; drop 2 remains until tick 60")

	sim.tick()  # tick 41
	sim.advance(9)  # tick 50: spawn id 3
	ids.clear()
	for drop in sim.lumen_drops:
		ids.append(drop.id)
	assert_eq(ids, [2, 3])
	assert_eq(sim.lumen_drops[1].spawn_tick, 50)
	assert_eq(sim.lumen_drops[1].expires_tick, 80)

	var events: Array[SimEvent] = sim.drain_events()
	var expired: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LUMEN_EXPIRED)
	assert_eq(expired.size(), 1)
	assert_eq(expired[0].tick, 40)
	assert_eq(int(expired[0].data["drop_id"]), 1)
	var spawned: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 3)


func test_collect_lumen_command_adds_currency_and_removes_drop() -> void:
	var sim := BattleSim.new(8, {
		"lumen_first_tick": 10,
		"lumen_interval_ticks": 1000,
		"lumen_value": 25,
	})
	sim.advance(10)
	var drop: SimLumenDrop = sim.lumen_drops[0]
	sim.drain_events()

	sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
	sim.tick()  # tick 11: command executes
	assert_eq(sim.current_tick, 11)
	assert_eq(sim.lumen, 25)
	assert_eq(sim.lumen_collected_total, 25)
	assert_eq(sim.lumen_drops.size(), 0)

	var events: Array[SimEvent] = sim.drain_events()
	var collected: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LUMEN_COLLECTED)
	assert_eq(collected.size(), 1)
	assert_eq(collected[0].tick, 11)
	assert_eq(int(collected[0].data["drop_id"]), drop.id)
	assert_eq(int(collected[0].data["value"]), 25)
	assert_eq(int(collected[0].data["lumen"]), 25)
	assert_eq(int(collected[0].data["lane"]), drop.lane)
	assert_eq(int(collected[0].data["x"]), drop.pos_x)

	# Collecting the same drop again is rejected, not double-counted.
	sim.enqueue_command({"type": "collect_lumen", "drop_id": drop.id})
	sim.tick()  # tick 12
	assert_eq(sim.lumen, 25)
	assert_eq(sim.lumen_collected_total, 25)
	events = sim.drain_events()
	assert_eq(_find_events(events, BattleSim.EVENT_LUMEN_COLLECTED).size(), 0)
	var rejected: Array[SimEvent] = _find_events(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], "lumen_not_found")
	assert_eq(int(rejected[0].data["drop_id"]), drop.id)

	var log: Array[Dictionary] = sim.get_command_log()
	assert_eq(log.size(), 2)
	assert_eq(int(log[0]["tick"]), 11)
	assert_eq(int(log[1]["tick"]), 12)


func test_collect_on_expiry_tick_is_allowed() -> void:
	var sim := BattleSim.new(9, {
		"lumen_first_tick": 10,
		"lumen_interval_ticks": 1000,
		"lumen_ttl_ticks": 10,  # expires on tick 20
	})
	sim.advance(19)
	assert_eq(sim.lumen_drops.size(), 1)
	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()  # tick 20: commands run before expiry
	assert_eq(sim.lumen, 25)
	assert_eq(sim.lumen_drops.size(), 0)
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_find_events(events, BattleSim.EVENT_LUMEN_COLLECTED).size(), 1)
	assert_eq(_find_events(events, BattleSim.EVENT_LUMEN_EXPIRED).size(), 0)


func test_collect_after_expiry_is_rejected() -> void:
	var sim := BattleSim.new(9, {
		"lumen_first_tick": 10,
		"lumen_interval_ticks": 1000,
		"lumen_ttl_ticks": 10,
	})
	sim.advance(20)  # drop expired at tick 20
	assert_eq(sim.lumen_drops.size(), 0)
	sim.drain_events()

	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()
	assert_eq(sim.current_tick, 21)
	assert_eq(sim.lumen, 0)
	var events: Array[SimEvent] = sim.drain_events()
	var rejected: Array[SimEvent] = _find_events(events, BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], "lumen_not_found")
	assert_eq(rejected[0].tick, 21)


func test_unknown_commands_are_rejected() -> void:
	var sim := BattleSim.new(1, {"lumen_enabled": false})
	sim.enqueue_command({"type": "dance"})
	sim.enqueue_command({})
	sim.tick()
	var rejected: Array[SimEvent] = _find_events(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 2)
	assert_eq(rejected[0].data["reason"], "unknown_command")
	assert_eq(rejected[0].data["type"], &"dance")
	assert_eq(rejected[1].data["reason"], "unknown_command")


func test_max_drop_cap_skips_spawning_without_consuming_rng() -> void:
	var sim := BattleSim.new(31, {
		"lumen_first_tick": 1,
		"lumen_interval_ticks": 1,
		"lumen_ttl_ticks": 1000,
		"lumen_value": 10,
		"lumen_max_drops": 2,
	})
	sim.advance(2)
	assert_eq(sim.lumen_drops.size(), 2, "cap reached at tick 2")
	var rng_state_at_cap: int = sim.rng.state_value()

	sim.advance(8)  # tick 10: eight due spawns skipped at the cap
	assert_eq(sim.current_tick, 10)
	assert_eq(sim.lumen_drops.size(), 2)
	assert_eq(sim.lumen_drops[0].id, 1)
	assert_eq(sim.lumen_drops[1].id, 2)
	assert_eq(sim.rng.state_value(), rng_state_at_cap, "skipped spawns must not consume RNG")
	var spawned: Array[SimEvent] = _find_events(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 2)

	# Freeing a slot lets the next due spawn through on the very next tick.
	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()  # tick 11
	assert_eq(sim.lumen, 10)
	assert_eq(sim.lumen_drops.size(), 2)
	assert_eq(sim.lumen_drops[0].id, 2)
	assert_eq(sim.lumen_drops[1].id, 3)
	assert_eq(sim.lumen_drops[1].spawn_tick, 11)
