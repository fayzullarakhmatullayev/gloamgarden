extends "res://tests/framework/test_case.gd"


func _find_events(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _event_index(events: Array[SimEvent], type: StringName) -> int:
	for i in events.size():
		if events[i].type == type:
			return i
	return -1


func test_wardstone_triggers_when_enemy_reaches_threshold() -> void:
	var sim := BattleSim.new(1, {
		"lumen_enabled": false,
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloamling", "x": 10, "speed": 3}],
	})
	sim.advance(3)
	assert_eq(sim.enemies.size(), 1, "x = 10 -> 7 -> 4 -> 1: not yet at threshold")
	assert_eq(sim.enemies[0].pos_x, 1)
	assert_false(sim.is_lost)
	assert_true(sim.get_wardstone(2).armed)

	sim.tick()  # tick 4: x = -2, reaches the threshold
	assert_eq(sim.current_tick, 4)
	assert_eq(sim.enemies.size(), 0, "enemy is swept by the Wardstone")
	assert_false(sim.is_lost)
	assert_eq(sim.wardstones_triggered_count, 1)
	assert_eq(sim.enemies_removed, 1)

	var stone: SimWardstone = sim.get_wardstone(2)
	assert_false(stone.armed)
	assert_eq(stone.triggered_tick, 4)
	for lane in [0, 1, 3, 4]:
		assert_true(sim.get_wardstone(lane).armed, "other lanes stay armed")
		assert_eq(sim.get_wardstone(lane).triggered_tick, -1)

	var events: Array[SimEvent] = sim.drain_events()
	var triggered: Array[SimEvent] = _find_events(events, BattleSim.EVENT_WARDSTONE_TRIGGERED)
	var removed: Array[SimEvent] = _find_events(events, BattleSim.EVENT_ENEMY_REMOVED)
	assert_eq(triggered.size(), 1)
	assert_eq(removed.size(), 1)
	assert_eq(triggered[0].tick, 4)
	assert_eq(int(triggered[0].data["lane"]), 2)
	assert_eq(int(triggered[0].data["trigger_enemy_id"]), 1)
	var ids: Array = triggered[0].data["enemy_ids"]
	assert_eq(ids.size(), 1)
	assert_eq(int(ids[0]), 1)
	assert_eq(removed[0].data["reason"], "wardstone")
	assert_eq(_event_index(events, BattleSim.EVENT_WARDSTONE_TRIGGERED) < _event_index(events, BattleSim.EVENT_ENEMY_REMOVED), true,
		"trigger event precedes removal events")
	assert_eq(_find_events(events, BattleSim.EVENT_LANE_BREACHED).size(), 0)


func test_wardstone_sweeps_every_enemy_in_its_lane_only() -> void:
	var sim := BattleSim.new(2, {
		"lumen_enabled": false,
		"spawns": [
			{"tick": 1, "lane": 2, "kind": "trigger", "x": 6, "speed": 3},
			{"tick": 1, "lane": 2, "kind": "straggler", "x": 900, "speed": 3},
			{"tick": 1, "lane": 2, "kind": "far", "x": 9500, "speed": 3},
			{"tick": 1, "lane": 1, "kind": "bystander", "x": 900, "speed": 3},
		],
	})
	sim.advance(2)  # trigger enemy: 6 -> 3 -> 0 on tick 2
	assert_eq(sim.current_tick, 2)
	assert_false(sim.is_lost)
	assert_eq(sim.enemies_spawned, 4)
	assert_eq(sim.enemies_removed, 3)
	assert_eq(sim.enemies.size(), 1, "only the other lane survives")
	assert_eq(sim.enemies[0].kind, &"bystander")
	assert_eq(sim.enemies[0].lane, 1)
	assert_eq(sim.enemies[0].pos_x, 894)
	assert_false(sim.get_wardstone(2).armed)
	assert_true(sim.get_wardstone(1).armed)

	var events: Array[SimEvent] = sim.drain_events()
	var triggered: Array[SimEvent] = _find_events(events, BattleSim.EVENT_WARDSTONE_TRIGGERED)
	assert_eq(triggered.size(), 1)
	assert_eq(int(triggered[0].data["trigger_enemy_id"]), 1)
	var ids: Array = triggered[0].data["enemy_ids"]
	assert_eq(ids.size(), 3)
	assert_eq(int(ids[0]), 1)
	assert_eq(int(ids[1]), 2)
	assert_eq(int(ids[2]), 3)
	var removed: Array[SimEvent] = _find_events(events, BattleSim.EVENT_ENEMY_REMOVED)
	assert_eq(removed.size(), 3)
	for event in removed:
		assert_eq(int(event.data["lane"]), 2)
		assert_eq(event.data["reason"], "wardstone")


func test_second_arrival_in_disarmed_lane_loses_the_battle() -> void:
	var sim := BattleSim.new(3, {
		"lumen_enabled": false,
		"wardstones_armed": [true, true, false, true, true],
		"spawns": [{"tick": 1, "lane": 2, "kind": "gloamling", "x": 6, "speed": 3}],
	})
	sim.advance(2)  # x = 0 on tick 2
	assert_true(sim.is_lost)
	assert_eq(sim.lost_tick, 2)
	assert_eq(sim.breached_lane, 2)
	assert_eq(sim.current_tick, 2)
	assert_eq(sim.enemies.size(), 0)
	assert_eq(sim.wardstones_triggered_count, 0)
	assert_eq(sim.enemies_removed, 1)
	var stone: SimWardstone = sim.get_wardstone(2)
	assert_false(stone.armed, "dormant stone stays disarmed")
	assert_eq(stone.triggered_tick, -1)

	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_find_events(events, BattleSim.EVENT_WARDSTONE_TRIGGERED).size(), 0)
	var removed: Array[SimEvent] = _find_events(events, BattleSim.EVENT_ENEMY_REMOVED)
	assert_eq(removed.size(), 1)
	assert_eq(removed[0].data["reason"], "breach")
	var breached: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LANE_BREACHED)
	assert_eq(breached.size(), 1)
	assert_eq(breached[0].tick, 2)
	assert_eq(int(breached[0].data["lane"]), 2)
	assert_eq(int(breached[0].data["enemy_id"]), 1)
	assert_eq(_event_index(events, BattleSim.EVENT_ENEMY_REMOVED) < _event_index(events, BattleSim.EVENT_LANE_BREACHED), true,
		"removal event precedes breach event")

	# After a loss every further tick is a no-op.
	var hash_at_loss: String = sim.get_state_hash()
	sim.tick()
	sim.advance(50)
	assert_eq(sim.current_tick, 2)
	assert_eq(sim.get_state_hash(), hash_at_loss)
	assert_eq(sim.drain_events().size(), 0)


