extends "res://tests/framework/test_case.gd"
## M2 presentation/meta integration: illustrated art library, procedural audio
## director, local progress store, level hand-off, and catalog helpers.

const SCRATCH_PROGRESS: String = "user://progress_test_scratch.cfg"
const ORIGINAL_PROGRESS: String = "user://progress.cfg"

const EXPECTED_FLORA: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom",
	&"frostfern", &"twinbell", &"caltrop_creeper", &"heartroot",
]
const EXPECTED_ENEMIES: Array[StringName] = [
	&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"rootbound_stag",
]
const EXPECTED_SOUNDS: Array[StringName] = [
	&"ui_hover", &"ui_click", &"ui_back", &"ui_deny", &"ui_start",
	&"plant", &"plant_deny", &"shovel", &"lumen_collect",
	&"shoot_thistle", &"shoot_petal", &"shoot_ember", &"beam_fire",
	&"enemy_die", &"enemy_split", &"enemy_burrow", &"enemy_spit",
	&"wave_horn", &"wave_clear", &"dusk_fall", &"deep_night",
	&"ability_dawnlance", &"ability_raincall", &"ability_ready",
	&"boss_roar", &"boss_charge", &"boss_impact", &"boss_stagger", &"boss_phase", &"boss_die",
	&"victory", &"defeat",
]


func before_each() -> void:
	ProgressStore.file_path = SCRATCH_PROGRESS
	ProgressStore.reset_all()


func after_each() -> void:
	if FileAccess.file_exists(SCRATCH_PROGRESS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_PROGRESS))
	ProgressStore.file_path = ORIGINAL_PROGRESS
	BattleLaunch.level_id = M2Catalog.LEVEL_1_1


# ---------------------------------------------------------------------------
# ArtLibrary
# ---------------------------------------------------------------------------

func test_every_flora_and_enemy_in_the_catalog_has_imported_255px_art() -> void:
	ArtLibrary.clear_cache()
	for kind in EXPECTED_FLORA:
		assert_true(ArtLibrary.flora_path(kind) == "res://src/assets/art/flora_%s.svg" % kind, "flora path for %s" % kind)
		var tex: Texture2D = ArtLibrary.flora_texture(kind)
		assert_true(tex != null, "flora art loads: %s" % kind)
		assert_true(ArtLibrary.has_flora_art(kind), "has_flora_art: %s" % kind)
		if tex != null:
			assert_eq(tex.get_width(), 256, "flora sprite width: %s" % kind)
			assert_eq(tex.get_height(), 256, "flora sprite height: %s" % kind)
		assert_true(ArtLibrary.flora_height(kind) > 0.0, "flora draw height: %s" % kind)
	for kind in EXPECTED_ENEMIES:
		assert_true(ArtLibrary.enemy_path(kind) == "res://src/assets/art/enemy_%s.svg" % kind, "enemy path for %s" % kind)
		var tex: Texture2D = ArtLibrary.enemy_texture(kind)
		assert_true(tex != null, "enemy art loads: %s" % kind)
		assert_true(ArtLibrary.has_enemy_art(kind), "has_enemy_art: %s" % kind)
		if tex != null:
			assert_eq(tex.get_width(), 256, "enemy sprite width: %s" % kind)
			assert_eq(tex.get_height(), 256, "enemy sprite height: %s" % kind)
		assert_true(ArtLibrary.enemy_height(kind) > 0.0, "enemy draw height: %s" % kind)
	# The art library covers exactly the catalog roster, nothing more or less.
	assert_eq(ArtLibrary.FLORA_HEIGHT.size(), M2Catalog.flora_defs().size(), "one drawn height per flora")
	assert_eq(ArtLibrary.ENEMY_HEIGHT.size(), M2Catalog.enemy_defs().size(), "one drawn height per enemy")
	for kind in M2Catalog.flora_defs().keys():
		assert_true(ArtLibrary.FLORA_HEIGHT.has(kind), "catalog flora has art entry: %s" % kind)
		assert_true(ArtLibrary.has_flora_art(kind), "catalog flora has art: %s" % kind)
	for kind in M2Catalog.enemy_defs().keys():
		assert_true(ArtLibrary.ENEMY_HEIGHT.has(kind), "catalog enemy has art entry: %s" % kind)
		assert_true(ArtLibrary.has_enemy_art(kind), "catalog enemy has art: %s" % kind)


