extends "res://tests/framework/test_case.gd"
## Round-4 slice pass: the 6-slot loadout rules (PLAN.md §2.10), the enemy
## preview generated from wave data, the Gloam toughness/damage taxonomy
## (§2.6), the day -> night ladder (§2.9), the BattleLaunch hand-off and the
## briefing scene's wiring.

const SIX: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"twinbell",
]
const CORE_SIX: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"heartroot",
]
const DAYLIGHT_PLUS_CALTROP: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"caltrop_creeper",
]


func _empty_string_names() -> Array[StringName]:
	return [] as Array[StringName]


func _sorted_names(names: Array[StringName]) -> Array:
	var copy: Array = []
	for kind in names:
		copy.append(kind)
	copy.sort()
	return copy


func test_loadout_slots_and_pools() -> void:
	assert_eq(M2Catalog.LOADOUT_SLOTS, 6, "the battle bar holds six card slots")
	assert_eq(M2Catalog.daylight_loadout(), SIX)
	assert_eq(M2Catalog.core_loadout(), CORE_SIX)
	assert_eq(M2Catalog.full_loadout().size(), 8)

	for level_id in M2Catalog.level_ids():
		var label: String = String(level_id)
		var pool: Array[StringName] = M2Catalog.level_pool(level_id)
		var recommended: Array[StringName] = M2Catalog.default_loadout(level_id)
		assert_ge(float(pool.size()), float(M2Catalog.LOADOUT_SLOTS), "%s offers at least six flora" % label)
		assert_eq(recommended.size(), M2Catalog.LOADOUT_SLOTS, "%s recommended six" % label)
		assert_eq(M2Catalog.loadout_rejection(level_id, recommended), &"", "%s recommended six is a valid choice" % label)
		assert_eq(M2Catalog.resolve_loadout(level_id), recommended, "%s: no choice -> recommended six" % label)
		for kind in recommended:
			assert_true(pool.has(kind), "%s recommended card %s is unlocked" % [label, String(kind)])

	# 1-1: the pool is exactly the six slots, so the first briefing is a confirm.
	assert_eq(M2Catalog.level_pool(&"hearthgarden_1_1"), M2Catalog.daylight_loadout())
	# 1-2: Caltrop Creeper joins as the first real choice (7 for 6 slots);
	# Heartroot is still held back.
	var pool_1_2: Array[StringName] = M2Catalog.level_pool(&"hearthgarden_1_2")
	assert_eq(pool_1_2.size(), 7)
	assert_true(pool_1_2.has(&"caltrop_creeper"))
	assert_false(pool_1_2.has(&"heartroot"))
	assert_eq(M2Catalog.default_loadout(&"hearthgarden_1_2"), M2Catalog.daylight_loadout(), "recommended leaves Caltrop at home")
	# 1-3 ... 1-6: the full eight are unlocked for the six slots.
	for level_id in [M2Catalog.LEVEL_1_3, M2Catalog.LEVEL_1_4, M2Catalog.LEVEL_1_5, M2Catalog.LEVEL_1_6]:
		assert_eq(M2Catalog.level_pool(level_id), M2Catalog.full_loadout(), "%s unlocks the full roster" % String(level_id))
		assert_eq(M2Catalog.default_loadout(level_id), M2Catalog.core_loadout(), "%s recommends the core six" % String(level_id))


