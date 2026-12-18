extends "res://tests/framework/test_case.gd"
## M2 terrain effects: loading, planting rules, POND slow, SHADE production/regen,
## HIGH_GROUND range + projectile speed bonuses.


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _cfg(extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": 1000,
		"lumen_enabled": false,
		"flora_defs": M2Catalog.flora_defs(),
		"enemy_defs": M2Catalog.enemy_defs(),
		"loadout": M2Catalog.full_loadout(),
	}
	config.merge(extra, true)
	return config


func test_terrain_rows_load_into_the_grid_and_gate_planting() -> void:
	var rows: Array = [
		"P..S.....",
		"..D......",
		"...H.....",
		".........",
		".L.......",
	]
	var sim := BattleSim.new(1, _cfg({"terrain_rows": rows}))
	assert_eq(sim.grid.get_terrain(0, 0), SimGrid.Terrain.POND)
	assert_eq(sim.grid.get_terrain(0, 3), SimGrid.Terrain.STONE)
	assert_eq(sim.grid.get_terrain(1, 2), SimGrid.Terrain.SHADE)
	assert_eq(sim.grid.get_terrain(2, 3), SimGrid.Terrain.HIGH_GROUND)
	assert_eq(sim.grid.get_terrain(4, 1), SimGrid.Terrain.LOAM)
	assert_eq(sim.grid.get_terrain(4, 8), SimGrid.Terrain.LOAM)
	assert_false(sim.grid.is_plantable(0, 0), "ponds are not plantable")
	assert_false(sim.grid.is_plantable(0, 3), "stone is not plantable")
	assert_true(sim.grid.is_plantable(1, 2), "shade is plantable")
	assert_true(sim.grid.is_plantable(2, 3), "high ground is plantable")

	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	sim.tick()
	var rejected: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_COMMAND_REJECTED)
	assert_eq(rejected.size(), 1)
	assert_eq(rejected[0].data["reason"], &"not_plantable")

	# Short rows and unknown characters leave cells as loam; the class helper works.
	var grid: SimGrid = SimGrid.from_rows(["S?", "..", "HHHHHHHHHHHH"])
	assert_eq(grid.get_terrain(0, 0), SimGrid.Terrain.STONE)
	assert_eq(grid.get_terrain(0, 1), SimGrid.Terrain.LOAM, "unknown char stays loam")
	assert_eq(grid.get_terrain(1, 0), SimGrid.Terrain.LOAM, "short row stays loam")
	assert_eq(grid.get_terrain(2, 8), SimGrid.Terrain.HIGH_GROUND, "long row is clipped")
	assert_eq(SimGrid.terrain_from_char("p"), SimGrid.Terrain.POND, "codes are case-insensitive")
	assert_eq(SimGrid.terrain_from_char("x"), -1)


func test_producer_on_shade_drops_half_value() -> void:
	var shade_sim := BattleSim.new(1, _cfg({"terrain_rows": ["D........", ".........", ".........", ".........", "........."]}))
	shade_sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 0})
	shade_sim.advance(480)
	var shade_drops: Array[SimEvent] = _events_of(shade_sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(shade_drops.size(), 1)
	assert_eq(int(shade_drops[0].data["value"]), 12, "25 halved, floored")

	var loam_sim := BattleSim.new(1, _cfg())
	loam_sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 0, "column": 0})
	loam_sim.advance(480)
	var loam_drops: Array[SimEvent] = _events_of(loam_sim.drain_events(), BattleSim.EVENT_LUMEN_SPAWNED)
	assert_eq(loam_drops.size(), 1)
	assert_eq(int(loam_drops[0].data["value"]), 25)


func test_ground_enemy_in_pond_moves_at_half_speed_and_flyers_are_unaffected() -> void:
	var rows: Array = [".........", ".....P...", ".........", ".........", "........."]
	var sim := BattleSim.new(1, _cfg({
		"terrain_rows": rows,
		"spawns": [
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 5010, "speed": 4},
			{"tick": 1, "lane": 1, "kind": "gloam_moth", "x": 5010, "speed": 4},
		],
	}))
	sim.tick()  # tick 1: enemies spawn, then move: x = 5008 (pond halves 4 -> 2)
	var ground: SimEnemy = sim.enemies[0]
	var flyer: SimEnemy = sim.enemies[1]
	assert_eq(ground.pos_x, 5008)
	assert_eq(flyer.pos_x, 5006, "flyers ignore the pond")
	sim.advance(4)  # ticks 2..5: still inside the pond cell [5000, 6000)
	assert_eq(ground.pos_x, 5000)
	assert_eq(flyer.pos_x, 4990)
	sim.tick()  # tick 6: started in the pond -> half speed
	assert_eq(ground.pos_x, 4998)
	sim.tick()  # tick 7: started in loam column 4 -> full speed
	assert_eq(ground.pos_x, 4994)


