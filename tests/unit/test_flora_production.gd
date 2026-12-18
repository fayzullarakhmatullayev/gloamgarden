extends "res://tests/framework/test_case.gd"


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _production_config(extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": 100,
		"lumen_enabled": false,  # isolate producer drops from sky drops
		"lumen_ttl_ticks": 600,
		"lumen_max_drops": 12,
	}
	config.merge(extra, true)
	return config


func _plant_bud(sim: BattleSim, lane: int, column: int) -> void:
	sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": lane, "column": column})
	sim.tick()


func test_lanternbud_drops_lumen_on_first_and_repeating_timers() -> void:
	var sim := BattleSim.new(1, _production_config())
	_plant_bud(sim, 2, 1)  # tick 1, cost 50 → lumen 50
	assert_eq(sim.current_tick, 1)
	assert_eq(sim.lumen, 50)
	var bud: SimFlora = sim.get_flora_at(2, 1)
	assert_eq(bud.produce_timer, 479)
	sim.drain_events()

	# First drop lands on tick 480 (first_produce_ticks = 480 counted from planting).
	sim.advance(478)  # tick 479
	assert_eq(sim.current_tick, 479)
	assert_eq(bud.produce_timer, 1)
	assert_eq(sim.lumen_drops.size(), 0)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED).size(), 0)

	sim.tick()  # tick 480
	assert_eq(bud.produce_timer, 840, "reset to produce_interval_ticks")
	assert_eq(sim.lumen_drops.size(), 1)
	var drop: SimLumenDrop = sim.lumen_drops[0]
	assert_eq(drop.id, 1)
	assert_eq(drop.lane, 2)
	assert_eq(drop.pos_x, 1500, "drops where the Lanternbud is planted")
	assert_eq(drop.value, 25)
	assert_eq(drop.spawn_tick, 480)
	assert_eq(drop.expires_tick, 1080)
	assert_eq(drop.source, &"lanternbud", "producer drops are tagged so they fade in beside the plant")
	assert_eq(drop.source_flora_id, bud.id)
	assert_eq(sim.lumen, 50, "producing does not auto-collect")

	var spawned: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 480)
	assert_eq(int(spawned[0].data["drop_id"]), 1)
	assert_eq(int(spawned[0].data["lane"]), 2)
	assert_eq(int(spawned[0].data["x"]), 1500)
	assert_eq(int(spawned[0].data["value"]), 25)
	assert_eq(int(spawned[0].data["expires_tick"]), 1080)
	assert_eq(spawned[0].data["source"], &"lanternbud")
	assert_eq(int(spawned[0].data["source_flora_id"]), bud.id)

	# Uncollected drops expire 600 ticks after spawning (480 + 600 = 1080).
	sim.advance(599)  # tick 1079
	assert_eq(sim.lumen_drops.size(), 1)
	sim.tick()  # tick 1080
	assert_eq(sim.lumen_drops.size(), 0)
	assert_eq(bud.produce_timer, 240)

	# Second drop: 840 ticks after the first (480 + 840 = 1320).
	sim.advance(239)  # tick 1319
	assert_eq(sim.current_tick, 1319)
	assert_eq(sim.lumen_drops.size(), 0)
	assert_eq(bud.produce_timer, 1)
	sim.tick()  # tick 1320
	assert_eq(sim.lumen_drops.size(), 1)
	var second: SimLumenDrop = sim.lumen_drops[0]
	assert_eq(second.id, 2)
	assert_eq(second.spawn_tick, 1320)
	assert_eq(second.expires_tick, 1920)

	# The second drop also expires 600 ticks after spawning.
	sim.advance(599)  # tick 1919
	assert_eq(sim.lumen_drops.size(), 1)
	sim.tick()  # tick 1920
	assert_eq(sim.lumen_drops.size(), 0)


func test_producer_drops_can_be_collected() -> void:
	var sim := BattleSim.new(1, _production_config())
	_plant_bud(sim, 0, 0)
	sim.advance(479)  # tick 480, drop 1 exists
	assert_eq(sim.lumen_drops.size(), 1)
	sim.drain_events()

	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()  # tick 481
	assert_eq(sim.lumen, 75)  # 100 - 50 + 25
	assert_eq(sim.lumen_collected_total, 25)
	assert_eq(sim.lumen_drops.size(), 0)
	var events: Array[SimEvent] = sim.drain_events()
	var collected: Array[SimEvent] = _events_of(events, BattleSim.EVENT_LUMEN_COLLECTED)
	assert_eq(collected.size(), 1)
	assert_eq(collected[0].tick, 481)
	assert_eq(int(collected[0].data["drop_id"]), 1)
	assert_eq(int(collected[0].data["value"]), 25)
	assert_eq(int(collected[0].data["lumen"]), 75)


