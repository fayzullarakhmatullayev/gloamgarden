extends "res://tests/framework/test_case.gd"
## M2 content: the slice catalog (8 flora, 9 enemies, 2 abilities, 6 levels),
## level well-formedness, and full deterministic SliceBot playthroughs of
## Hearthgarden 1-1 through 1-6.

const SEEDS: Dictionary = {
	&"hearthgarden_1_1": 1101,
	&"hearthgarden_1_2": 1202,
	&"hearthgarden_1_3": 1303,
	&"hearthgarden_1_4": 1404,
	&"hearthgarden_1_5": 1505,
	&"hearthgarden_1_6": 1606,
}

const M1_FLORA: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom",
]
const M1_ENEMIES: Array[StringName] = [&"gloamling", &"skitter", &"barkback"]
const M2_NEW_FLORA: Array[StringName] = [&"frostfern", &"twinbell", &"caltrop_creeper", &"heartroot"]
const M2_NEW_ENEMIES: Array[StringName] = [&"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback", &"rootbound_stag"]
const KNOWN_TERRAIN: String = "LSPDH."


func _sorted_keys(dict: Dictionary) -> Array:
	var keys: Array = dict.keys()
	keys.sort()
	return keys


func _sorted_names(names: Array) -> Array:
	var copy: Array = names.duplicate()
	copy.sort()
	return copy


# ---------------------------------------------------------------------------
# Catalog definitions
# ---------------------------------------------------------------------------

