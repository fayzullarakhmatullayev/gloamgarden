extends "res://tests/framework/test_case.gd"


func _events_of(events: Array[SimEvent], type: StringName) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event in events:
		if event.type == type:
			found.append(event)
	return found


func _config(spawns: Array = [], extra: Dictionary = {}) -> Dictionary:
	var config := {
		"starting_lumen": 1000,
		"lumen_enabled": false,
		"spawns": spawns,
	}
	config.merge(extra, true)
	return config


func _plant(sim: BattleSim, kind: StringName, lane: int, column: int) -> void:
	sim.enqueue_command({"type": "plant_flora", "flora": kind, "lane": lane, "column": column})


func test_direct_shot_fires_tracks_and_hits_at_documented_tick() -> void:
	# Thistle Slinger at (0, 0): pos_x = 500, muzzle at 620, projectile speed 45.
	# Gloamling spawns at tick 1 at x = 1000, speed 1.
	# At projectile phase of tick n: projectile = 620 + 45n, enemy = 1000 - (n - 1).
	# First n with distance <= 200 is n = 4 (distance 197): x = 800, enemy at 997.
	var sim := BattleSim.new(1, _config([{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1}]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()  # tick 1
	sim.drain_events()

	sim.advance(2)  # tick 3
	assert_eq(sim.current_tick, 3)
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora[0].attack_cooldown, 82, "84 after firing at tick 1, then 2 flora-phase decrements")
	assert_eq(sim.projectiles.size(), 1)
	var shot: SimProjectile = sim.projectiles[0]
	assert_eq(shot.id, 1)
	assert_eq(shot.kind, &"thistle")
	assert_eq(shot.lane, 0)
	assert_eq(shot.pos_x, 755, "moves +45 on its spawn tick and each tick after")
	assert_eq(shot.speed, 45)
	assert_eq(shot.damage, 20)
	assert_eq(shot.source_flora_id, 1)
	assert_eq(shot.target_id, 1)
	assert_false(shot.is_lobbed)
	assert_eq(shot.splash_radius, 0)
	assert_eq(shot.flight_ticks_left, 0)
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].pos_x, 997, "enemy walked 1000 → 999 → 998 → 997")
	assert_eq(sim.enemies[0].hp, 100, "no hit yet: tick-3 distance was 243")

	sim.tick()  # tick 4: hit
	var events: Array[SimEvent] = sim.drain_events()
	var impacts: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 1)
	assert_eq(impacts[0].tick, 4)
	assert_eq(int(impacts[0].data["projectile_id"]), 1)
	assert_eq(impacts[0].data["kind"], &"thistle")
	assert_eq(int(impacts[0].data["lane"]), 0)
	assert_eq(int(impacts[0].data["x"]), 800)
	assert_eq(impacts[0].data["hit_enemy_ids"], [1])
	assert_eq(int(impacts[0].data["source_flora_id"]), 1)
	assert_false(bool(impacts[0].data["is_lobbed"]))

	var hits: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].tick, 4)
	assert_eq(int(hits[0].data["enemy_id"]), 1)
	assert_eq(hits[0].data["kind"], &"gloamling")
	assert_eq(int(hits[0].data["amount"]), 20)
	assert_eq(int(hits[0].data["raw_damage"]), 20)
	assert_eq(int(hits[0].data["armor_absorbed"]), 0)
	assert_eq(int(hits[0].data["hp"]), 80)
	assert_eq(hits[0].data["source"], &"thistle")
	assert_eq(int(hits[0].data["source_flora_id"]), 1)
	assert_eq(int(hits[0].data["lane"]), 0)

	assert_eq(sim.projectiles.size(), 0, "spent projectile is compacted at end of tick")
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].hp, 80)
	assert_eq(sim.enemies[0].pos_x, 996, "hit happens before the enemy's tick-4 move")


func test_projectile_fired_event_payload() -> void:
	var sim := BattleSim.new(1, _config([{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1}]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()
	var fired: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0].tick, 1)
	assert_eq(int(fired[0].data["projectile_id"]), 1)
	assert_eq(fired[0].data["kind"], &"thistle")
	assert_eq(int(fired[0].data["lane"]), 0)
	assert_eq(int(fired[0].data["x"]), 620)
	assert_eq(int(fired[0].data["target_id"]), 1)
	assert_eq(int(fired[0].data["source_flora_id"]), 1)
	assert_false(bool(fired[0].data["is_lobbed"]))
	assert_eq(sim.projectiles_fired_count, 1)
	assert_eq(sim.flora[0].attack_cooldown, 84)