func test_loadout_rejection_and_resolution() -> void:
	assert_eq(M2Catalog.loadout_rejection(&"no_such_level", SIX), &"unknown_level")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", "not a list"), &"not_a_list")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", {}), &"not_a_list")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", []), &"wrong_size", "0 of 6 slots filled")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", SIX.slice(0, 5)), &"wrong_size", "5 of 6 slots filled")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", [SIX[0], SIX[1], SIX[2], SIX[3], SIX[4], SIX[4]]), &"duplicate")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_1", [SIX[0], SIX[1], SIX[2], SIX[3], SIX[4], &"heartroot"]), &"not_in_pool", "1-1 does not unlock Heartroot")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_2", DAYLIGHT_PLUS_CALTROP), &"", "1-2 allows Caltrop in Frostfern's place")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_2", [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"twinbell", &"caltrop_creeper"]), &"wrong_size", "seven cards do not fit six slots")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_2", M2Catalog.full_loadout()), &"not_in_pool", "Heartroot is checked against the pool first")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_3", [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"frostfern", &"caltrop_creeper", &"heartroot"]), &"", "1-3 allows Frostfern + Caltrop + Heartroot together")
	assert_eq(M2Catalog.loadout_rejection(&"hearthgarden_1_3", [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"twinbell", &"caltrop_creeper"]), &"")

	var custom: Array[StringName] = [&"heartroot", &"twinbell", &"cinderbloom", &"bramble_bulwark", &"thistle_slinger", &"lanternbud"]
	var resolved: Array[StringName] = M2Catalog.resolve_loadout(&"hearthgarden_1_3", custom)
	assert_eq(resolved, custom, "a valid choice is kept exactly, slot order and all")
	resolved[0] = &"lanternbud"
	assert_eq(M2Catalog.resolve_loadout(&"hearthgarden_1_3", custom), custom, "resolution returns a fresh array")
	assert_eq(M2Catalog.resolve_loadout(&"hearthgarden_1_3", []), CORE_SIX, "no choice -> recommended six")
	assert_eq(M2Catalog.resolve_loadout(&"hearthgarden_1_2", [&"lanternbud", &"lanternbud"]), M2Catalog.daylight_loadout(), "invalid choice -> recommended six")
	assert_eq(M2Catalog.resolve_loadout(&"hearthgarden_1_2", [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"heartroot"]), M2Catalog.daylight_loadout(), "Heartroot is not in 1-2's pool")
	assert_eq(M2Catalog.resolve_loadout(&"no_such_level", custom), _empty_string_names())


func test_enemy_preview_is_generated_from_wave_data() -> void:
	var defs: Dictionary = M2Catalog.enemy_defs()
	# Rows are in the catalog's roster order, so a creature keeps its place on
	# every garden's briefing; which rows appear is driven by the wave data.
	var expected_kinds: Dictionary = {
		&"hearthgarden_1_1": [&"gloamling", &"skitter", &"barkback", &"gloam_moth"],
		&"hearthgarden_1_2": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater"],
		&"hearthgarden_1_3": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"rootbound_stag"],
		&"hearthgarden_1_4": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap"],
		&"hearthgarden_1_5": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback"],
		&"hearthgarden_1_6": [&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback", &"rootbound_stag"],
	}
	for level_id in M2Catalog.level_ids():
		var label: String = String(level_id)
		var kinds: Array[StringName] = M2Catalog.enemy_kinds_for(level_id)
		assert_eq(kinds, expected_kinds[level_id] as Array, "%s preview kinds in roster order" % label)
		# Independently rebuilt from the raw wave spawn list: the preview is
		# generated from data, never a hand-maintained per-level list.
		var from_waves: Array[StringName] = []
		for wave_raw in (M2Catalog.level(level_id)["waves"] as Array):
			var wave: Dictionary = wave_raw
			for spawn_raw in (wave["spawns"] as Array):
				var spawn: Dictionary = spawn_raw
				var kind: StringName = StringName(str(spawn["kind"]))
				if not from_waves.has(kind):
					from_waves.append(kind)
		assert_eq(_sorted_names(kinds), _sorted_names(from_waves), "%s preview kinds come straight from the waves" % label)
		var roster_order: Array = M2Catalog.level(level_id)["enemy_defs"].keys()
		var last_pos: int = -1
		for kind in kinds:
			var pos: int = roster_order.find(kind)
			assert_true(pos > last_pos, "%s: %s follows the roster order" % [label, String(kind)])
			last_pos = pos

		var preview: Array[Dictionary] = M2Catalog.enemy_preview(level_id)
		assert_eq(preview.size(), kinds.size(), "%s: one preview row per kind" % label)
		for i in preview.size():
			var entry: Dictionary = preview[i]
			var def: EnemyDef = defs[kinds[i]] as EnemyDef
			assert_eq(entry["kind"], kinds[i])
			assert_eq(entry["name"], def.display_name)
			assert_eq(entry["cue"], def.answer_cue, "%s cue travels with the def" % String(kinds[i]))
			assert_true(str(entry["cue"]) != "", "%s has an answer cue" % String(kinds[i]))
			assert_eq(entry["badges"], def.threat_badges())
			assert_eq(entry["toughness"], def.toughness_class())
			assert_eq(entry["damage"], def.damage_class())
			assert_eq(entry["movement"], def.movement_type())
			assert_eq(entry["flying"], def.flying)

	assert_eq(M2Catalog.enemy_kinds_for(&"no_such_level"), _empty_string_names())
	assert_eq(M2Catalog.enemy_preview(&"no_such_level"), ([] as Array[Dictionary]))
	# Art for every previewed kind, so the briefing never falls back to greybox.
	for kind in defs.keys():
		assert_true(ArtLibrary.has_enemy_art(StringName(str(kind))), "enemy art for %s" % String(kind))


