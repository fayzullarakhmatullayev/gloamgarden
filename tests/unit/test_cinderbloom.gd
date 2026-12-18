extends "res://tests/framework/test_case.gd"


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _config(spawns: Array, extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": 1000,
		"lumen_enabled": false,
		"spawns": spawns,
	}
	config.merge(extra, true)
	return config


func _splash_spawns() -> Array:
	return [
		{"tick": 1, "lane": 2, "kind": "barkback", "x": 3000, "speed": 1},  # id 1, far same lane
		{"tick": 1, "lane": 2, "kind": "barkback", "x": 2000, "speed": 1},  # id 2, target (nearest)
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 2000, "speed": 1}, # id 3, adjacent lane
		{"tick": 1, "lane": 3, "kind": "gloamling", "x": 2000, "speed": 1}, # id 4, adjacent lane
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 2000, "speed": 1}, # id 5, two lanes away
	]


func test_lobbed_shot_tracks_target_lands_at_flight_end_and_splashes_adjacent_lanes() -> void:
	# Cinderbloom at (2, 0): pos 500, damage 45, interval 180, flight 60,
	# splash radius 900 across lanes 1..3, ignores armor.
	# Target id 2 starts at x = 2000, speed 1: at tick 60 it is at 2000 - 59 = 1941.
	var sim := BattleSim.new(1, _config(_splash_spawns()))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 2, "column": 0})
	sim.tick()  # tick 1
	assert_eq(sim.lumen, 850)
	var cinder: SimFlora = sim.get_flora_at(2, 0)
	assert_eq(cinder.hp, 80)
	assert_eq(sim.projectiles.size(), 1)

	var shot: SimProjectile = sim.projectiles[0]
	assert_eq(shot.id, 1)
	assert_eq(shot.kind, &"ember")
	assert_eq(shot.lane, 2)
	assert_eq(shot.start_x, 500)
	assert_eq(shot.pos_x, 525, "500 + (2000 - 500) * 1 / 60")
	assert_eq(shot.impact_x, 2000)
	assert_eq(shot.target_id, 2)
	assert_eq(shot.total_flight_ticks, 60)
	assert_eq(shot.flight_ticks_left, 59)
	assert_eq(shot.splash_radius, 900)
	assert_eq(shot.damage, 45)
	assert_true(shot.ignores_armor)
	assert_true(shot.is_lobbed)
	assert_eq(shot.source_flora_id, 1)
	assert_eq(cinder.attack_cooldown, 180)

	var events: Array[SimEvent] = sim.drain_events()
	var fired: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0].tick, 1)
	assert_eq(int(fired[0].data["projectile_id"]), 1)
	assert_eq(fired[0].data["kind"], &"ember")
	assert_eq(int(fired[0].data["lane"]), 2)
	assert_eq(int(fired[0].data["x"]), 500)
	assert_eq(int(fired[0].data["impact_x"]), 2000)
	assert_eq(int(fired[0].data["flight_ticks"]), 60)
	assert_eq(int(fired[0].data["target_id"]), 2)
	assert_eq(int(fired[0].data["source_flora_id"]), 1)
	assert_true(bool(fired[0].data["is_lobbed"]))
	assert_eq(_events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT).size(), 0)
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_HIT).size(), 0)

	# Mid-flight: the aim point follows the moving target (it has walked 29 steps).
	sim.advance(29)  # tick 30
	assert_eq(shot.flight_ticks_left, 30)
	assert_eq(shot.impact_x, 2000 - 29, "target position during tick 30's projectile phase")
	assert_eq(shot.pos_x, 500 + ((1971 - 500) * 30) / 60)
	# No hits yet even though the corridor toward the target has other enemies.
	for spawn_id in [1, 2, 3, 4, 5]:
		assert_eq(sim.find_enemy(spawn_id).hp, sim.find_enemy(spawn_id).max_hp)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT).size(), 0)

	sim.advance(29)  # tick 59: still airborne
	assert_eq(sim.current_tick, 59)
	assert_eq(shot.flight_ticks_left, 1)
	assert_eq(sim.projectiles.size(), 1)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_IMPACT).size(), 0)

	sim.tick()  # tick 60: impact
	events = sim.drain_events()
	assert_eq(sim.projectiles.size(), 0, "spent lob is compacted")
	var impacts: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 1)
	assert_eq(impacts[0].tick, 60)
	assert_eq(int(impacts[0].data["projectile_id"]), 1)
	assert_eq(impacts[0].data["kind"], &"ember")
	assert_eq(int(impacts[0].data["lane"]), 2)
	assert_eq(int(impacts[0].data["x"]), 1941)
	assert_eq(impacts[0].data["hit_enemy_ids"], [2, 3, 4])
	assert_eq(int(impacts[0].data["source_flora_id"]), 1)
	assert_true(bool(impacts[0].data["is_lobbed"]))

	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 3)
	# Target Barkback: armor 5 is ignored, full 45 gets through.
	assert_eq(int(hits[0].data["enemy_id"]), 2)
	assert_eq(hits[0].data["kind"], &"barkback")
	assert_eq(int(hits[0].data["amount"]), 45)
	assert_eq(int(hits[0].data["raw_damage"]), 45)
	assert_eq(int(hits[0].data["armor_absorbed"]), 0)
	assert_eq(int(hits[0].data["hp"]), 175)
	assert_eq(hits[0].data["source"], &"ember")
	assert_eq(int(hits[0].data["source_flora_id"]), 1)
	assert_eq(hits[0].tick, 60)
	# Adjacent-lane Gloamlings also take 45, even one lane up/down.
	assert_eq(int(hits[1].data["enemy_id"]), 3)
	assert_eq(int(hits[1].data["lane"]), 1)
	assert_eq(int(hits[1].data["amount"]), 45)
	assert_eq(int(hits[1].data["hp"]), 55)
	assert_eq(int(hits[2].data["enemy_id"]), 4)
	assert_eq(int(hits[2].data["lane"]), 3)
	assert_eq(int(hits[2].data["amount"]), 45)
	assert_eq(int(hits[2].data["hp"]), 55)

	# Same lane 1000 units away (outside radius 900) and lane 0 (two lanes away)
	# are untouched.
	assert_eq(sim.find_enemy(1).hp, 220)
	assert_eq(sim.find_enemy(5).hp, 100)
	assert_eq(sim.enemies_killed, 0, "nobody dies to a single ember in this setup")

	# Second ember fires 180 ticks after the first.
	sim.advance(120)  # tick 180
	assert_eq(sim.current_tick, 180)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED).size(), 0)
	sim.tick()  # tick 181
	var fired2: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired2.size(), 1)
	assert_eq(fired2[0].tick, 181)
	assert_eq(int(fired2[0].data["projectile_id"]), 2)
	assert_eq(int(fired2[0].data["target_id"]), 2)
	assert_eq(int(fired2[0].data["impact_x"]), 1820, "target at 2000 - 180")
	assert_eq(cinder.attack_cooldown, 180)