func test_second_enemy_after_wardstone_is_spent_loses_the_battle() -> void:
	var sim := BattleSim.new(4, {
		"lumen_enabled": false,
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "first", "x": 6, "speed": 3},
			{"tick": 10, "lane": 0, "kind": "second", "x": 6, "speed": 3},
			{"tick": 1, "lane": 3, "kind": "other_lane", "x": 3000, "speed": 3},
		],
	})
	sim.advance(1)
	sim.advance(1)  # tick 2: first arrival triggers Wardstone 0
	assert_false(sim.is_lost)
	assert_false(sim.get_wardstone(0).armed)
	assert_eq(sim.wardstones_triggered_count, 1)

	# Second enemy: spawns tick 10 at x = 6, moves 3 on tick 10 (x = 3) and 3 on
	# tick 11 (x = 0) -> breach on tick 11.
	sim.advance(50)
	assert_true(sim.is_lost)
	assert_eq(sim.lost_tick, 11)
	assert_eq(sim.breached_lane, 0)
	assert_eq(sim.current_tick, 11, "advance stops on the tick the battle is lost")
	assert_eq(sim.wardstones_triggered_count, 1)
	assert_true(sim.get_wardstone(3).armed, "other lane was never involved")
	assert_eq(sim.enemies.size(), 1, "the unrelated lane-3 enemy remains on the field, frozen")
	assert_eq(sim.enemies[0].lane, 3)
	assert_eq(sim.enemies[0].pos_x, 2967, "3000 - 11 * 3; no movement after the loss")

	var events: Array[SimEvent] = sim.drain_events()
	var breached: Array[SimEvent] = _find_events(events, BattleSim.EVENT_LANE_BREACHED)
	assert_eq(breached.size(), 1)
	assert_eq(breached[0].data["kind"], &"second")


func test_two_lanes_reaching_on_the_same_tick_each_spend_a_wardstone() -> void:
	var sim := BattleSim.new(5, {
		"lumen_enabled": false,
		"spawns": [
			{"tick": 1, "lane": 0, "x": 6, "speed": 3},
			{"tick": 1, "lane": 4, "x": 6, "speed": 3},
		],
	})
	sim.advance(2)
	assert_false(sim.is_lost)
	assert_eq(sim.wardstones_triggered_count, 2)
	assert_eq(sim.enemies.size(), 0)
	assert_false(sim.get_wardstone(0).armed)
	assert_false(sim.get_wardstone(4).armed)
	assert_true(sim.get_wardstone(1).armed)
	assert_true(sim.get_wardstone(2).armed)
	assert_true(sim.get_wardstone(3).armed)

	var triggered: Array[SimEvent] = _find_events(sim.drain_events(), BattleSim.EVENT_WARDSTONE_TRIGGERED)
	assert_eq(triggered.size(), 2)
	assert_eq(int(triggered[0].data["lane"]), 0, "resolved in enemy array order")
	assert_eq(int(triggered[1].data["lane"]), 4)
