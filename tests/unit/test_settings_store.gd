extends "res://tests/framework/test_case.gd"

const TEST_PATH: String = "user://gloamgarden_test_settings.cfg"


func before_each() -> void:
	_remove_test_file()


func after_each() -> void:
	_remove_test_file()


func _remove_test_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_defaults_are_loaded_for_every_key() -> void:
	var store := SettingsStore.new(TEST_PATH)
	assert_eq(store.get_value("display/fullscreen"), false)
	assert_eq(store.get_value("display/vsync"), true)
	assert_eq(store.get_value("display/quality"), "high")
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.85)
	assert_almost_eq(float(store.get_value("audio/music_volume")), 0.75)
	assert_almost_eq(float(store.get_value("access/screen_shake")), 1.0)
	assert_almost_eq(float(store.get_value("access/text_scale")), 1.0)
	assert_eq(store.get_value("gameplay/speed_toggle"), true)
	assert_eq(store.get_value("gameplay/hold_to_plant"), false)
	assert_eq(store.get_value("access/reduce_motion"), false)
	assert_eq(store.get_value("dev/show_perf_overlay"), false)
	assert_eq(store.get_all().size(), SettingsStore.DEFAULTS.size())


func test_valid_values_are_stored_and_unknown_values_fall_back_to_default() -> void:
	var store := SettingsStore.new(TEST_PATH)
	assert_true(store.set_value("display/quality", "ultra"))
	assert_eq(store.get_value("display/quality"), "ultra")
	assert_true(store.set_value("access/reduce_motion", true))
	assert_eq(store.get_value("access/reduce_motion"), true)
	assert_eq(store.get_value("does/not_exist"), null)
	assert_false(store.has_key("does/not_exist"))


func test_numeric_values_are_clamped_to_range() -> void:
	var store := SettingsStore.new(TEST_PATH)
	assert_true(store.set_value("audio/master_volume", 2.5))
	assert_almost_eq(float(store.get_value("audio/master_volume")), 1.0)
	assert_true(store.set_value("audio/master_volume", -0.4))
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.0)
	assert_true(store.set_value("access/screen_shake", 0.25))
	assert_almost_eq(float(store.get_value("access/screen_shake")), 0.25)
	assert_true(store.set_value("access/text_scale", 99.0))
	assert_almost_eq(float(store.get_value("access/text_scale")), 1.5)
	assert_true(store.set_value("access/text_scale", 0.1))
	assert_almost_eq(float(store.get_value("access/text_scale")), 0.8)
	# Integer input is accepted for float settings.
	assert_true(store.set_value("audio/sfx_volume", 1))
	assert_almost_eq(float(store.get_value("audio/sfx_volume")), 1.0)


func test_invalid_values_are_rejected_without_side_effects() -> void:
	var store := SettingsStore.new(TEST_PATH)
	var seen: Array = []
	store.value_changed.connect(func(key: String, value: Variant) -> void: seen.append([key, value]))

	assert_false(store.set_value("unknown/key", 123), "unknown key")
	assert_false(store.set_value("audio/master_volume", "loud"), "wrong type for float setting")
	assert_false(store.set_value("audio/master_volume", true), "bool is not a number")
	assert_false(store.set_value("display/quality", "cinematic"), "value outside options")
	assert_false(store.set_value("display/quality", 3), "wrong type for option setting")
	assert_false(store.set_value("access/reduce_motion", 1), "int is not bool")
	assert_eq(store.get_value("audio/master_volume"), 0.85, "failed writes leave value unchanged")
	assert_eq(store.get_value("display/quality"), "high")
	assert_eq(store.get_value("access/reduce_motion"), false)
	assert_eq(seen.size(), 0, "no change signal for rejected writes")