func test_splash_radius_is_inclusive_at_exact_boundary() -> void:
	# Same setup, but splashing exactly 1000 units: the far Barkback is at
	# 3000 - 59 = 2941, which is exactly 1000 from the impact at 1941.
	var defs: Dictionary = M1Catalog.flora_defs()
	(defs[&"cinderbloom"] as FloraDef).splash_radius = 1000
	var sim := BattleSim.new(1, _config(_splash_spawns(), {"flora_defs": defs}))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 2, "column": 0})
	sim.advance(60)  # tick 60
	var impacts: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 1)
	assert_eq(int(impacts[0].data["x"]), 1941)
	assert_eq(impacts[0].data["hit_enemy_ids"], [1, 2, 3, 4])
	assert_eq(sim.find_enemy(1).hp, 175)
	assert_eq(sim.find_enemy(5).hp, 100, "lane 0 is still out of reach")


func test_lob_still_lands_at_last_known_position_when_target_dies_mid_flight() -> void:
	# Cinderbloom at (0, 0) and Thistle Slinger at (0, 1) both target enemy 1
	# (lane 0, x = 1600, hp 20). The thistle's thorns land on tick 1 and kill it;
	# the ember keeps flying to x = 1600 and bursts over the lane-1 enemy instead.
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1600, "speed": 1, "hp": 20},
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 1600, "speed": 1},
	]))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 0})
	sim.enqueue_command({"type": "plant_flora", "flora": "thistle_slinger", "lane": 0, "column": 1})
	sim.tick()  # tick 1
	assert_eq(sim.lumen, 750)
	assert_eq(sim.projectiles_fired_count, 2)

	var events: Array[SimEvent] = sim.drain_events()
	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 1)
	assert_eq(int(died[0].data["enemy_id"]), 1)
	assert_eq(died[0].data["source"], &"thistle")
	assert_eq(int(died[0].data["source_flora_id"]), 2)
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].id, 2)
	assert_eq(sim.projectiles.size(), 1, "only the ember remains in flight")
	var ember: SimProjectile = sim.projectiles[0]
	assert_eq(ember.kind, &"ember")
	assert_eq(ember.target_id, 1)
	assert_eq(ember.impact_x, 1600, "target was still alive when the ember updated on tick 1")
	assert_eq(ember.flight_ticks_left, 59)
	assert_eq(ember.pos_x, 500 + (1100 / 60))

	# Target id 1 no longer exists: the ember stops tracking and keeps aim 1600.
	sim.advance(58)  # tick 59
	assert_eq(sim.current_tick, 59)
	assert_eq(ember.impact_x, 1600)
	assert_eq(ember.flight_ticks_left, 1)
	assert_eq(sim.projectiles.size(), 1)
	sim.drain_events()

	sim.tick()  # tick 60
	events = sim.drain_events()
	assert_eq(sim.projectiles.size(), 0)
	var impacts: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 1)
	assert_eq(impacts[0].tick, 60)
	assert_eq(int(impacts[0].data["x"]), 1600)
	assert_eq(int(impacts[0].data["lane"]), 0)
	assert_eq(impacts[0].data["hit_enemy_ids"], [2], "lane 1 enemy at 1541 is 59 units from the burst")
	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(int(hits[0].data["enemy_id"]), 2)
	assert_eq(int(hits[0].data["hp"]), 55)


