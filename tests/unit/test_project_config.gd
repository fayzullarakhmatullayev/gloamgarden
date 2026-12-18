extends "res://tests/framework/test_case.gd"

const REQUIRED_ACTIONS: Array[String] = [
	"plant_1", "plant_2", "plant_3", "plant_4",
	"plant_5", "plant_6", "plant_7", "plant_8",
	"ability_1", "ability_2", "ability_3",
	"shovel", "speed_toggle", "cancel_placement", "pause", "toggle_perf_overlay",
]


func test_project_identity_and_paths() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Gloamgarden")
	assert_eq(str(ProjectSettings.get_setting("application/config/version")), "0.2.0-m1")
	assert_eq(str(ProjectSettings.get_setting("application/run/main_scene")), "res://src/ui/main_menu.tscn")
	assert_true(ResourceLoader.exists("res://src/ui/main_menu.tscn"), "main menu scene exists")
	assert_true(ResourceLoader.exists("res://src/battle/battle.tscn"), "greybox battle scene exists")
	assert_true(ResourceLoader.exists("res://src/battle/battle.gd"), "greybox battle controller exists")
	assert_true(ResourceLoader.exists("res://src/battle/battle_view.gd"), "battle world view exists")
	assert_true(ResourceLoader.exists("res://src/battle/battle_hud.gd"), "battle HUD exists")
	assert_true(ResourceLoader.exists("res://icon.svg"), "project icon exists")
	assert_eq(str(ProjectSettings.get_setting("autoload/Settings")), "*res://src/core/settings.gd")
	assert_true(ResourceLoader.exists("res://src/core/settings.gd"), "settings autoload script exists")


func test_rendering_and_window_baseline() -> void:
	assert_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "forward_plus")
	assert_eq(bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d")), true, "HDR 2D must be on for bloom")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 1920)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 1080)
	assert_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items")


func test_required_input_actions_are_registered_with_events() -> void:
	for action in REQUIRED_ACTIONS:
		assert_true(InputMap.has_action(action), "missing input action: %s" % action)
		if InputMap.has_action(action):
			assert_gt(float(InputMap.action_get_events(action).size()), 0.0, "action has no bound events: %s" % action)


func test_card_hotkeys_use_physical_number_keys() -> void:
	for i in 8:
		var action: String = "plant_%d" % (i + 1)
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		assert_eq(events.size(), 1, "%s should have exactly one binding" % action)
		var key: InputEventKey = events[0] as InputEventKey
		assert_true(key != null, "%s should be bound to a key" % action)
		if key != null:
			assert_eq(key.physical_keycode, KEY_1 + i, "%s physical keycode" % action)
			assert_false(key.ctrl_pressed or key.alt_pressed or key.shift_pressed, "%s must not require modifiers" % action)


func test_key_action_bindings() -> void:
	var expectations: Dictionary = {
		"ability_1": KEY_Q,
		"ability_2": KEY_E,
		"ability_3": KEY_R,
		"shovel": KEY_X,
		"speed_toggle": KEY_TAB,
		"pause": KEY_ESCAPE,
		"toggle_perf_overlay": KEY_F3,
	}
	for action in expectations.keys():
		var key: InputEventKey = InputMap.action_get_events(action)[0] as InputEventKey
		assert_true(key != null, "%s first event is a key" % action)
		if key != null:
			assert_eq(key.physical_keycode, expectations[action], "%s keycode" % action)


func test_cancel_placement_has_mouse_and_gamepad_bindings() -> void:
	var events: Array[InputEvent] = InputMap.action_get_events("cancel_placement")
	assert_eq(events.size(), 2)
	var mouse: InputEventMouseButton = events[0] as InputEventMouseButton
	var pad: InputEventJoypadButton = events[1] as InputEventJoypadButton
	assert_true(mouse != null, "first binding should be a mouse button")
	assert_eq(mouse.button_index, MOUSE_BUTTON_RIGHT)
	assert_true(pad != null, "second binding should be a gamepad button")
	assert_eq(pad.button_index, JOY_BUTTON_B)