func test_gloam_taxonomy_covers_the_slice_roster() -> void:
	var defs: Dictionary = M2Catalog.enemy_defs()
	var expect: Dictionary = {
		&"gloamling": {"toughness": &"standard", "damage": &"bite", "movement": &"ground", "badges": ["Ground"]},
		&"skitter": {"toughness": &"light", "damage": &"bite", "movement": &"ground", "badges": ["Ground"]},
		&"barkback": {"toughness": &"tough", "damage": &"bite", "movement": &"ground", "badges": ["Ground", "Armored"]},
		&"gloam_moth": {"toughness": &"light", "damage": &"", "movement": &"air", "badges": ["Air"]},
		&"burrower": {"toughness": &"standard", "damage": &"bite", "movement": &"burrow", "badges": ["Ground", "Burrower"]},
		&"bloater": {"toughness": &"standard", "damage": &"bite", "movement": &"ground", "badges": ["Ground", "Splitter"]},
		&"sporecap": {"toughness": &"tough", "damage": &"spit", "movement": &"ground", "badges": ["Ground", "Spitter"]},
		&"cairnback": {"toughness": &"fortified", "damage": &"bite", "movement": &"ground", "badges": ["Ground", "Fortified"]},
		&"rootbound_stag": {"toughness": &"boss", "damage": &"siege", "movement": &"ground", "badges": ["Boss", "Ground"]},
	}
	assert_eq(expect.size(), defs.size(), "every slice enemy has a pinned taxonomy row")
	for raw_kind in expect.keys():
		var kind: StringName = StringName(str(raw_kind))
		var def: EnemyDef = defs[kind] as EnemyDef
		var want: Dictionary = expect[kind] as Dictionary
		assert_eq(def.toughness_class(), want["toughness"], "%s toughness class" % String(kind))
		assert_eq(def.damage_class(), want["damage"], "%s damage class" % String(kind))
		assert_eq(def.movement_type(), want["movement"], "%s movement type" % String(kind))
		assert_eq(def.threat_badges(), want["badges"] as Array, "%s threat badges" % String(kind))
		assert_true(def.default_answer_cue() != "", "%s answer cue" % String(kind))

	# The slice now spans all five toughness classes (PLAN.md §2.6).
	var classes: Dictionary = {}
	for raw_kind in defs.keys():
		classes[(defs[raw_kind] as EnemyDef).toughness_class()] = true
	for cls in [&"light", &"standard", &"tough", &"fortified", &"boss"]:
		assert_true(classes.has(cls), "the slice includes a %s Gloam" % String(cls))

	# Fallback cue when catalog data leaves answer_cue empty; data cue wins.
	var blank := EnemyDef.new()
	blank.max_hp = 60
	assert_true(blank.default_answer_cue() != "", "a default cue always exists")
	blank.answer_cue = "Custom cue."
	assert_eq(blank.default_answer_cue(), "Custom cue.")
	var armored := EnemyDef.new()
	armored.max_hp = 220
	armored.armor = 5
	assert_eq(armored.toughness_class(), &"tough")
	assert_eq(armored.threat_badges(), ["Ground", "Armored"] as Array[String])
	var fort := EnemyDef.new()
	fort.max_hp = 360
	fort.armor = 7
	assert_eq(fort.toughness_class(), &"fortified")
	assert_eq(fort.threat_badges(), ["Ground", "Fortified"] as Array[String])
	# The Spitter damage class travels with the behaviour, not the HP band.
	var spitter := EnemyDef.new()
	spitter.max_hp = 200
	spitter.behavior = &"spitter"
	assert_eq(spitter.toughness_class(), &"tough")
	assert_eq(spitter.damage_class(), &"spit")
	assert_eq(spitter.movement_type(), &"ground")
	assert_eq(spitter.threat_badges(), ["Ground", "Spitter"] as Array[String])
	assert_true(spitter.default_answer_cue().contains("out-range"), "fallback Spitter cue names the answer")