func test_lobber_does_not_fire_without_a_target_ahead_in_its_lane() -> void:
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 6000, "speed": 1},
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 2500, "speed": 1},
	]))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 0, "column": 4})
	sim.advance(100)  # cinder at pos 4500; lane 0 enemy is at 2401 (behind); lane 1 at 5901
	assert_eq(sim.flora[0].attack_cooldown, 0)
	assert_eq(sim.projectiles_fired_count, 0)
	assert_eq(sim.projectiles.size(), 0)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED).size(), 0)


func test_lob_impact_event_lists_multiple_kills_and_removes_them() -> void:
	# Custom def: heavy lob (damage 100) so every Gloamling in the burst dies.
	# Target id 1 (x = 3000) is hit at 2941 along with id 2 (lane 1), id 3 (lane 3)
	# and id 4 (same lane at 3100 - 59 = 3041, only 100 units away).
	var defs: Dictionary = M1Catalog.flora_defs()
	(defs[&"cinderbloom"] as FloraDef).damage = 100
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3000, "speed": 1},
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 3000, "speed": 1},
		{"tick": 1, "lane": 3, "kind": "gloamling", "x": 3000, "speed": 1},
		{"tick": 1, "lane": 2, "kind": "gloamling", "x": 3100, "speed": 1},
	], {"flora_defs": defs}))
	sim.enqueue_command({"type": "plant_flora", "flora": "cinderbloom", "lane": 2, "column": 0})
	sim.advance(60)  # tick 60: impact at 2941 (target at 3000 - 59)
	var events: Array[SimEvent] = sim.drain_events()
	var impacts: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 1)
	assert_eq(int(impacts[0].data["x"]), 2941)
	assert_eq(impacts[0].data["hit_enemy_ids"], [1, 2, 3, 4])
	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 4)
	for hit in hits:
		assert_eq(int(hit.data["hp"]), 0)
		assert_eq(int(hit.data["amount"]), 100)
	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 4)
	var died_ids: Array[int] = []
	for event in died:
		died_ids.append(int(event.data["enemy_id"]))
		assert_eq(event.tick, 60)
		assert_eq(event.data["source"], &"ember")
		assert_eq(int(event.data["source_flora_id"]), 1)
	assert_eq(died_ids, [1, 2, 3, 4])
	assert_eq(sim.enemies.size(), 0, "all four are compacted at end of tick")
	assert_eq(sim.enemies_killed, 4)
	assert_eq(sim.enemies_removed, 4)
	assert_eq(sim.projectiles.size(), 0)
	assert_eq(sim.flora.size(), 1, "the Cinderbloom survives")
	assert_eq(sim.is_lost, false)
	assert_eq(sim.is_won, false, "no waves configured means no win condition")