func test_shade_regenerates_ground_enemies_but_not_flyers() -> void:
	# Terrain: shade on column 1 of lane 0. A Gloamling (speed 1, hp 100) is shot
	# once by a Thistle Slinger (20 damage), the thistle is then shovelled so the
	# only HP change left is the shade regeneration (+1 every 20 ticks).
	var rows: Array = [".D.......", ".........", ".........", ".........", "........."]
	var sim := BattleSim.new(1, _cfg({
		"terrain_rows": rows,
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1500, "speed": 1}],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	var hit_tick: int = -1
	for _i in 100:
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				hit_tick = event.tick
				assert_eq(int(event.data["amount"]), 20)
		if hit_tick != -1:
			break
	assert_eq(hit_tick, 15, "620 + 45k >= 1500 - k - 200 first at k = 15")
	var enemy: SimEnemy = sim.enemies[0]
	assert_eq(enemy.hp, 80)
	sim.enqueue_command({"type": "shovel", "lane": 0, "column": 0})
	sim.tick()  # tick 16: thistle removed
	assert_eq(sim.flora.size(), 0)
	assert_eq(enemy.hp, 80)
	sim.advance(4)  # tick 20: regeneration tick
	assert_eq(enemy.hp, 81)
	sim.advance(20)  # tick 40
	assert_eq(enemy.hp, 82)
	sim.advance(360)  # tick 400: 80 + 20 = 100 (capped at max HP)
	assert_eq(enemy.hp, 100)
	sim.advance(100)  # tick 500: still in the shade cell, already at full HP
	assert_eq(enemy.pos_x, 1000, "1500 - 500 ticks of speed 1: still column 1")
	assert_eq(enemy.hp, 100)

	# Flying enemy: a Gloam Moth shot once by a Twinbell in the same shade column
	# must not regenerate.
	var fly_sim := BattleSim.new(1, _cfg({
		"terrain_rows": rows,
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloam_moth", "x": 1900, "speed": 1}],
	}))
	fly_sim.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 0, "column": 0})
	var fly_hit_tick: int = -1
	for _i in 100:
		fly_sim.tick()
		for event in fly_sim.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				fly_hit_tick = event.tick
				assert_eq(int(event.data["amount"]), 18)
		if fly_hit_tick != -1:
			break
	assert_eq(fly_hit_tick, 24, "620 + 45k >= 1900 - k - 200 first at k = 24")
	fly_sim.enqueue_command({"type": "shovel", "lane": 0, "column": 0})
	fly_sim.tick()
	var moth: SimEnemy = fly_sim.enemies[0]
	assert_eq(moth.hp, 32)
	fly_sim.advance(160)  # ticks 26..185 include several multiples of 20, still in column 1
	assert_gt(float(moth.pos_x), 1000.0)
	assert_eq(moth.hp, 32, "flyers do not regenerate in shade")


func test_high_ground_extends_shooter_range_by_one_column_and_speeds_projectiles() -> void:
	# High-ground Thistle Slinger at (0, 0): pos 500, max target x = 500 + 8000 + 1000 = 9500.
	var highs := BattleSim.new(1, _cfg({
		"terrain_rows": ["H........", ".........", ".........", ".........", "........."],
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 9500}],
	}))
	highs.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	highs.tick()
	var fired: Array[SimEvent] = _events_of(highs.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1, "high ground reaches an enemy at spawn x = 9500")
	var shot: SimProjectile = highs.projectiles[0]
	assert_eq(shot.speed, 51, "45 * 23 / 20, floored")
	assert_eq(shot.start_x, 620)

	# Same shooter on loam: max target x = 8500, so it waits until the enemy is in range.
	var loam := BattleSim.new(1, _cfg({
		"spawns": [{"tick": 1, "lane": 0, "kind": "gloamling", "x": 9500}],
	}))
	loam.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 0})
	var first_fire_tick: int = -1
	for _i in 400:
		loam.tick()
		for event in loam.drain_events():
			if event.type == BattleSim.EVENT_PROJECTILE_FIRED:
				first_fire_tick = event.tick
		if first_fire_tick != -1:
			break
	# Enemy pos at the start of tick k is 9500 - 3 * (k - 1); first <= 8500 at k = 335.
	assert_eq(first_fire_tick, 335)
	assert_eq(loam.projectiles[0].speed, 45)


func test_high_ground_shortens_lobbed_flight_and_twinbell_gets_the_bonus_too() -> void:
	var sim := BattleSim.new(1, _cfg({
		"terrain_rows": ["H........", ".........", ".........", ".........", "........."],
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "gloamling", "x": 2000, "speed": 1},
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 2000, "speed": 1},
		],
	}))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 0})
	sim.tick()
	var shot: SimProjectile = sim.projectiles[0]
	assert_eq(shot.total_flight_ticks, 52, "60 * 20 / 23, floored")
	assert_eq(shot.flight_ticks_left, 51, "first flight tick already elapsed on the fire tick")

	# Twinbell on high ground (lane 0, col 0) fires at a lane-1 enemy with boosted speed.
	var twin := BattleSim.new(1, _cfg({
		"terrain_rows": ["H........", ".........", ".........", ".........", "........."],
		"spawns": [
			{"tick": 1, "lane": 0, "kind": "gloamling", "x": 2000, "speed": 1},
			{"tick": 1, "lane": 1, "kind": "gloamling", "x": 2000, "speed": 1},
		],
	}))
	twin.enqueue_command({"type": "plant_flora", "flora": "twinbell", "lane": 0, "column": 0})
	twin.tick()
	var shots: Array[SimEvent] = _events_of(twin.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(shots.size(), 1)
	assert_eq(int(shots[0].data["lane"]), 0, "first Twinbell shot prefers its own lane")
	assert_eq(twin.projectiles[0].speed, 51)