func test_producer_holds_at_cap_and_drops_as_soon_as_slot_frees() -> void:
	# Long TTL so the single slot stays occupied by the first drop.
	var sim := BattleSim.new(1, _production_config({"lumen_max_drops": 1, "lumen_ttl_ticks": 5000}))
	_plant_bud(sim, 3, 0)
	var bud: SimFlora = sim.get_flora_at(3, 0)
	sim.advance(479)  # tick 480: first drop
	assert_eq(sim.lumen_drops.size(), 1)
	assert_eq(bud.produce_timer, 840)
	sim.drain_events()

	# Timer reaches zero at tick 1320, but the active-drop cap is full: hold at 1.
	sim.advance(840)  # tick 1320
	assert_eq(sim.current_tick, 1320)
	assert_eq(bud.produce_timer, 1, "held ready while capped")
	assert_eq(sim.lumen_drops.size(), 1)
	assert_eq(sim.lumen_drops[0].id, 1)
	sim.advance(10)  # tick 1330: still capped, keeps retrying
	assert_eq(bud.produce_timer, 1)
	assert_eq(sim.lumen_drops.size(), 1)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED).size(), 0, "no drop event while capped")

	# Collecting on tick 1331 frees the slot in the command phase, and the
	# producer drops in the same tick's flora phase.
	sim.enqueue_command({"type": "collect_lumen", "drop_id": 1})
	sim.tick()  # tick 1331
	assert_eq(sim.current_tick, 1331)
	assert_eq(sim.lumen, 75)
	assert_eq(sim.lumen_drops.size(), 1)
	assert_eq(sim.lumen_drops[0].id, 2)
	assert_eq(sim.lumen_drops[0].spawn_tick, 1331)
	assert_eq(sim.lumen_drops[0].expires_tick, 1331 + 5000)
	assert_eq(bud.produce_timer, 840)
	var spawned: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 1331)
	assert_eq(int(spawned[0].data["drop_id"]), 2)


func test_multiple_producers_keep_independent_timers() -> void:
	var sim := BattleSim.new(1, _production_config({"starting_lumen": 200}))
	_plant_bud(sim, 0, 0)  # tick 1 → drops at 480, 1320, ...
	assert_eq(sim.lumen, 150)
	sim.advance(449)  # tick 450; the next tick (451) is the first ready tick (1 + 450)
	_plant_bud(sim, 4, 8)  # planted tick 451 → drops at 930, 1770, ...
	assert_eq(sim.current_tick, 451)
	assert_eq(sim.flora.size(), 2)
	assert_eq(sim.lumen, 100)

	sim.advance(478)  # tick 929: only the first bud's tick-480 drop has appeared
	assert_eq(sim.current_tick, 929)
	assert_eq(sim.lumen_drops.size(), 1)
	assert_eq(sim.lumen_drops[0].id, 1)
	sim.drain_events()

	sim.tick()  # tick 930: second bud's first drop
	var spawned: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 930)
	assert_eq(int(spawned[0].data["lane"]), 4)
	assert_eq(int(spawned[0].data["x"]), 8500)
	assert_eq(int(spawned[0].data["source_flora_id"]), 2)
	var ids: Array[int] = []
	for drop in sim.lumen_drops:
		ids.append(drop.id)
	assert_eq(ids, [1, 2], "drop 1 (expires 1080) and drop 2 (expires 1530) coexist")

	# Tick 1080: the first drop expires. Tick 1320: the first bud drops again.
	sim.advance(390)  # tick 1320
	assert_eq(sim.current_tick, 1320)
	spawned = _events_of(sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 1320)
	assert_eq(int(spawned[0].data["lane"]), 0)
	assert_eq(int(spawned[0].data["x"]), 500)
	assert_eq(int(spawned[0].data["source_flora_id"]), 1)
	ids.clear()
	for drop in sim.lumen_drops:
		ids.append(drop.id)
	assert_eq(ids, [2, 3], "drop 1 expired at tick 1080")
