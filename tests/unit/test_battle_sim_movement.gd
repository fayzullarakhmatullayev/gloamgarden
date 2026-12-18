extends "res://tests/framework/test_case.gd"


func _find_events(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func test_empty_battle_advances_cleanly() -> void:
	var sim := BattleSim.new(7, {"lumen_enabled": false})
	sim.advance(120)
	assert_eq(sim.current_tick, 120)
	assert_false(sim.is_lost)
	assert_eq(sim.enemies.size(), 0)
	assert_eq(sim.drain_events().size(), 0)
	var hash_text: String = sim.get_state_hash()
	assert_eq(hash_text.length(), 16, "state hash should be 16 hex characters")
	assert_true(hash_text.is_valid_hex_number(), "state hash should be hex")


func test_enemy_spawns_on_schedule_and_moves_left() -> void:
	var sim := BattleSim.new(1, {
		"lumen_enabled": false,
		"spawns": [{"tick": 10, "lane": 2, "kind": "gloamling", "x": 1000, "speed": 5, "hp": 80}],
	})
	sim.advance(9)
	assert_eq(sim.enemies.size(), 0, "not spawned before its tick")
	assert_eq(sim.drain_events().size(), 0)

	sim.tick()
	assert_eq(sim.current_tick, 10)
	assert_eq(sim.enemies.size(), 1)
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.id, 1)
	assert_eq(enemy.kind, &"gloamling")
	assert_eq(enemy.lane, 2)
	assert_eq(enemy.pos_x, 995, "enemy spawns at x and moves during the same tick's movement phase")
	assert_eq(enemy.hp, 80)
	assert_eq(enemy.max_hp, 80)
	assert_eq(enemy.speed, 5)
	assert_true(enemy.alive)

	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(events.size(), 1)
	assert_eq(events[0].type, BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(events[0].tick, 10)
	assert_eq(int(events[0].data["enemy_id"]), 1)
	assert_eq(int(events[0].data["lane"]), 2)
	assert_eq(int(events[0].data["x"]), 1000)

	sim.tick()
	assert_eq(sim.enemies[0].pos_x, 990, "moves by speed units per tick")
	sim.advance(10)
	assert_eq(sim.enemies[0].pos_x, 940)
	assert_eq(sim.drain_events().size(), 0, "movement does not emit per-tick events")


func test_spawns_are_sorted_by_tick_with_stable_ties() -> void:
	var sim := BattleSim.new(3, {
		"lumen_enabled": false,
		"spawns": [
			{"tick": 5, "lane": 1, "kind": "second", "x": 5000, "speed": 2},
			{"tick": 3, "lane": 0, "kind": "first", "x": 5000, "speed": 2},
			{"tick": 5, "lane": 2, "kind": "third", "x": 5000, "speed": 2},
		],
	})
	sim.advance(3)
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].kind, &"first")
	assert_eq(sim.enemies[0].id, 1)

	sim.advance(2)
	assert_eq(sim.enemies.size(), 3)
	assert_eq(sim.enemies[0].id, 1)
	assert_eq(sim.enemies[1].id, 2)
	assert_eq(sim.enemies[1].kind, &"second", "declaration order breaks tick ties")
	assert_eq(sim.enemies[2].id, 3)
	assert_eq(sim.enemies[2].kind, &"third")

	var spawned: Array[SimEvent] = _find_events(sim.drain_events(), BattleSim.EVENT_ENEMY_SPAWNED)
	assert_eq(spawned.size(), 3)
	assert_eq(spawned[1].tick, 5)
	assert_eq(spawned[2].tick, 5)


func test_invalid_spawn_specs_are_ignored() -> void:
	var sim := BattleSim.new(4, {
		"lumen_enabled": false,
		"spawns": [
			{"tick": 0, "lane": 0},
			{"tick": 5, "lane": -1},
			{"tick": 5, "lane": 5},
			{"tick": 5, "lane": 1, "speed": 0},
			{"tick": 5, "lane": 1, "hp": 0},
			"not a dictionary",
		],
	})
	sim.advance(20)
	assert_eq(sim.enemies_spawned, 0)
	assert_eq(sim.enemies.size(), 0)


func test_advance_ignores_non_positive_counts() -> void:
	var sim := BattleSim.new(5, {"lumen_enabled": false})
	sim.advance(-10)
	sim.advance(0)
	assert_eq(sim.current_tick, 0)
	sim.advance(5)
	assert_eq(sim.current_tick, 5)