func test_shooter_waits_for_target_and_fires_on_interval() -> void:
	# Enemy spawns at tick 200 at x = 1500, speed 1. Thistle fires at tick 200,
	# and again exactly 84 ticks later at tick 284.
	var sim := BattleSim.new(1, _config([
		{"tick": 200, "lane": 0, "kind": "gloamling", "x": 1500, "speed": 1},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.advance(199)  # tick 199 (the plant command executed at tick 1)
	assert_eq(sim.current_tick, 199)
	assert_eq(sim.projectiles_fired_count, 0, "no target before the enemy spawns")
	assert_eq(sim.flora[0].attack_cooldown, 0, "cooldown stays at 0 while idle")
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED).size(), 0)

	sim.tick()  # tick 200: enemy spawns, then the flora phase fires
	var fired: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1, "flora phase runs after spawns on tick 200")
	assert_eq(fired[0].tick, 200)
	assert_eq(sim.flora[0].attack_cooldown, 84)

	sim.advance(83)  # tick 283
	assert_eq(sim.projectiles_fired_count, 1)
	assert_eq(sim.flora[0].attack_cooldown, 1)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED).size(), 0)

	sim.tick()  # tick 284: second shot
	fired = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0].tick, 284)
	assert_eq(int(fired[0].data["projectile_id"]), 2)
	assert_eq(sim.projectiles_fired_count, 2)
	assert_eq(sim.flora[0].attack_cooldown, 84)

	sim.advance(84)  # tick 368: third shot
	fired = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0].tick, 368)
	assert_eq(sim.projectiles_fired_count, 3)

	# Hit timing cross-check on a fresh run: the first shot (fired tick 200) lands
	# on tick 214 (projectile 620 + 45 * 15 = 1295, enemy 1500 - 14 = 1486,
	# distance 191), and the second shot (tick 284) lands on tick 296 (1205 vs
	# 1404, distance 199).
	var sim2 := BattleSim.new(1, _config([
		{"tick": 200, "lane": 0, "kind": "gloamling", "x": 1500, "speed": 1},
	]))
	_plant(sim2, &"thistle_slinger", 0, 0)
	var hit_ticks: Array[int] = []
	for t in 296:
		sim2.tick()
		for event in sim2.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT:
				hit_ticks.append(event.tick)
	assert_eq(hit_ticks, [214, 296])
	assert_eq(sim2.enemies[0].hp, 60)


func test_shooter_ignores_enemies_in_other_lanes_or_behind_it() -> void:
	# Thistle at (0, 4): pos_x = 4500. Enemy in lane 0 at x = 2000 is behind it;
	# enemy in lane 1 at x = 5000 is in another lane.
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 5000, "speed": 1},
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 2000, "speed": 1},
	]))
	_plant(sim, &"thistle_slinger", 0, 4)
	sim.advance(100)
	assert_eq(sim.current_tick, 100)
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora[0].attack_cooldown, 0, "never fired, cooldown stayed 0")
	assert_eq(sim.projectiles.size(), 0)
	assert_eq(sim.projectiles_fired_count, 0)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED).size(), 0)


func test_shooter_targets_nearest_to_threshold_enemy() -> void:
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 4000, "speed": 1},
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 3000, "speed": 1},
		{"tick": 1, "lane": 1, "kind": "gloamling", "x": 2000, "speed": 1},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()
	var fired: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(int(fired[0].data["target_id"]), 2, "x = 3000 is closer to the threshold than x = 4000")
	assert_eq(sim.projectiles[0].target_id, 2)
	assert_eq(sim.projectiles[0].pos_x, 665)


func test_shooter_breaks_target_ties_by_array_order() -> void:
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 3000, "speed": 1},
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 3000, "speed": 1},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()
	var fired: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_FIRED)
	assert_eq(fired.size(), 1)
	assert_eq(int(fired[0].data["target_id"]), 1, "equal positions resolve to the earlier enemy")


