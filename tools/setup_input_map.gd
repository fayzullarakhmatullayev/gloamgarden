extends SceneTree
## Regenerates the project's [input] actions and saves project.godot.
##
## Usage:
##   godot --headless --path . --script res://tools/setup_input_map.gd
##
## Keyboard bindings use physical keycodes so WASD/QER/1-8 stay in the same
## physical place across layouts. Full gamepad bindings are finalized in M2.

const KEY_BINDINGS: Dictionary = {
	"plant_1": [KEY_1],
	"plant_2": [KEY_2],
	"plant_3": [KEY_3],
	"plant_4": [KEY_4],
	"plant_5": [KEY_5],
	"plant_6": [KEY_6],
	"plant_7": [KEY_7],
	"plant_8": [KEY_8],
	"ability_1": [KEY_Q],
	"ability_2": [KEY_E],
	"ability_3": [KEY_R],
	"shovel": [KEY_X],
	"speed_toggle": [KEY_TAB],
	"pause": [KEY_ESCAPE],
	"toggle_perf_overlay": [KEY_F3],
}


func _init() -> void:
	for action_name in KEY_BINDINGS.keys():
		var events: Array[InputEvent] = []
		for keycode in KEY_BINDINGS[action_name]:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			events.append(key_event)
		_set_action(action_name, events)

	# Pause also accepts the gamepad Start button.
	var pause_events: Array[InputEvent] = []
	var escape_event := InputEventKey.new()
	escape_event.physical_keycode = KEY_ESCAPE
	pause_events.append(escape_event)
	var start_button := InputEventJoypadButton.new()
	start_button.button_index = JOY_BUTTON_START
	pause_events.append(start_button)
	_set_action("pause", pause_events)

	# Cancel placement: right mouse button or gamepad B.
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	_set_action("cancel_placement", [right_click, pad_b])

	var result: Error = ProjectSettings.save()
	if result == OK:
		print("Input map saved to project.godot (%d actions)." % (KEY_BINDINGS.size() + 1))
	else:
		push_error("Failed to save project.godot: %s" % error_string(result))
	quit(0 if result == OK else 1)


func _set_action(action_name: String, events: Array[InputEvent]) -> void:
	ProjectSettings.set_setting("input/" + action_name, {
		"deadzone": 0.5,
		"events": events,
	})