func test_change_signal_emits_only_when_value_changes() -> void:
	var store := SettingsStore.new(TEST_PATH)
	var seen: Array = []
	store.value_changed.connect(func(key: String, value: Variant) -> void: seen.append([key, value]))

	assert_true(store.set_value("audio/music_volume", 0.5))
	assert_eq(seen.size(), 1)
	assert_eq(seen[0][0], "audio/music_volume")
	assert_almost_eq(float(seen[0][1]), 0.5)

	assert_true(store.set_value("audio/music_volume", 0.5), "same value is still accepted")
	assert_eq(seen.size(), 1, "no signal for an unchanged value")

	assert_true(store.set_value("audio/music_volume", 3.0), "clamped to 1.0")
	assert_eq(seen.size(), 2)
	assert_almost_eq(float(seen[1][1]), 1.0)

	assert_true(store.set_value("audio/music_volume", 1.0))
	assert_eq(seen.size(), 2, "clamping to the current value is still unchanged")


func test_save_and_load_round_trip() -> void:
	var store := SettingsStore.new(TEST_PATH)
	assert_true(store.set_value("display/quality", "medium"))
	assert_true(store.set_value("audio/master_volume", 0.42))
	assert_true(store.set_value("access/screen_shake", 0.3))
	assert_true(store.set_value("gameplay/hold_to_plant", true))
	assert_true(store.set_value("display/fullscreen", true))
	assert_eq(store.save(), OK)

	var loaded := SettingsStore.new(TEST_PATH)
	loaded.load_settings()
	assert_eq(loaded.get_value("display/quality"), "medium")
	assert_almost_eq(float(loaded.get_value("audio/master_volume")), 0.42)
	assert_almost_eq(float(loaded.get_value("access/screen_shake")), 0.3)
	assert_eq(loaded.get_value("gameplay/hold_to_plant"), true)
	assert_eq(loaded.get_value("display/fullscreen"), true)
	assert_eq(loaded.get_value("audio/sfx_volume"), 0.85, "unsaved keys keep defaults")


func test_missing_file_keeps_defaults() -> void:
	var store := SettingsStore.new(TEST_PATH)
	store.load_settings()
	assert_eq(store.get_value("display/quality"), "high")
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.85)


func test_corrupt_file_falls_back_to_defaults() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	assert_true(file != null)
	file.store_string("this is not a config file [[[ = = =")
	file.close()

	var store := SettingsStore.new(TEST_PATH)
	store.load_settings()
	assert_eq(store.get_value("display/quality"), "high")
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.85)
	assert_eq(store.get_value("access/reduce_motion"), false)


func test_incompatible_schema_version_falls_back_to_defaults() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", 999)
	config.set_value("settings", "audio/master_volume", 0.1)
	config.set_value("settings", "display/quality", "low")
	assert_eq(config.save(TEST_PATH), OK)

	var store := SettingsStore.new(TEST_PATH)
	store.load_settings()
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.85, 0.00001, "old schema is not trusted")
	assert_eq(store.get_value("display/quality"), "high")


func test_bad_keys_or_values_in_file_are_ignored_individually() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "schema_version", SettingsStore.SCHEMA_VERSION)
	config.set_value("settings", "audio/master_volume", 0.5)
	config.set_value("settings", "audio/sfx_volume", "not a number")
	config.set_value("settings", "display/quality", "potato")
	config.set_value("settings", "unknown/key", 1)
	assert_eq(config.save(TEST_PATH), OK)

	var store := SettingsStore.new(TEST_PATH)
	store.load_settings()
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.5, 0.00001, "valid keys still load")
	assert_almost_eq(float(store.get_value("audio/sfx_volume")), 0.85, 0.00001, "bad value keeps default")
	assert_eq(store.get_value("display/quality"), "high", "bad option keeps default")


func test_reset_to_defaults_restores_everything() -> void:
	var store := SettingsStore.new(TEST_PATH)
	store.set_value("display/quality", "low")
	store.set_value("audio/master_volume", 0.1)
	store.set_value("access/reduce_motion", true)
	assert_true(store.set_value("display/quality", "low"))

	store.reset_to_defaults()
	assert_eq(store.get_value("display/quality"), "high")
	assert_almost_eq(float(store.get_value("audio/master_volume")), 0.85)
	assert_eq(store.get_value("access/reduce_motion"), false)
	assert_eq(store.get_all(), SettingsStore.DEFAULTS)