func test_direct_hits_are_reduced_by_armor_but_never_below_one() -> void:
	# Barkback: hp 220, armor 5, speed overridden to 1, x = 1000.
	# Thistle deals 20 → armor absorbs 5, 15 reaches hp (flat per hit, not depleted).
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "barkback", "x": 1000, "speed": 1},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.advance(3)  # tick 3: no hit yet
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT).size(), 0)

	sim.tick()  # tick 4: first hit
	var hit: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hit.size(), 1)
	assert_eq(hit[0].tick, 4)
	assert_eq(hit[0].data["kind"], &"barkback")
	assert_eq(int(hit[0].data["amount"]), 15)
	assert_eq(int(hit[0].data["raw_damage"]), 20)
	assert_eq(int(hit[0].data["armor_absorbed"]), 5)
	assert_eq(int(hit[0].data["hp"]), 205)
	assert_eq(sim.enemies[0].hp, 205)
	assert_eq(sim.enemies[0].armor, 5)

	# Second shot fires at tick 85 and lands at tick 87 (200 distance not met at 86).
	sim.advance(82)  # tick 86
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT).size(), 0, "no hit through tick 86")
	sim.tick()  # tick 87
	hit = _events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hit.size(), 1)
	assert_eq(hit[0].tick, 87)
	assert_eq(int(hit[0].data["amount"]), 15)
	assert_eq(int(hit[0].data["armor_absorbed"]), 5, "armor applies to every hit; it is not worn down")
	assert_eq(int(hit[0].data["hp"]), 190)


func test_armor_never_reduces_damage_below_one() -> void:
	# Armor 25 vs 20 raw damage: absorbs at most raw - 1 = 19, so 1 gets through.
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 1000, "speed": 1, "armor": 25},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.advance(4)  # tick 4
	var hit: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_ENEMY_HIT)
	assert_eq(hit.size(), 1)
	assert_eq(int(hit[0].data["amount"]), 1)
	assert_eq(int(hit[0].data["raw_damage"]), 20)
	assert_eq(int(hit[0].data["armor_absorbed"]), 19)
	assert_eq(int(hit[0].data["hp"]), 99)


func test_two_shooters_closer_one_kills_target_then_other_shot_misses_and_despawns() -> void:
	# Thistle A at (0, 0) muzzle 620 is planted on tick 1; the card recharges on
	# tick 301, when Thistle B is planted at (0, 1) muzzle 1620. An enemy spawns
	# the same tick (301) at x = 2200, speed 1, hp 20, so both fire at tick 301.
	# Shot B is closer: at tick n it is at 1620 + 45 * (n - 300), the enemy at
	# 2501 - n. Distance is 213 at tick 308 (miss) and 167 at tick 309 (hit).
	# Shot A is still far behind at 1025 when the enemy dies at 2192.
	var sim := BattleSim.new(1, _config([
		{"tick": 301, "lane": 0, "kind": "gloamling", "x": 2200, "speed": 1, "hp": 20},
	]))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()  # tick 1
	assert_eq(sim.lumen, 900)
	sim.advance(299)  # tick 300
	_plant(sim, &"thistle_slinger", 0, 1)
	sim.tick()  # tick 301: second plant, enemy spawn, both thistles fire
	assert_eq(sim.projectiles.size(), 2)
	assert_eq(sim.projectiles_fired_count, 2)
	assert_eq(sim.lumen, 800)

	sim.advance(7)  # tick 308
	assert_eq(sim.current_tick, 308)
	assert_eq(sim.projectiles.size(), 2, "at tick 308 shot B is 213 units away — just outside the radius")
	assert_eq(sim.projectiles[1].pos_x, 1980)
	# During tick 308's projectile phase the enemy was at 2193 (distance 213);
	# its enemy phase then moved it to 2192.
	assert_eq(sim.enemies[0].pos_x, 2192)
	assert_eq(sim.enemies[0].hp, 20)

	sim.tick()  # tick 309: shot B connects, shot A flies on past the dying enemy
	var events: Array[SimEvent] = sim.drain_events()
	assert_eq(_events_of(events, BattleSim.EVENT_ENEMY_HIT).size(), 1)
	var impacts_309: Array[SimEvent] = _events_of(events, BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts_309.size(), 1)
	assert_eq(int(impacts_309[0].data["projectile_id"]), 2)
	assert_eq(int(impacts_309[0].data["x"]), 2025)
	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_ENEMY_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 309)
	assert_eq(died[0].data["kind"], &"gloamling")
	assert_eq(int(died[0].data["lane"]), 0)
	assert_eq(int(died[0].data["x"]), 2192)
	assert_eq(died[0].data["source"], &"thistle")
	assert_eq(int(died[0].data["source_flora_id"]), 2)
	assert_eq(sim.enemies.size(), 0)
	assert_eq(sim.enemies_killed, 1)
	assert_eq(sim.enemies_removed, 1)
	assert_eq(sim.projectiles.size(), 1, "shot A is still flying")
	assert_eq(sim.projectiles[0].id, 1)
	assert_eq(sim.projectiles[0].pos_x, 620 + 45 * 9)
	assert_eq(sim.projectiles_fired_count, 2, "the enemy is dead; no further shots are fired")

	# Shot A despawns once pos_x > 10200: 620 + 45 * (n - 300) > 10200 →
	# n - 300 = 213, i.e. tick 513. At tick 512 it is at 10160 and still alive.
	sim.advance(203)  # tick 512
	assert_eq(sim.current_tick, 512)
	assert_eq(sim.projectiles.size(), 1)
	assert_eq(sim.projectiles[0].pos_x, 10160)
	sim.tick()  # tick 513: pos 10205 → despawn
	assert_eq(sim.projectiles.size(), 0)
	var impacts: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_PROJECTILE_IMPACT)
	assert_eq(impacts.size(), 0, "a missed shot produces no impact event")