func test_unknown_art_kinds_fall_back_cleanly() -> void:
	assert_true(ArtLibrary.flora_texture(&"moon_orchid") == null, "unknown flora has no texture")
	assert_true(ArtLibrary.enemy_texture(&"gloam_dragon") == null, "unknown enemy has no texture")
	assert_false(ArtLibrary.has_flora_art(&"moon_orchid"))
	assert_false(ArtLibrary.has_enemy_art(&"gloam_dragon"))
	assert_true(ArtLibrary.flora_height(&"moon_orchid") > 0.0, "unknown flora height falls back to a positive default")
	assert_true(ArtLibrary.enemy_height(&"gloam_dragon") > 0.0, "unknown enemy height falls back to a positive default")
	# Positive draws still work right after a cache clear.
	ArtLibrary.clear_cache()
	assert_true(ArtLibrary.flora_texture(&"heartroot") != null, "texture reloads after clear_cache")


# ---------------------------------------------------------------------------
# SfxDirector (procedural audio, no asset files)
# ---------------------------------------------------------------------------

func test_audio_director_defines_and_synthesises_sounds() -> void:
	var script: GDScript = load("res://src/audio/sfx_director.gd") as GDScript
	assert_true(script != null, "sfx director script loads")
	if script == null:
		return
	var director: Node = script.new() as Node
	director._ready()
	for sound_name in EXPECTED_SOUNDS:
		assert_true(director.has_sound(sound_name), "sound defined: %s" % sound_name)
		var stream: AudioStreamWAV = director.get_stream(sound_name)
		assert_true(stream != null, "sound stream: %s" % sound_name)
		if stream != null:
			assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, "16-bit PCM: %s" % sound_name)
			assert_eq(stream.mix_rate, 22050, "mix rate: %s" % sound_name)
			assert_true(stream.data.size() > 200, "audible length: %s" % sound_name)
		# Cached: the second request returns the same stream object.
		assert_true(director.get_stream(sound_name) == stream, "stream cached: %s" % sound_name)
	assert_false(director.has_sound(&"not_a_sound"), "unknown sounds are not defined")
	assert_true(director.get_stream(&"not_a_sound") == null, "unknown sounds return null")

	var music: AudioStreamWAV = director.get_stream(&"music")
	assert_true(music != null, "music loop stream built")
	if music != null:
		assert_eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD, "music loops forward")
		assert_eq(music.loop_begin, 0)
		assert_true(music.loop_end > 200000, "music loop is ~16 s at 22050 Hz")
		assert_eq(music.data.size(), music.loop_end * 2, "16-bit mono data matches loop length")
	# Every individual sound stays short (one-shots, well under the music loop).
	var long_one: AudioStreamWAV = director.get_stream(&"victory")
	assert_true(long_one != null and long_one.data.size() < music.data.size(), "one-shots are shorter than the music loop")
	director.free()


func test_audio_bridge_is_null_safe_without_the_autoload() -> void:
	var orphan := Node.new()
	assert_true(not orphan.is_inside_tree(), "test nodes are detached from any autoload tree")
	# None of these may raise: every helper is a silent no-op without the director.
	Audio.sfx(orphan, &"plant")
	Audio.ui(orphan, &"ui_click")
	Audio.music(orphan, true)
	Audio.music(orphan, false)
	Audio.ui(orphan, &"ui_click", -4.0, 1.2)
	assert_true(is_instance_valid(orphan), "calls on a detached node are harmless")
	Audio.music(null, false)
	Audio.sfx(null, &"plant")
	Audio.ui(null, &"ui_click")
	assert_true(true, "null nodes are tolerated by every helper")
	orphan.free()


# ---------------------------------------------------------------------------
# ProgressStore
# ---------------------------------------------------------------------------