func test_m2_catalog_roster_matches_the_vertical_slice() -> void:
	var flora: Dictionary = M2Catalog.flora_defs()
	var expected_flora: Array = _sorted_names(M1_FLORA + M2_NEW_FLORA)
	assert_eq(_sorted_keys(flora), expected_flora, "M1's 4 flora plus Frostfern, Twinbell, Caltrop Creeper and Heartroot")
	assert_eq(M2Catalog.full_loadout().size(), 8)
	assert_eq(_sorted_names(M2Catalog.full_loadout()), expected_flora)
	assert_eq(M2Catalog.full_loadout(), [
		&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom",
		&"frostfern", &"twinbell", &"caltrop_creeper", &"heartroot",
	] as Array[StringName], "card-bar order for the full roster")

	var known_behaviors: Array[StringName] = [
		&"producer", &"shooter", &"blocker", &"lobber",
		&"twin_shooter", &"pulser", &"hazard", &"beam",
	]
	for kind in expected_flora:
		var def: FloraDef = flora[kind] as FloraDef
		assert_true(def != null, "flora def exists: %s" % kind)
		assert_eq(def.id, kind)
		assert_true(def.display_name != "", "display name: %s" % kind)
		assert_true(def.description != "", "description: %s" % kind)
		assert_true(def.cost > 0, "cost: %s" % kind)
		assert_true(def.recharge_ticks > 0, "recharge: %s" % kind)
		assert_true(def.max_hp > 0, "vitality: %s" % kind)
		assert_true(known_behaviors.has(def.behavior), "behavior %s of %s" % [String(def.behavior), kind])

	# M2 balance: Cinderbloom costs 175 here; the M1 greybox roster keeps 150.
	assert_eq((flora[&"cinderbloom"] as FloraDef).cost, 175)
	assert_eq((M1Catalog.flora_defs()[&"cinderbloom"] as FloraDef).cost, 150, "M1Catalog is untouched")
	var mutated: Dictionary = M2Catalog.flora_defs()
	(mutated[&"cinderbloom"] as FloraDef).cost = 1
	assert_eq((M2Catalog.flora_defs()[&"cinderbloom"] as FloraDef).cost, 175, "every call returns fresh objects")

	var frostfern: FloraDef = flora[&"frostfern"] as FloraDef
	assert_eq(frostfern.behavior, M2Catalog.PULSER)
	assert_eq(frostfern.cost, 125)
	assert_eq(frostfern.recharge_ticks, 600)
	assert_eq(frostfern.max_hp, 80)
	assert_eq(frostfern.attack_interval_ticks, 180)
	assert_eq(frostfern.chill_ticks, 150)

	var twinbell: FloraDef = flora[&"twinbell"] as FloraDef
	assert_eq(twinbell.behavior, M2Catalog.TWIN_SHOOTER)
	assert_eq(twinbell.cost, 150)
	assert_eq(twinbell.damage, 18)
	assert_eq(twinbell.attack_interval_ticks, 90)
	assert_eq(twinbell.projectile_kind, &"petal")
	assert_eq(twinbell.projectile_speed, 45)
	assert_true(twinbell.hits_air)
	assert_false(twinbell.ignores_armor)

	var caltrop: FloraDef = flora[&"caltrop_creeper"] as FloraDef
	assert_eq(caltrop.behavior, M2Catalog.HAZARD)
	assert_eq(caltrop.cost, 75)
	assert_eq(caltrop.max_hp, 60)
	assert_eq(caltrop.damage, 8)
	assert_eq(caltrop.attack_interval_ticks, 30)
	assert_eq(caltrop.chill_ticks, 45)
	assert_false(caltrop.ignores_armor)

	var heartroot: FloraDef = flora[&"heartroot"] as FloraDef
	assert_eq(heartroot.behavior, M2Catalog.BEAM)
	assert_eq(heartroot.cost, 300)
	assert_eq(heartroot.recharge_ticks, 1200)
	assert_eq(heartroot.max_hp, 160)
	assert_eq(heartroot.beam_damage, 120)
	assert_eq(heartroot.charge_ticks, 420)
	assert_eq(heartroot.dusk_charge_ticks, 300)
	assert_true(heartroot.ignores_armor)

	# Flyer answers: only Twinbell (direct shots opt in with hits_air) and
	# Heartroot (piercing beam) can hit Gloam Moths. Every other flora is
	# ground-only. The cards show the gold wing mark exactly for these two.
	var flyer_capable: Array = []
	for kind in expected_flora:
		if (flora[kind] as FloraDef).hits_flyers():
			flyer_capable.append(String(kind))
	flyer_capable.sort()
	assert_eq(flyer_capable, ["heartroot", "twinbell"] as Array, "the two flora that can hit flyers")
	assert_true(twinbell.hits_air)
	assert_false((flora[&"lanternbud"] as FloraDef).hits_flyers())
	assert_false((flora[&"thistle_slinger"] as FloraDef).hits_flyers(), "Thistle Slinger is ground-only")
	assert_false((flora[&"bramble_bulwark"] as FloraDef).hits_flyers())
	assert_false((flora[&"cinderbloom"] as FloraDef).hits_flyers(), "lobbed shots never hit flyers")
	assert_false((flora[&"frostfern"] as FloraDef).hits_flyers())
	assert_false((flora[&"caltrop_creeper"] as FloraDef).hits_flyers())

	# Enemies: M1's 3 plus Gloam Moth, Burrower, Bloater and the Rootbound Stag.
	var enemies: Dictionary = M2Catalog.enemy_defs()
	var expected_enemies: Array = _sorted_names(M1_ENEMIES + M2_NEW_ENEMIES)
	assert_eq(_sorted_keys(enemies), expected_enemies)
	for kind in expected_enemies:
		var edef: EnemyDef = enemies[kind] as EnemyDef
		assert_true(edef != null, "enemy def exists: %s" % kind)
		assert_eq(edef.id, kind)
		assert_true(edef.display_name != "")
		assert_true(edef.max_hp > 0)
		assert_true(edef.speed > 0)
		assert_true(edef.damage > 0)
		assert_true(edef.attack_interval_ticks > 0)

	var moth: EnemyDef = enemies[&"gloam_moth"] as EnemyDef
	assert_eq(moth.behavior, &"flyer")
	assert_true(moth.flying)
	assert_eq(moth.max_hp, 50)
	assert_eq(moth.speed, 5)
	assert_eq(moth.damage, 5)
	assert_eq(moth.attack_interval_ticks, 24)

	var burrower: EnemyDef = enemies[&"burrower"] as EnemyDef
	assert_eq(burrower.behavior, &"burrower")
	assert_false(burrower.flying)
	assert_eq(burrower.max_hp, 140)
	assert_eq(burrower.speed, 3)
	assert_eq(burrower.damage, 8)
	assert_eq(burrower.attack_interval_ticks, 30)

	var bloater: EnemyDef = enemies[&"bloater"] as EnemyDef
	assert_eq(bloater.behavior, &"bloater")
	assert_eq(bloater.max_hp, 130)
	assert_eq(bloater.speed, 2)
	assert_eq(bloater.damage, 6)
	assert_eq(bloater.attack_interval_ticks, 40)
	assert_eq(bloater.split_kind, &"gloamling")
	assert_eq(bloater.split_count, 2)
	assert_eq(bloater.split_delay_ticks, 30)
	assert_eq(bloater.quick_kill_ticks, 60)
	assert_true(enemies.has(bloater.split_kind), "the split child kind is a real enemy")

	# Spitter class (PLAN.md §2.6): the Sporecap is a slow mushroom that stops
	# out of melee reach and spits at the front-most flora in its lane. Tough
	# by HP but unarmored; it joins 1-4, 1-5 and 1-6 from their fifth wave on.
	var sporecap: EnemyDef = enemies[&"sporecap"] as EnemyDef
	assert_eq(sporecap.behavior, &"spitter")
	assert_false(sporecap.flying)
	assert_eq(sporecap.max_hp, 200)
	assert_eq(sporecap.speed, 3)
	assert_eq(sporecap.damage, 16)
	assert_eq(sporecap.attack_interval_ticks, 60)
	assert_eq(sporecap.armor, 0)
	assert_eq(sporecap.attack_range, 2200)
	assert_eq(sporecap.toughness_class(), &"tough")
	assert_eq(sporecap.damage_class(), &"spit")
	assert_eq(sporecap.movement_type(), &"ground")
	assert_eq(sporecap.threat_badges(), ["Ground", "Spitter"] as Array[String])
	assert_true(sporecap.default_answer_cue().contains("out-range"), "the cue names the out-range answer")
	assert_true(ArtLibrary.has_enemy_art(&"sporecap"), "Sporecap has hand-illustrated art")
	# Only the Sporecap spits: every other enemy is melee (or never attacks).
	for kind in expected_enemies:
		var klass: EnemyDef = enemies[kind] as EnemyDef
		if kind != &"sporecap":
			assert_true(klass.damage_class() != &"spit", "%s is not a Spitter" % String(kind))
			assert_true(klass.attack_range == 0, "%s fights at melee range" % String(kind))

	var stag: EnemyDef = enemies[&"rootbound_stag"] as EnemyDef
	assert_eq(stag.behavior, &"charger")
	assert_eq(stag.max_hp, 900)
	assert_eq(stag.speed, 1)
	assert_eq(stag.damage, 30)
	assert_eq(stag.attack_interval_ticks, 45)
	assert_eq(stag.armor, 8)
	assert_eq(stag.charge_damage, 500)
	assert_eq(stag.charge_speed, 12)
	assert_eq(stag.charge_speed_p2, 14)
	assert_eq(stag.telegraph_ticks, 90)
	assert_eq(stag.telegraph_ticks_p2, 60)
	assert_eq(stag.charge_cooldown_ticks, 420)
	assert_eq(stag.charge_cooldown_ticks_p2, 360)
	assert_eq(stag.first_charge_ticks, 300)
	assert_eq(stag.stagger_ticks, 150)
	assert_eq(stag.summon_interval_ticks, 480)
	assert_eq(stag.summon_kind, &"skitter")
	assert_eq(stag.summon_count, 2)
	assert_true(enemies.has(stag.summon_kind), "the summon kind is a real enemy")

	# Fortified class (PLAN.md §2.6): Cairnback is a slow stone-plated walker
	# that joins the evening gardens (1-5, 1-6). Thistles and Twinbells barely
	# dent it; Cinderbloom, Heartroot and Dawnlance ignore its armor.
	var cairnback: EnemyDef = enemies[&"cairnback"] as EnemyDef
	assert_eq(cairnback.behavior, &"walker")
	assert_false(cairnback.flying)
	assert_eq(cairnback.max_hp, 360)
	assert_eq(cairnback.speed, 2)
	assert_eq(cairnback.damage, 12)
	assert_eq(cairnback.attack_interval_ticks, 40)
	assert_eq(cairnback.armor, 7)
	assert_eq(cairnback.toughness_class(), &"fortified")
	assert_eq(cairnback.damage_class(), &"bite")
	assert_eq(cairnback.movement_type(), &"ground")
	assert_eq(cairnback.threat_badges(), ["Ground", "Fortified"] as Array[String])
	assert_true(cairnback.default_answer_cue().contains("armor"), "the cue names the armor answer")
	assert_true(ArtLibrary.has_enemy_art(&"cairnback"), "Cairnback has hand-illustrated art")
	# Armor really matters: a 20-damage Thistle hit loses 7 to armor, while a
	# Cinderbloom pod (ignores_armor) lands in full.
	assert_true(20 - cairnback.armor < 20)
	assert_true((flora[&"cinderbloom"] as FloraDef).ignores_armor)
	assert_true((flora[&"heartroot"] as FloraDef).ignores_armor)

	# Every enemy ships its own answer cue for the briefing's enemy preview.
	for kind in expected_enemies:
		var cue_def: EnemyDef = enemies[kind] as EnemyDef
		assert_true(cue_def.answer_cue != "", "answer cue for %s" % String(kind))
		assert_eq(cue_def.default_answer_cue(), cue_def.answer_cue)

	# Heartwood abilities.
	var abilities: Dictionary = M2Catalog.abilities()
	assert_eq(_sorted_keys(abilities), ["dawnlance", "raincall"] as Array)
	var dawnlance: Dictionary = abilities["dawnlance"] as Dictionary
	assert_eq(int(dawnlance["cooldown_ticks"]), 2700)
	assert_eq(int(dawnlance["damage"]), 150)
	assert_true(bool(dawnlance["ignores_armor"]))
	assert_true(str(dawnlance["display_name"]) != "")
	assert_true(str(dawnlance["description"]) != "")
	var raincall: Dictionary = abilities["raincall"] as Dictionary
	assert_eq(int(raincall["cooldown_ticks"]), 3600)
	assert_eq(int(raincall["heal_percent"]), 35)
	assert_eq(int(raincall["chill_ticks"]), 240)
	assert_true(str(raincall["display_name"]) != "")
	assert_true(str(raincall["description"]) != "")