func test_flora_acts_before_a_mortal_bite_in_the_same_tick() -> void:
	# Thistle with 10 hp at (0, 0); Gloamling spawns in biting range at tick 1.
	# Tick 1 order: plant → spawn → flora fires → projectile hits (enemy 100 → 80)
	# → enemy bites and destroys the thistle.
	var defs: Dictionary = M1Catalog.flora_defs()
	(defs[&"thistle_slinger"] as FloraDef).max_hp = 10
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 750, "speed": 1},
	], {"flora_defs": defs}))
	_plant(sim, &"thistle_slinger", 0, 0)
	sim.tick()  # tick 1

	var events: Array[SimEvent] = sim.drain_events()
	var order: Array[String] = []
	for event in events:
		order.append("%s@%d" % [event.type, event.tick])
	assert_eq(order, [
		"flora_planted@1",
		"enemy_spawned@1",
		"projectile_fired@1",
		"projectile_impact@1",
		"enemy_hit@1",
		"flora_hit@1",
		"flora_died@1",
	])
	assert_eq(int(_events_of(events, BattleSim.EVENT_ENEMY_HIT)[0].data["hp"]), 80)

	var died: SimEvent = _events_of(events, BattleSim.EVENT_FLORA_DIED)[0]
	assert_eq(int(died.data["flora_id"]), 1)
	assert_eq(died.data["kind"], &"thistle_slinger")
	assert_eq(int(died.data["lane"]), 0)
	assert_eq(int(died.data["column"]), 0)
	assert_eq(int(died.data["x"]), 500)
	assert_eq(died.data["reason"], "eaten")
	assert_eq(int(died.data["enemy_id"]), 1)

	var hurt: SimEvent = _events_of(events, BattleSim.EVENT_FLORA_HIT)[0]
	assert_eq(int(hurt.data["damage"]), 10)
	assert_eq(int(hurt.data["hp"]), 0)
	assert_eq(int(hurt.data["flora_id"]), 1)
	assert_eq(int(hurt.data["enemy_id"]), 1)

	assert_eq(sim.flora.size(), 0, "dead flora is compacted")
	assert_eq(sim.flora_lost_count, 1)
	assert_eq(sim.get_flora_at(0, 0), null)
	assert_eq(sim.projectiles.size(), 0)
	assert_eq(sim.enemies[0].hp, 80)