func test_time_of_day_ladder_runs_day_to_night() -> void:
	var labels: Array[String] = []
	var themes: Array[String] = []
	for level_id in M2Catalog.level_ids():
		var cfg: Dictionary = M2Catalog.level(level_id)
		labels.append(str(cfg["time_label"]))
		themes.append(str(cfg["theme"]))
	assert_eq(labels, ["Morning", "High Noon", "Afternoon", "Golden Hour", "Evening", "Midnight"], "logical day -> dusk -> night continuation")
	assert_eq(themes, ["meadow_morning", "terrace_noon", "grove_afternoon", "pond_golden", "orchard_evening", "heartwood_night"])
	assert_true(BattleView.THEMES.has(&"grove_afternoon"), "1-3 afternoon theme exists")
	assert_true(BattleView.THEMES.has(&"pond_golden"), "1-4 golden hour theme exists")
	assert_false(BattleView.THEMES.has(&"grove_golden"), "the out-of-order grove_golden theme is gone")
	assert_false(BattleView.THEMES.has(&"pond_afternoon"), "the out-of-order pond_afternoon theme is gone")

	# The palettes follow the labels: afternoon is cool and blue with a high
	# sun; golden hour is warmer and redder with the sun low on the horizon.
	var afternoon: Dictionary = BattleView.THEMES[&"grove_afternoon"] as Dictionary
	var golden: Dictionary = BattleView.THEMES[&"pond_golden"] as Dictionary
	assert_gt(float(afternoon["sun_x"]), 0.5)
	assert_gt(float(golden["sun_x"]), float(afternoon["sun_x"]))
	var afternoon_sky: Color = afternoon["sky_top"] as Color
	var golden_sky: Color = golden["sky_top"] as Color
	var afternoon_sun: Color = afternoon["sun"] as Color
	var golden_sun: Color = golden["sun"] as Color
	assert_lt(afternoon_sky.r, golden_sky.r, "golden-hour sky is warmer than afternoon")
	assert_gt(afternoon_sky.b, golden_sky.b, "afternoon sky is bluer than golden hour")
	assert_gt(afternoon_sun.b, golden_sun.b, "afternoon sun is paler; golden-hour sun is amber")
	for theme_id in themes:
		var theme: Dictionary = BattleView.THEMES[StringName(theme_id)] as Dictionary
		for key in ["sky_top", "sky_bottom", "sun", "grass_a", "grass_b", "stone_a", "stone_b", "pond_a", "pond_b", "shade_a", "shade_b", "high_a", "high_b", "road", "mist"]:
			assert_true(theme.has(key), "%s theme has %s" % [theme_id, key])


func test_battle_launch_carries_the_chosen_loadout() -> void:
	BattleLaunch.launch(&"hearthgarden_1_3")
	assert_eq(BattleLaunch.current_or_default(), &"hearthgarden_1_3")
	assert_eq(BattleLaunch.loadout, _empty_string_names(), "launch without a choice clears it")
	assert_eq(BattleLaunch.current_loadout(), CORE_SIX, "no choice -> recommended six")

	var custom: Array[StringName] = [&"frostfern", &"lanternbud", &"caltrop_creeper", &"twinbell", &"heartroot", &"bramble_bulwark"]
	BattleLaunch.launch(&"hearthgarden_1_4", custom)
	assert_eq(BattleLaunch.current_loadout(), custom, "the chosen six is kept, slot order and all")

	BattleLaunch.launch(&"hearthgarden_1_4", [&"lanternbud"])
	assert_eq(BattleLaunch.current_loadout(), CORE_SIX, "an invalid choice falls back to the recommended six")

	BattleLaunch.launch(&"hearthgarden_1_2", [&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"frostfern", &"heartroot"])
	assert_eq(BattleLaunch.current_loadout(), M2Catalog.daylight_loadout(), "Heartroot is not unlocked on 1-2")

	BattleLaunch.launch(&"hearthgarden_1_2", DAYLIGHT_PLUS_CALTROP)
	assert_eq(BattleLaunch.current_loadout(), DAYLIGHT_PLUS_CALTROP)

	BattleLaunch.launch(&"hearthgarden_1_3", custom)
	BattleLaunch.launch(&"no_such_level", custom)
	assert_eq(BattleLaunch.current_or_default(), &"hearthgarden_1_1", "unknown level falls back to 1-1")
	assert_eq(BattleLaunch.loadout, _empty_string_names(), "the stale choice is dropped for the fallback level")
	assert_eq(BattleLaunch.current_loadout(), M2Catalog.daylight_loadout())

	BattleLaunch.launch(&"hearthgarden_1_1")
	assert_eq(BattleLaunch.current_or_default(), &"hearthgarden_1_1")
	assert_eq(BattleLaunch.current_loadout(), M2Catalog.daylight_loadout())