# ---------------------------------------------------------------------------
# Levels
# ---------------------------------------------------------------------------

func test_m2_levels_are_well_formed() -> void:
	assert_eq(M2Catalog.level_ids(), [
		&"hearthgarden_1_1", &"hearthgarden_1_2", &"hearthgarden_1_3",
		&"hearthgarden_1_4", &"hearthgarden_1_5", &"hearthgarden_1_6",
	] as Array[StringName])
	assert_eq(_sorted_keys(M2Catalog.levels()).size(), 6)
	assert_eq(M2Catalog.level(&"no_such_level"), {}, "unknown levels return an empty config")

	# Every garden's card bar is six slots (PLAN.md §2.10). The selection pool
	# grows from exactly six on 1-1 to seven on 1-2 and the full eight from
	# 1-3 on, so later gardens make the player choose what to leave at home.
	var expected_loadout_sizes: Dictionary = {
		&"hearthgarden_1_1": 6, &"hearthgarden_1_2": 6, &"hearthgarden_1_3": 6,
		&"hearthgarden_1_4": 6, &"hearthgarden_1_5": 6, &"hearthgarden_1_6": 6,
	}
	var expected_pool_sizes: Dictionary = {
		&"hearthgarden_1_1": 6, &"hearthgarden_1_2": 7, &"hearthgarden_1_3": 8,
		&"hearthgarden_1_4": 8, &"hearthgarden_1_5": 8, &"hearthgarden_1_6": 8,
	}
	var expected_defaults: Dictionary = {
		&"hearthgarden_1_1": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"twinbell"],
		&"hearthgarden_1_2": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"twinbell"],
		&"hearthgarden_1_3": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"heartroot"],
		&"hearthgarden_1_4": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"heartroot"],
		&"hearthgarden_1_5": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"heartroot"],
		&"hearthgarden_1_6": [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"heartroot"],
	}
	# Logical time-of-day ladder (PLAN.md §2.9): morning -> high noon ->
	# afternoon -> golden hour -> evening -> midnight, one direction only.
	var expected_times: Dictionary = {
		&"hearthgarden_1_1": "Morning", &"hearthgarden_1_2": "High Noon",
		&"hearthgarden_1_3": "Afternoon", &"hearthgarden_1_4": "Golden Hour",
		&"hearthgarden_1_5": "Evening", &"hearthgarden_1_6": "Midnight",
	}
	var time_ladder: Array[String] = []
	var expected_abilities: Dictionary = {
		&"hearthgarden_1_1": ["dawnlance"],
		&"hearthgarden_1_2": ["dawnlance", "raincall"],
		&"hearthgarden_1_3": ["dawnlance", "raincall"],
		&"hearthgarden_1_4": ["dawnlance", "raincall"],
		&"hearthgarden_1_5": ["dawnlance", "raincall"],
		&"hearthgarden_1_6": ["dawnlance", "raincall"],
	}
	var expected_indices: Dictionary = {
		&"hearthgarden_1_1": "1-1", &"hearthgarden_1_2": "1-2", &"hearthgarden_1_3": "1-3",
		&"hearthgarden_1_4": "1-4", &"hearthgarden_1_5": "1-5", &"hearthgarden_1_6": "1-6",
	}
	var expected_min_waves: Dictionary = {
		&"hearthgarden_1_1": 7, &"hearthgarden_1_2": 7, &"hearthgarden_1_3": 8,
		&"hearthgarden_1_4": 8, &"hearthgarden_1_5": 8, &"hearthgarden_1_6": 8,
	}
	var expected_themes: Dictionary = {
		&"hearthgarden_1_1": "meadow_morning",
		&"hearthgarden_1_2": "terrace_noon",
		&"hearthgarden_1_3": "grove_afternoon",
		&"hearthgarden_1_4": "pond_golden",
		&"hearthgarden_1_5": "orchard_evening",
		&"hearthgarden_1_6": "heartwood_night",
	}
	var all_kinds_by_level: Dictionary = {
		&"hearthgarden_1_1": [&"gloamling", &"skitter", &"barkback", &"gloam_moth"],
		&"hearthgarden_1_2": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater"],
		&"hearthgarden_1_3": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"rootbound_stag"],
		&"hearthgarden_1_4": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap"],
		&"hearthgarden_1_5": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback"],
		&"hearthgarden_1_6": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback", &"rootbound_stag"],
	}

	var seen_themes: Dictionary = {}
	for level_id in M2Catalog.level_ids():
		var cfg: Dictionary = M2Catalog.level(level_id)
		var label: String = String(level_id)
		assert_eq(cfg["id"], level_id)
		assert_eq(cfg["index"], expected_indices[level_id])
		assert_true(str(cfg["short_name"]) != "", "%s short name" % label)
		assert_true(str(cfg["name"]).begins_with("Hearthgarden " + String(expected_indices[level_id])), "%s title" % label)
		assert_eq(cfg["biome"], "Hearthgarden")
		assert_eq(str(cfg.get("theme", "")), String(expected_themes[level_id]), "%s visual theme" % label)
		assert_true(BattleView.THEMES.has(String(expected_themes[level_id])), "%s theme exists in BattleView.THEMES" % label)
		assert_false(seen_themes.has(expected_themes[level_id]), "%s theme is unique to this garden" % label)
		seen_themes[expected_themes[level_id]] = true
		assert_eq(str(cfg.get("time_label", "")), String(expected_times[level_id]), "%s time-of-day label" % label)
		time_ladder.append(str(cfg.get("time_label", "")))
		assert_true(M2Catalog.LEVEL_ACCENTS.has(level_id), "%s has a level-select accent" % label)
		assert_true(str(cfg["blurb"]) != "", "%s blurb" % label)
		assert_true(int(cfg["starting_lumen"]) > 0)

		# Loadout (six slots) and the briefing's selection pool.
		var loadout: Array = cfg["loadout"] as Array
		var pool: Array = cfg["card_pool"] as Array
		var flora_defs: Dictionary = cfg["flora_defs"] as Dictionary
		assert_eq(loadout.size(), int(expected_loadout_sizes[level_id]), "%s loadout size" % label)
		assert_eq(loadout.size(), M2Catalog.LOADOUT_SLOTS, "%s loadout fills all six slots" % label)
		assert_eq(pool.size(), int(expected_pool_sizes[level_id]), "%s card pool size" % label)
		assert_true(pool.size() >= M2Catalog.LOADOUT_SLOTS, "%s pool offers at least six flora" % label)
		var pool_seen: Dictionary = {}
		for kind in pool:
			assert_true(flora_defs.has(kind), "%s pool card %s has a def" % [label, String(kind)])
			assert_false(pool_seen.has(kind), "%s pool lists %s once" % [label, String(kind)])
			pool_seen[kind] = true
		for kind in loadout:
			assert_true(flora_defs.has(kind), "%s loadout card %s has a def" % [label, String(kind)])
			assert_true(pool.has(kind), "%s loadout card %s is in the pool" % [label, String(kind)])
		assert_eq(loadout[0], &"lanternbud", "%s always opens with Lanternbud" % label)
		assert_eq(loadout, expected_defaults[level_id] as Array, "%s recommended six" % label)
		assert_eq(M2Catalog.loadout_rejection(level_id, loadout), &"", "%s recommended loadout is valid" % label)
		assert_eq(M2Catalog.level_pool(level_id), pool as Array, "%s level_pool matches card_pool" % label)
		assert_eq(M2Catalog.default_loadout(level_id), loadout as Array, "%s default_loadout matches loadout" % label)

		# Abilities.
		var ability_cfg: Dictionary = cfg["abilities"] as Dictionary
		assert_eq(_sorted_keys(ability_cfg), _sorted_names(expected_abilities[level_id] as Array), "%s abilities" % label)

		# Terrain: 5 rows x 9 columns of known codes.
		var rows: Array = cfg["terrain_rows"] as Array
		assert_eq(rows.size(), SimConstants.GRID_LANES, "%s terrain rows" % label)
		var seen_codes: Dictionary = {}
		for row in rows:
			assert_eq(String(row).length(), SimConstants.GRID_COLUMNS, "%s terrain row width" % label)
			for code in String(row):
				assert_true(KNOWN_TERRAIN.contains(code), "%s terrain code '%s'" % [label, code])
				seen_codes[code] = true
		for code in ["H", "P", "S", "D"]:
			assert_true(seen_codes.has(code), "%s uses terrain '%s'" % [label, code])

		# Dusk cycle.
		var dusk_tick: int = int(cfg["dusk_tick"])
		var deep_night_tick: int = int(cfg["deep_night_tick"])
		assert_true(dusk_tick > 0, "%s has a Dusk cycle" % label)
		assert_true(deep_night_tick > dusk_tick, "%s Deep Night follows Dusk" % label)

		# Waves.
		var waves: Array = cfg["waves"] as Array
		assert_true(waves.size() >= int(expected_min_waves[level_id]), "%s wave count" % label)
		var enemy_defs: Dictionary = cfg["enemy_defs"] as Dictionary
		var previous_start: int = -1
		var kinds_used: Dictionary = {}
		var total_spawns: int = 0
		for wave in waves:
			var start_tick: int = int(wave["start_tick"])
			assert_true(start_tick > previous_start, "%s wave start ticks strictly increase" % label)
			previous_start = start_tick
			var spawns: Array = wave["spawns"] as Array
			assert_true(spawns.size() > 0, "%s wave has spawns" % label)
			for spawn in spawns:
				assert_true(int(spawn["delay"]) >= 0, "%s spawn delay" % label)
				var lane: int = int(spawn["lane"])
				assert_true(lane >= 0 and lane < SimConstants.GRID_LANES, "%s spawn lane %d" % [label, lane])
				var kind: StringName = StringName(str(spawn["kind"]))
				assert_true(enemy_defs.has(kind), "%s spawn kind %s has a def" % [label, String(kind)])
				kinds_used[kind] = true
				total_spawns += 1
		assert_eq(_sorted_names(kinds_used.keys()), _sorted_names(all_kinds_by_level[level_id] as Array), "%s enemy roster over all waves" % label)
		var final_wave: Dictionary = waves[waves.size() - 1] as Dictionary
		assert_true(int(final_wave["start_tick"]) >= deep_night_tick, "%s final wave begins at or after Deep Night" % label)
		assert_eq(int(waves[0]["start_tick"]), 2400, "%s first wave arrives at 40 s (breathing room to open)" % label)
		assert_true((waves[0]["spawns"] as Array).size() <= 4, "%s first wave is a gentle opener" % label)
		assert_true(total_spawns >= 60, "%s total spawns %d" % [label, total_spawns])

	# The six gardens follow the day -> night ladder in order (PLAN.md §2.9).
	assert_eq(time_ladder, ["Morning", "High Noon", "Afternoon", "Golden Hour", "Evening", "Midnight"], "time-of-day ladder runs day -> dusk -> night")
	assert_eq(M2Catalog.level_pool(&"no_such_level"), [] as Array[StringName], "unknown level has no pool")
	assert_eq(M2Catalog.default_loadout(&"no_such_level"), [] as Array[StringName], "unknown level has no default loadout")

	# Level 1-3's and 1-6's final waves open with the mini-boss in the middle lane.
	for boss_level in [M2Catalog.LEVEL_1_3, M2Catalog.LEVEL_1_6]:
		var final_wave_cfg: Dictionary = (M2Catalog.level(boss_level)["waves"] as Array)[7] as Dictionary
		var boss_spawn: Dictionary = (final_wave_cfg["spawns"] as Array)[0] as Dictionary
		assert_eq(boss_spawn["kind"], &"rootbound_stag", "%s: the Stag opens the final wave" % String(boss_level))
		assert_eq(int(boss_spawn["lane"]), 2, "%s: the Stag takes the middle lane" % String(boss_level))
		assert_eq(int(boss_spawn["delay"]), 0, "%s: the Stag leads at t=0" % String(boss_level))

	# A level config can be handed straight to BattleSim.
	var sim := BattleSim.new(7, M2Catalog.level(M2Catalog.LEVEL_1_2))
	assert_eq(sim.grid.get_terrain(0, 1), SimGrid.Terrain.HIGH_GROUND)
	assert_eq(sim.grid.get_terrain(0, 7), SimGrid.Terrain.POND)
	assert_eq(sim.grid.get_terrain(1, 5), SimGrid.Terrain.POND)
	assert_eq(sim.grid.get_terrain(2, 2), SimGrid.Terrain.STONE)
	assert_eq(sim.grid.get_terrain(3, 0), SimGrid.Terrain.SHADE)
	assert_eq(sim.grid.get_terrain(3, 3), SimGrid.Terrain.HIGH_GROUND)
	assert_eq(sim.grid.get_terrain(4, 8), SimGrid.Terrain.POND)
	assert_true(sim.has_ability(&"dawnlance"))
	assert_true(sim.has_ability(&"raincall"))
	assert_eq(sim.loadout.size(), 6, "the battle bar is the recommended six")
	assert_eq(sim.loadout, M2Catalog.daylight_loadout(), "1-2 starts with its recommended six")
	assert_eq(sim.waves.size(), 7)
	assert_eq(sim.get_dusk_phase(), SimConstants.DUSK_GOLDEN_HOUR)
	sim.tick()
	assert_eq(sim.current_tick, 1)
	assert_eq(sim.get_plant_rejection(&"heartroot", 0, 0), &"not_in_loadout", "1-2 does not offer Heartroot")
	assert_eq(sim.get_plant_rejection(&"frostfern", 0, 7), &"not_plantable", "pond plots refuse planting")
	assert_eq(sim.get_plant_rejection(&"frostfern", 2, 2), &"not_plantable", "stone plots refuse planting")