func test_blocker_holds_enemy_at_contact_and_dies_after_forty_bites() -> void:
	# Bramble Bulwark at (0, 0): pos 500, contact x 750, hp 400.
	# Gloamling at x = 900, speed 3, damage 10, interval 30.
	# Tick 50: enemy moves 753 → 750 and bites immediately (hp 390).
	# Bites at ticks 50, 80, 110, ... ; 40th bite at tick 50 + 30 * 39 = 1220.
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 900, "speed": 3},
	]))
	_plant(sim, &"bramble_bulwark", 0, 0)
	sim.tick()  # tick 1
	assert_eq(sim.lumen, 950)
	assert_eq(sim.flora[0].hp, 400)
	assert_eq(sim.enemies[0].pos_x, 897)
	sim.drain_events()

	sim.advance(48)  # tick 49
	assert_eq(sim.enemies[0].pos_x, 753, "stops just before contact; 753 > 750")
	assert_eq(sim.flora[0].hp, 400)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT).size(), 0)

	sim.tick()  # tick 50: reaches 750 and bites
	assert_eq(sim.enemies[0].pos_x, 750)
	assert_eq(sim.flora[0].hp, 390)
	assert_eq(sim.enemies[0].attack_cooldown, 30)
	var hurt: Array[SimEvent] = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT)
	assert_eq(hurt.size(), 1)
	assert_eq(hurt[0].tick, 50)
	assert_eq(int(hurt[0].data["flora_id"]), 1)
	assert_eq(hurt[0].data["kind"], &"bramble_bulwark")
	assert_eq(int(hurt[0].data["lane"]), 0)
	assert_eq(int(hurt[0].data["column"]), 0)
	assert_eq(int(hurt[0].data["x"]), 500)
	assert_eq(int(hurt[0].data["damage"]), 10)
	assert_eq(int(hurt[0].data["hp"]), 390)
	assert_eq(int(hurt[0].data["enemy_id"]), 1)

	sim.advance(29)  # tick 79
	assert_eq(sim.enemies[0].pos_x, 750, "held in place while biting")
	assert_eq(sim.enemies[0].attack_cooldown, 1)
	assert_eq(sim.flora[0].hp, 390)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT).size(), 0)

	sim.tick()  # tick 80: second bite, 30 ticks after the first
	assert_eq(sim.flora[0].hp, 380)
	hurt = _events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT)
	assert_eq(hurt.size(), 1)
	assert_eq(hurt[0].tick, 80)
	assert_eq(int(hurt[0].data["hp"]), 380)

	sim.advance(1139)  # tick 1219: 39 bites so far, hp 10
	assert_eq(sim.current_tick, 1219)
	assert_eq(sim.enemies[0].pos_x, 750)
	assert_eq(sim.flora.size(), 1)
	assert_eq(sim.flora[0].hp, 10)
	var mid_events: Array[SimEvent] = sim.drain_events()
	var mid_hits: Array[SimEvent] = _events_of(mid_events, BattleSim.EVENT_FLORA_HIT)
	assert_eq(mid_hits.size(), 37, "bites 3 through 39 landed on ticks 110..1190")
	assert_eq(mid_hits[0].tick, 110)
	assert_eq(int(mid_hits[0].data["hp"]), 370)
	assert_eq(mid_hits[36].tick, 1190)
	assert_eq(int(mid_hits[36].data["hp"]), 10)
	assert_eq(_events_of(mid_events, BattleSim.EVENT_FLORA_DIED).size(), 0)

	sim.tick()  # tick 1220: 40th bite destroys the bulwark
	var events: Array[SimEvent] = sim.drain_events()
	hurt = _events_of(events, BattleSim.EVENT_FLORA_HIT)
	assert_eq(hurt.size(), 1)
	assert_eq(hurt[0].tick, 1220)
	assert_eq(int(hurt[0].data["hp"]), 0)
	var died: Array[SimEvent] = _events_of(events, BattleSim.EVENT_FLORA_DIED)
	assert_eq(died.size(), 1)
	assert_eq(died[0].tick, 1220)
	assert_eq(int(died[0].data["flora_id"]), 1)
	assert_eq(died[0].data["reason"], "eaten")
	assert_eq(int(died[0].data["enemy_id"]), 1)
	assert_eq(sim.flora.size(), 0)
	assert_eq(sim.flora_lost_count, 1)
	assert_eq(sim.enemies.size(), 1)
	assert_eq(sim.enemies[0].hp, 100, "enemy took no damage from the bulwark")

	# With the cell empty, the enemy resumes walking on the next tick.
	sim.tick()  # tick 1221
	assert_eq(sim.enemies[0].pos_x, 747)
	assert_eq(sim.enemies[0].attack_cooldown, 29)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT).size(), 0)


func test_enemy_does_not_attack_a_flora_in_another_lane_or_column() -> void:
	# Bulwark in lane 1, enemy walks through lane 0 column 0 unobstructed.
	var sim := BattleSim.new(1, _config([
		{"tick": 1, "lane": 0, "kind": "gloamling", "x": 760, "speed": 2},
	]))
	_plant(sim, &"bramble_bulwark", 1, 0)
	sim.advance(10)  # tick 10: enemy at 760 - 20 = 740 (inside lane 0 contact zone)
	assert_eq(sim.enemies[0].pos_x, 740)
	assert_eq(sim.flora[0].hp, 400)
	assert_eq(_events_of(sim.drain_events(), BattleSim.EVENT_FLORA_HIT).size(), 0)
	assert_eq(sim.get_plant_rejection(&"thistle_slinger", 0, 0), &"", "lane 0 cell 0 is still free")
