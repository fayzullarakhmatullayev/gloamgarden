extends "res://tests/framework/test_case.gd"


func test_default_loadout_order() -> void:
	var loadout: Array[StringName] = M1Catalog.default_loadout()
	assert_eq(loadout, [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom"])
	assert_eq(M1Catalog.LANTERNBUD, &"lanternbud")
	assert_eq(M1Catalog.THISTLE_SLINGER, &"thistle_slinger")
	assert_eq(M1Catalog.BRAMBLE_BULWARK, &"bramble_bulwark")
	assert_eq(M1Catalog.CINDERBLOOM, &"cinderbloom")
	assert_eq(M1Catalog.GLOAMLING, &"gloamling")
	assert_eq(M1Catalog.SKITTER, &"skitter")
	assert_eq(M1Catalog.BARKBACK, &"barkback")

	# Callers get a fresh array each time.
	var first: Array[StringName] = M1Catalog.default_loadout()
	first.clear()
	assert_eq(M1Catalog.default_loadout().size(), 4)


func test_flora_definitions_are_complete_and_on_spec() -> void:
	var defs: Dictionary = M1Catalog.flora_defs()
	assert_eq(defs.size(), 4)

	for key in defs:
		var def: FloraDef = defs[key]
		assert_ne(def, null)
		assert_eq(def.id, key)
		assert_true(not def.display_name.is_empty(), "%s needs a display name" % str(key))
		assert_true(not def.role.is_empty(), "%s needs a role" % str(key))
		assert_true(not def.description.is_empty(), "%s needs a description" % str(key))
		assert_gt(float(def.cost), 0.0)
		assert_gt(float(def.recharge_ticks), 0.0)
		assert_gt(float(def.max_hp), 0.0)
		assert_true(def.placeholder_color is Color)
		var behaviors: Array = [M1Catalog.PRODUCER, M1Catalog.SHOOTER, M1Catalog.BLOCKER, M1Catalog.LOBBER]
		assert_true(behaviors.has(def.behavior), "%s has known behavior" % str(key))

	var bud: FloraDef = defs[M1Catalog.LANTERNBUD]
	assert_eq(bud.cost, 50)
	assert_eq(bud.recharge_ticks, 450)
	assert_eq(bud.max_hp, 40)
	assert_eq(bud.behavior, M1Catalog.PRODUCER)
	assert_eq(bud.produce_value, 25)
	assert_eq(bud.first_produce_ticks, 480)
	assert_eq(bud.produce_interval_ticks, 840)
	assert_eq(bud.damage, 0)

	var thistle: FloraDef = defs[M1Catalog.THISTLE_SLINGER]
	assert_eq(thistle.cost, 100)
	assert_eq(thistle.recharge_ticks, 300)
	assert_eq(thistle.max_hp, 80)
	assert_eq(thistle.behavior, M1Catalog.SHOOTER)
	assert_eq(thistle.damage, 20)
	assert_eq(thistle.attack_interval_ticks, 84)
	assert_eq(thistle.projectile_kind, &"thistle")
	assert_eq(thistle.projectile_speed, 45)
	assert_false(thistle.ignores_armor)
	assert_eq(thistle.splash_radius, 0)

	var bulwark: FloraDef = defs[M1Catalog.BRAMBLE_BULWARK]
	assert_eq(bulwark.cost, 50)
	assert_eq(bulwark.recharge_ticks, 450)
	assert_eq(bulwark.max_hp, 400)
	assert_eq(bulwark.behavior, M1Catalog.BLOCKER)
	assert_eq(bulwark.damage, 0, "blockers do not attack")
	assert_eq(bulwark.produce_value, 0, "blockers do not produce")

	var cinder: FloraDef = defs[M1Catalog.CINDERBLOOM]
	assert_eq(cinder.cost, 150)
	assert_eq(cinder.recharge_ticks, 720)
	assert_eq(cinder.max_hp, 80)
	assert_eq(cinder.behavior, M1Catalog.LOBBER)
	assert_eq(cinder.damage, 45)
	assert_eq(cinder.attack_interval_ticks, 180)
	assert_eq(cinder.projectile_kind, &"ember")
	assert_eq(cinder.flight_ticks, 60)
	assert_eq(cinder.splash_radius, 900)
	assert_true(cinder.ignores_armor)


func test_enemy_definitions_are_complete_and_on_spec() -> void:
	var defs: Dictionary = M1Catalog.enemy_defs()
	assert_eq(defs.size(), 3)

	for key in defs:
		var def: EnemyDef = defs[key]
		assert_ne(def, null)
		assert_eq(def.id, key)
		assert_true(not def.display_name.is_empty(), "%s needs a display name" % str(key))
		assert_gt(float(def.max_hp), 0.0)
		assert_gt(float(def.speed), 0.0)
		assert_gt(float(def.damage), 0.0)
		assert_gt(float(def.attack_interval_ticks), 0.0)
		assert_ge(float(def.armor), 0.0)
		assert_true(def.placeholder_color is Color)

	var gloamling: EnemyDef = defs[M1Catalog.GLOAMLING]
	assert_eq(gloamling.max_hp, 100)
	assert_eq(gloamling.speed, 3)
	assert_eq(gloamling.damage, 10)
	assert_eq(gloamling.attack_interval_ticks, 30)
	assert_eq(gloamling.armor, 0)

	var skitter: EnemyDef = defs[M1Catalog.SKITTER]
	assert_eq(skitter.max_hp, 60)
	assert_eq(skitter.speed, 6)
	assert_eq(skitter.damage, 6)
	assert_eq(skitter.attack_interval_ticks, 20)
	assert_eq(skitter.armor, 0)

	var barkback: EnemyDef = defs[M1Catalog.BARKBACK]
	assert_eq(barkback.max_hp, 220)
	assert_eq(barkback.speed, 2)
	assert_eq(barkback.damage, 14)
	assert_eq(barkback.attack_interval_ticks, 36)
	assert_eq(barkback.armor, 5)


func test_catalog_returns_fresh_objects_each_call() -> void:
	var defs_a: Dictionary = M1Catalog.flora_defs()
	(defs_a[M1Catalog.LANTERNBUD] as FloraDef).cost = 999
	assert_eq(M1Catalog.flora_defs()[M1Catalog.LANTERNBUD].cost, 50)

	var enemies_a: Dictionary = M1Catalog.enemy_defs()
	(enemies_a[M1Catalog.GLOAMLING] as EnemyDef).max_hp = 1
	assert_eq(M1Catalog.enemy_defs()[M1Catalog.GLOAMLING].max_hp, 100)

	var level_a: Dictionary = M1Catalog.greybox_level()
	(level_a["waves"] as Array).clear()
	level_a["starting_lumen"] = 0
	var level_b: Dictionary = M1Catalog.greybox_level()
	assert_eq((level_b["waves"] as Array).size(), 4)
	assert_eq(int(level_b["starting_lumen"]), 150)


func test_greybox_level_config_shape() -> void:
	var level: Dictionary = M1Catalog.greybox_level()
	assert_true(str(level["name"]).contains("Hearthgarden"))
	assert_true(str(level["name"]).contains("First Bloom"))
	assert_eq(int(level["starting_lumen"]), 150)
	assert_eq(level["loadout"], M1Catalog.default_loadout())
	assert_true(level["lumen_enabled"])
	assert_eq(int(level["lumen_first_tick"]), 180)
	assert_eq(int(level["lumen_interval_ticks"]), 480)
	assert_eq(int(level["lumen_ttl_ticks"]), 600)
	assert_eq(int(level["lumen_value"]), 25)
	assert_eq(int(level["lumen_max_drops"]), 12)

	var defs: Dictionary = level["enemy_defs"]
	var waves: Array = level["waves"]
	assert_eq(waves.size(), 4)
	var expected_starts: Array[int] = [1200, 2700, 4500, 6600]
	var expected_counts: Array[int] = [4, 6, 8, 10]
	var total_spawns: int = 0
	for i in waves.size():
		var wave: Dictionary = waves[i]
		assert_eq(int(wave["start_tick"]), expected_starts[i])
		var spawns: Array = wave["spawns"]
		assert_eq(spawns.size(), expected_counts[i])
		total_spawns += spawns.size()
		for raw in spawns:
			var spawn: Dictionary = raw
			assert_ge(float(int(spawn["delay"])), 0.0)
			assert_in_range(float(int(spawn["lane"])), 0.0, 4.0)
			assert_true(defs.has(StringName(str(spawn["kind"]))), "spawn kind %s is defined" % str(spawn["kind"]))
	assert_eq(total_spawns, 28)


func test_greybox_level_builds_runnable_sim_with_documented_start() -> void:
	var sim := BattleSim.new(424242, M1Catalog.greybox_level())
	assert_eq(sim.lumen, 150)
	assert_eq(sim.loadout, M1Catalog.default_loadout())
	assert_eq(sim.waves.size(), 4)
	var expected_starts: Array[int] = [1200, 2700, 4500, 6600]
	var expected_counts: Array[int] = [4, 6, 8, 10]
	for i in 4:
		assert_eq(int(sim.waves[i]["index"]), i + 1)
		assert_eq(int(sim.waves[i]["start_tick"]), expected_starts[i])
		assert_eq(int(sim.waves[i]["total_spawns"]), expected_counts[i])
		assert_eq(int(sim.waves[i]["spawned"]), 0)
		assert_eq(sim.waves[i]["started"], false)
		assert_eq(sim.waves[i]["cleared"], false)
	for kind in sim.loadout:
		assert_eq(sim.get_card_ready_tick(kind), 0)
		assert_ne(sim.get_flora_def(kind), null)
	assert_ne(sim.get_enemy_def(M1Catalog.SKITTER), null)

	sim.advance(1199)  # tick 1199
	assert_eq(sim.current_tick, 1199)
	assert_eq(sim.enemies_spawned, 0)
	assert_eq(sim.waves[0]["started"], false)

	# Sky drops at ticks 180, 660 and 1140; the tick-180 drop expired at 780.
	var drop_ids: Array[int] = []
	for drop in sim.lumen_drops:
		drop_ids.append(drop.id)
	assert_eq(drop_ids, [2, 3])
	for drop in sim.lumen_drops:
		assert_eq(drop.spawn_tick % 480, 180)
		assert_eq(drop.value, 25)
		assert_eq(drop.expires_tick - drop.spawn_tick, 600)

	sim.tick()  # tick 1200: wave 1 starts and its first Gloamling enters
	assert_eq(sim.waves[0]["started"], true)
	assert_eq(sim.waves[0]["spawned"], 1, "only the delay-0 spawn is out on tick 1200")
	assert_eq(sim.waves[0]["alive"], 1)
	assert_eq(sim.waves[1]["started"], false)
	assert_eq(sim.enemies.size(), 1)
	var first: SimEnemy = sim.enemies[0]
	assert_eq(first.kind, M1Catalog.GLOAMLING)
	assert_eq(first.lane, 2)
	assert_eq(first.hp, 100)
	assert_eq(first.speed, 3)
	assert_eq(first.damage, 10)
	assert_eq(first.attack_interval_ticks, 30)
	assert_eq(first.armor, 0)
	assert_eq(first.wave_index, 1)
	assert_eq(first.pos_x, 9497, "9500 spawn, then one 3-unit step on tick 1200")

	# Same seed and config → identical hash.
	var twin := BattleSim.new(424242, M1Catalog.greybox_level())
	twin.advance(1200)
	assert_eq(twin.get_state_hash(), sim.get_state_hash())