# ---------------------------------------------------------------------------
# Full playthroughs
# ---------------------------------------------------------------------------

func _play(level_id: StringName) -> Dictionary:
	var seed_value: int = int(SEEDS[level_id])
	var sim := BattleSim.new(seed_value, M2Catalog.level(level_id))
	var counts: Dictionary = {}
	var dusk_phases: Array = []
	var boss_died: bool = false
	var boss_death_tick: int = -1
	var weak_point_hits: int = 0
	var lost_reasons: Array = []
	var kills_by_kind: Dictionary = {}
	while not sim.is_finished() and sim.current_tick < SliceBot.MAX_TICKS:
		SliceBot.step(sim, level_id)
		sim.tick()
		for event in sim.drain_events():
			if event.type == BattleSim.EVENT_ENEMY_HIT and bool(event.data.get("weak_point", false)):
				weak_point_hits += 1
				continue
			counts[event.type] = int(counts.get(event.type, 0)) + 1
			match event.type:
				BattleSim.EVENT_DUSK_CHANGED:
					dusk_phases.append(event.data["name"])
				BattleSim.EVENT_ENEMY_DIED:
					var killed_kind: StringName = StringName(str(event.data["kind"]))
					kills_by_kind[killed_kind] = int(kills_by_kind.get(killed_kind, 0)) + 1
					if killed_kind == &"rootbound_stag":
						boss_died = true
						boss_death_tick = event.tick
				BattleSim.EVENT_FLORA_DIED:
					lost_reasons.append(event.data["reason"])
	return {
		"sim": sim,
		"counts": counts,
		"dusk_phases": dusk_phases,
		"boss_died": boss_died,
		"boss_death_tick": boss_death_tick,
		"weak_point_hits": weak_point_hits,
		"lost_reasons": lost_reasons,
		"kills_by_kind": kills_by_kind,
	}