func test_sim_uses_and_hashes_the_loadout_from_the_briefing() -> void:
	var sim_default := BattleSim.new(77, M2Catalog.level(&"hearthgarden_1_2"))
	assert_eq(sim_default.loadout, M2Catalog.daylight_loadout(), "the recommended six fills the bar")

	var cfg_custom: Dictionary = M2Catalog.level(&"hearthgarden_1_2")
	cfg_custom["loadout"] = DAYLIGHT_PLUS_CALTROP
	var sim_custom := BattleSim.new(77, cfg_custom)
	assert_eq(sim_custom.loadout, DAYLIGHT_PLUS_CALTROP, "the bar is the chosen six, in slot order")
	assert_ne(sim_custom.get_state_hash(), sim_default.get_state_hash(), "the loadout is part of the state hash")
	assert_eq(sim_custom.get_plant_rejection(&"frostfern", 0, 0), &"not_in_loadout", "flora left at home cannot be planted")
	assert_eq(sim_default.get_plant_rejection(&"caltrop_creeper", 0, 0), &"not_in_loadout", "the recommended six dropped Caltrop")
	assert_eq(sim_custom.get_plant_rejection(&"caltrop_creeper", 0, 0), &"", "Caltrop is in the chosen six on open loam")

	# Same chosen loadout, same seed: identical hash at tick 0.
	var cfg_again: Dictionary = M2Catalog.level(&"hearthgarden_1_2")
	cfg_again["loadout"] = DAYLIGHT_PLUS_CALTROP
	var sim_again := BattleSim.new(77, cfg_again)
	assert_eq(sim_again.get_state_hash(), sim_custom.get_state_hash())

	# Reordering the six changes slot 1 (hotkey 1) and the hash.
	var reordered: Array[StringName] = [&"twinbell", &"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom", &"caltrop_creeper"]
	var cfg_reordered: Dictionary = M2Catalog.level(&"hearthgarden_1_2")
	cfg_reordered["loadout"] = reordered
	var sim_reordered := BattleSim.new(77, cfg_reordered)
	assert_eq(sim_reordered.loadout, reordered)
	assert_eq(sim_reordered.loadout[0], &"twinbell", "slot 1 is hotkey 1")
	assert_ne(sim_reordered.get_state_hash(), sim_custom.get_state_hash())

	# A briefing-chosen loadout runs a full battle: 1-1 in another slot order
	# puts Twinbell on hotkey 1 and the SliceBot still fills its plan.
	var cfg_reordered_1_1: Dictionary = M2Catalog.level(&"hearthgarden_1_1")
	var reversed_six: Array[StringName] = [&"twinbell", &"frostfern", &"cinderbloom", &"bramble_bulwark", &"thistle_slinger", &"lanternbud"]
	cfg_reordered_1_1["loadout"] = reversed_six
	var sim_1_1 := BattleSim.new(M2Catalog.level_seed(&"hearthgarden_1_1"), cfg_reordered_1_1)
	var guard: int = 0
	while not sim_1_1.is_finished() and guard < SliceBot.MAX_TICKS:
		SliceBot.step(sim_1_1, &"hearthgarden_1_1")
		sim_1_1.tick()
		guard += 1
	assert_true(sim_1_1.is_won, "a reordered six-card loadout still clears 1-1")
	assert_eq(sim_1_1.loadout, reversed_six)


func test_briefing_scene_and_scripts_load() -> void:
	assert_true(ResourceLoader.exists("res://src/ui/briefing.tscn"), "briefing scene exists")
	assert_true(ResourceLoader.exists("res://src/ui/briefing.gd"), "briefing script exists")
	var scene: PackedScene = load("res://src/ui/briefing.tscn") as PackedScene
	assert_true(scene != null, "briefing scene loads")
	if scene != null:
		assert_true(scene.can_instantiate(), "briefing scene can be instantiated")
	var script_res: GDScript = load("res://src/ui/briefing.gd") as GDScript
	assert_true(script_res != null, "briefing script loads")
	if script_res != null:
		assert_true(script_res.can_instantiate(), "briefing script compiles")