func test_progress_store_records_first_and_best_clears() -> void:
	assert_false(ProgressStore.is_cleared(M2Catalog.LEVEL_1_1), "fresh profile: 1-1 not cleared")
	assert_eq(ProgressStore.get_best_seconds(M2Catalog.LEVEL_1_1), -1.0, "fresh profile: no best time")
	assert_eq(ProgressStore.total_cleared(), 0)

	assert_true(ProgressStore.mark_cleared(M2Catalog.LEVEL_1_1, 300.0), "first clear sets a best")
	assert_true(ProgressStore.is_cleared(M2Catalog.LEVEL_1_1))
	assert_eq(ProgressStore.get_best_seconds(M2Catalog.LEVEL_1_1), 300.0)
	assert_eq(ProgressStore.total_cleared(), 1)
	assert_false(ProgressStore.is_cleared(M2Catalog.LEVEL_1_2), "other levels untouched")

	assert_false(ProgressStore.mark_cleared(M2Catalog.LEVEL_1_1, 320.0), "slower clear does not replace the best")
	assert_eq(ProgressStore.get_best_seconds(M2Catalog.LEVEL_1_1), 300.0, "best time kept")
	assert_true(ProgressStore.mark_cleared(M2Catalog.LEVEL_1_1, 250.5), "faster clear sets a new best")
	assert_eq(ProgressStore.get_best_seconds(M2Catalog.LEVEL_1_1), 250.5)
	assert_eq(ProgressStore.total_cleared(), 1, "replaying a cleared level does not double-count")

	assert_true(ProgressStore.mark_cleared(M2Catalog.LEVEL_1_3, 400.0), "clearing 1-3 directly is allowed")
	assert_eq(ProgressStore.total_cleared(), 2)
	assert_true(ProgressStore.is_cleared(M2Catalog.LEVEL_1_3))

	ProgressStore.reset_all()
	assert_eq(ProgressStore.total_cleared(), 0, "reset wipes progress")
	assert_false(ProgressStore.is_cleared(M2Catalog.LEVEL_1_1))
	assert_eq(ProgressStore.get_best_seconds(M2Catalog.LEVEL_1_3), -1.0)
	# The scratch file was used, not the player's real save.
	assert_true(ProgressStore.file_path == SCRATCH_PROGRESS)


func test_progress_store_survives_a_corrupt_file() -> void:
	var f := FileAccess.open(SCRATCH_PROGRESS, FileAccess.WRITE)
	if f != null:
		f.store_string("this is not a cfg file [[[")
		f.close()
	assert_false(ProgressStore.is_cleared(M2Catalog.LEVEL_1_1), "corrupt save reads as empty")
	assert_eq(ProgressStore.total_cleared(), 0)


# ---------------------------------------------------------------------------
# BattleLaunch + catalog helpers
# ---------------------------------------------------------------------------

func test_battle_launch_hands_off_valid_levels_and_falls_back() -> void:
	BattleLaunch.level_id = M2Catalog.LEVEL_1_1
	assert_eq(BattleLaunch.current_or_default(), M2Catalog.LEVEL_1_1)

	BattleLaunch.launch(M2Catalog.LEVEL_1_2)
	assert_eq(BattleLaunch.level_id, M2Catalog.LEVEL_1_2, "launch stores the requested level")
	assert_eq(BattleLaunch.current_or_default(), M2Catalog.LEVEL_1_2)

	BattleLaunch.launch(M2Catalog.LEVEL_1_3)
	assert_eq(BattleLaunch.current_or_default(), M2Catalog.LEVEL_1_3)

	BattleLaunch.launch(&"hearthgarden_9_9")
	assert_eq(BattleLaunch.level_id, M2Catalog.LEVEL_1_1, "unknown levels fall back to 1-1")

	BattleLaunch.level_id = &""
	assert_eq(BattleLaunch.current_or_default(), M2Catalog.LEVEL_1_1, "empty hand-off falls back to 1-1")


func test_catalog_level_seeds_and_next_level_chain() -> void:
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_1), 1101)
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_2), 1202)
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_3), 1303)
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_4), 1404)
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_5), 1505)
	assert_eq(M2Catalog.level_seed(M2Catalog.LEVEL_1_6), 1606)
	assert_eq(M2Catalog.level_seed(&"unknown"), 1101, "unknown level uses the default seed")

	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_1), M2Catalog.LEVEL_1_2)
	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_2), M2Catalog.LEVEL_1_3)
	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_3), M2Catalog.LEVEL_1_4)
	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_4), M2Catalog.LEVEL_1_5)
	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_5), M2Catalog.LEVEL_1_6)
	assert_eq(M2Catalog.next_level_id(M2Catalog.LEVEL_1_6), &"", "the last garden has no next garden")
	assert_eq(M2Catalog.next_level_id(&"unknown"), &"", "unknown level has no next garden")


func test_ability_defs_carry_ui_metadata() -> void:
	var abilities: Dictionary = M2Catalog.abilities()
	for key in ["dawnlance", "raincall"]:
		assert_true(abilities.has(key), "ability defined: %s" % key)
		var def: Dictionary = abilities.get(key, {})
		assert_true(str(def.get("display_name", "")) != "", "display name: %s" % key)
		assert_true(str(def.get("description", "")) != "", "description: %s" % key)
		assert_true(int(def.get("cooldown_ticks", 0)) > 0, "cooldown: %s" % key)