func test_slice_levels_are_winnable_by_the_slice_bot() -> void:
	# Expected outcomes pinned for these seeds with each garden's recommended
	# six-card loadout: the balance baseline of the vertical slice (see
	# docs/RULES_SPEC.md v3 content tables). The loadout is part of the state
	# hash, so these hashes changed when the card bar moved to 6 slots, when
	# the Fortified Cairnback joined the evening gardens, and when the
	# Spitter-class Sporecap joined 1-4, 1-5 and 1-6 (1-1 ... 1-3 are unchanged).
	var expected: Dictionary = {
		&"hearthgarden_1_1": {"tick": 21128, "kills": 65, "lost": 0, "hash": "16630b2e6028e452", "split": 0, "abilities": 0},
		&"hearthgarden_1_2": {"tick": 22335, "kills": 84, "lost": 0, "hash": "edc929020c5230fa", "split": 6, "abilities": 6},
		&"hearthgarden_1_3": {"tick": 25628, "kills": 104, "lost": 1, "hash": "af97749ecc55b32a", "split": 7, "abilities": 3},
		&"hearthgarden_1_4": {"tick": 25020, "kills": 134, "lost": 0, "hash": "4ee44542c00ce362", "split": 9, "abilities": 5},
		&"hearthgarden_1_5": {"tick": 26100, "kills": 147, "lost": 2, "hash": "0f6579f2eb23b0e6", "split": 9, "abilities": 6},
		&"hearthgarden_1_6": {"tick": 26619, "kills": 146, "lost": 1, "hash": "98a7e57164fafcd3", "split": 11, "abilities": 6},
	}
	for level_id in M2Catalog.level_ids():
		var result: Dictionary = _play(level_id)
		var battle: BattleSim = result["sim"] as BattleSim
		var counts: Dictionary = result["counts"] as Dictionary
		var want: Dictionary = expected[level_id] as Dictionary
		var label: String = String(level_id)

		assert_true(battle.is_won, "%s: the SliceBot wins" % label)
		assert_false(battle.is_lost, "%s: no lane was breached" % label)
		assert_eq(battle.won_tick, int(want["tick"]), "%s: winning tick" % label)
		assert_true(battle.won_tick >= 14400 and battle.won_tick <= SliceBot.MAX_TICKS, "%s: 4-8 minute target" % label)
		assert_eq(battle.enemies_killed, int(want["kills"]), "%s: kills" % label)
		assert_eq(battle.enemies_removed, battle.enemies_killed, "%s: every enemy died (no removals)" % label)
		assert_eq(battle.flora_lost_count, int(want["lost"]), "%s: flora lost" % label)
		assert_eq(battle.get_state_hash(), String(want["hash"]), "%s: final state hash" % label)

		var armed: int = 0
		for stone in battle.wardstones:
			if stone.armed:
				armed += 1
		assert_eq(armed, 5, "%s: all five Wardstones remain armed" % label)
		assert_eq(battle.wardstones_triggered_count, 0, "%s: no Wardstone was spent" % label)

		assert_eq(result["dusk_phases"], ["dusk", "deep_night"], "%s: Dusk then Deep Night" % label)
		assert_eq(int(counts.get(BattleSim.EVENT_BATTLE_WON, 0)), 1)
		assert_eq(int(counts.get(BattleSim.EVENT_WAVE_STARTED, 0)), battle.waves.size(), "%s: every wave started" % label)
		assert_eq(int(counts.get(BattleSim.EVENT_WAVE_CLEARED, 0)), battle.waves.size(), "%s: every wave cleared" % label)
		assert_eq(int(counts.get(BattleSim.EVENT_ENEMY_SPAWNED, 0)), int(want["kills"]), "%s: spawned == killed (no splits pending at the end)" % label)
		assert_eq(int(counts.get(BattleSim.EVENT_ABILITY_USED, 0)), int(want["abilities"]), "%s: Heartwood casts" % label)
		assert_eq(int(counts.get(BattleSim.EVENT_ENEMY_SPLIT, 0)), int(want["split"]), "%s: Bloater splits" % label)

		var kills_by_kind: Dictionary = result["kills_by_kind"] as Dictionary
		match level_id:
			&"hearthgarden_1_1":
				assert_true(counts.has(BattleSim.EVENT_FLORA_PULSED), "Frostfern pulses")
				assert_false(counts.has(BattleSim.EVENT_BEAM_FIRED), "no Heartroot in 1-1")
				assert_false(counts.has(BattleSim.EVENT_BOSS_TELEGRAPH), "no mini-boss in 1-1")
				assert_false(counts.has(BattleSim.EVENT_ENEMY_SPLIT), "no Bloaters in 1-1")
				assert_true(int(counts.get(BattleSim.EVENT_PROJECTILE_FIRED, 0)) > 0, "shooters fire")
				assert_false(kills_by_kind.has(&"cairnback"), "no Cairnback in the morning garden")
				assert_false(counts.has(BattleSim.EVENT_ENEMY_SPAT), "no Spitters in the morning garden")
				assert_false(kills_by_kind.has(&"sporecap"), "no Sporecap in the morning garden")
			&"hearthgarden_1_2":
				assert_true(counts.has(BattleSim.EVENT_FLORA_PULSED), "Frostfern pulses")
				assert_false(counts.has(BattleSim.EVENT_BEAM_FIRED), "no Heartroot in the 1-2 loadout")
				assert_false(counts.has(BattleSim.EVENT_BOSS_TELEGRAPH), "no mini-boss in 1-2")
				assert_true(int(counts.get(BattleSim.EVENT_ENEMY_SPLIT, 0)) > 0, "Bloaters split")
				assert_false(kills_by_kind.has(&"cairnback"), "no Cairnback at high noon")
				assert_false(counts.has(BattleSim.EVENT_ENEMY_SPAT), "no Spitters at high noon")
			&"hearthgarden_1_3", &"hearthgarden_1_6":
				assert_true(int(counts.get(BattleSim.EVENT_BEAM_FIRED, 0)) > 0, "Heartroot beams")
				assert_true(int(counts.get(BattleSim.EVENT_FLORA_HEALED, 0)) > 0, "Raincall heals")
				assert_true(result["boss_died"] as bool, "the Rootbound Stag dies")
				assert_true(int(result["boss_death_tick"]) > int(battle.waves[7]["start_tick"]), "the mini-boss falls in the final wave")
				assert_true(int(counts.get(BattleSim.EVENT_BOSS_TELEGRAPH, 0)) >= 1)
				assert_true(int(counts.get(BattleSim.EVENT_BOSS_CHARGE_STARTED, 0)) >= 1)
				assert_true(int(counts.get(BattleSim.EVENT_BOSS_IMPACT, 0)) >= 1)
				assert_true(int(counts.get(BattleSim.EVENT_BOSS_STAGGERED, 0)) >= 1)
				assert_eq(int(counts.get(BattleSim.EVENT_BOSS_PHASE_CHANGED, 0)), 1, "phase 2 triggers exactly once")
				assert_true(int(result["weak_point_hits"]) >= 1, "the Stag is punished while staggered")
				assert_true((result["lost_reasons"] as Array).has("stampede"), "the charge stamps out a wall")
				if level_id == &"hearthgarden_1_6":
					assert_true(int(kills_by_kind.get(&"cairnback", 0)) > 0, "Fortified Cairnbacks fall to Heartroot at midnight")
					assert_true(int(counts.get(BattleSim.EVENT_ENEMY_SPAT, 0)) > 0, "Sporecaps spit even in the Stag's final wave")
					assert_true(int(kills_by_kind.get(&"sporecap", 0)) > 0, "Sporecaps fall at midnight")
				else:
					assert_false(kills_by_kind.has(&"cairnback"), "no Cairnback in the afternoon grove")
					assert_false(counts.has(BattleSim.EVENT_ENEMY_SPAT), "no Spitters in the afternoon grove")
					assert_false(kills_by_kind.has(&"sporecap"), "no Sporecap in the afternoon grove")
			&"hearthgarden_1_4":
				assert_true(int(counts.get(BattleSim.EVENT_BEAM_FIRED, 0)) > 0, "Heartroot beams")
				assert_false(counts.has(BattleSim.EVENT_BOSS_TELEGRAPH), "no mini-boss in %s" % label)
				assert_true(int(counts.get(BattleSim.EVENT_ENEMY_SPLIT, 0)) > 0, "Bloaters split")
				# The recommended six for the full-roster gardens swaps Frostfern
				# for Heartroot, so the pulse is left at home unless the player
				# picks Frostfern into a slot on the briefing.
				assert_false(counts.has(BattleSim.EVENT_FLORA_PULSED), "the recommended six leaves Frostfern at home")
				assert_false(kills_by_kind.has(&"cairnback"), "Cairnback arrives in the evening garden")
				# First Sporecaps: every one is shot down, and the front walls soak
				# the globs that land before they fall.
				assert_true(int(counts.get(BattleSim.EVENT_ENEMY_SPAT, 0)) > 0, "Sporecaps spit in 1-4")
				assert_eq(int(kills_by_kind.get(&"sporecap", 0)), 19, "all 19 Sporecaps fall in 1-4")
				assert_false((result["lost_reasons"] as Array).has("spat"), "walls soak the globs in 1-4")
			&"hearthgarden_1_5":
				assert_true(int(counts.get(BattleSim.EVENT_BEAM_FIRED, 0)) > 0, "Heartroot beams")
				assert_false(counts.has(BattleSim.EVENT_BOSS_TELEGRAPH), "no mini-boss in %s" % label)
				assert_true(int(counts.get(BattleSim.EVENT_ENEMY_SPLIT, 0)) > 0, "Bloaters split")
				assert_false(counts.has(BattleSim.EVENT_FLORA_PULSED), "the recommended six leaves Frostfern at home")
				assert_true(int(kills_by_kind.get(&"cairnback", 0)) > 0, "Fortified Cairnbacks show up and fall in 1-5")
				# The Sporecap's globs are a real threat: the bot loses two flora
				# to "spat" deaths in 1-5 and still keeps every Wardstone armed.
				assert_eq(int(kills_by_kind.get(&"sporecap", 0)), 20, "all 20 Sporecaps fall in 1-5")
				assert_true((result["lost_reasons"] as Array).has("spat"), "unwalled flora get slimed in 1-5")


func test_slice_levels_are_deterministic_and_seed_sensitive() -> void:
	# Two sims, same seed, same bot: identical hashes at checkpoints and an
	# identical command log at the end.
	var level_id: StringName = M2Catalog.LEVEL_1_1
	var first := BattleSim.new(1101, M2Catalog.level(level_id))
	var second := BattleSim.new(1101, M2Catalog.level(level_id))
	for checkpoint in 12:  # every 500 ticks up to 6000
		for _i in 500:
			SliceBot.step(first, level_id)
			first.tick()
			SliceBot.step(second, level_id)
			second.tick()
		assert_eq(first.get_state_hash(), second.get_state_hash(), "hash at tick %d" % first.current_tick)
		assert_eq(first.get_command_log().size(), second.get_command_log().size())
	first.drain_events()
	second.drain_events()
	assert_eq(first.get_command_log(), second.get_command_log(), "identical command logs")
	assert_true(first.get_command_log().size() > 0)

	# A different seed drives the sky Lumen RNG differently, so the states diverge.
	var other := BattleSim.new(9999, M2Catalog.level(level_id))
	for _i in 6000:
		SliceBot.step(other, level_id)
		other.tick()
	assert_true(other.get_state_hash() != first.get_state_hash(), "different seed, different state")
