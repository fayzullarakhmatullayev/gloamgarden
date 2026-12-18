class_name SettingsStore
extends RefCounted
## Validated, versioned settings store persisted to a ConfigFile.
##
## Pure logic: no scene-tree dependencies, so it can be unit tested headlessly.
## The `Settings` autoload wraps this and applies audio/display side effects.

signal value_changed(key: String, value: Variant)

const SCHEMA_VERSION: int = 1
const SECTION: String = "settings"
const META_SECTION: String = "meta"

## Flat keys keep ConfigFile IO and UI binding trivial. Sensible, safe defaults.
const DEFAULTS: Dictionary = {
	"display/fullscreen": false,
	"display/vsync": true,
	"display/quality": "high",
	"audio/master_volume": 0.85,
	"audio/music_volume": 0.75,
	"audio/sfx_volume": 0.85,
	"audio/ambience_volume": 0.75,
	"audio/ui_volume": 0.75,
	"gameplay/speed_toggle": true,
	"gameplay/hold_to_plant": false,
	"gameplay/show_damage_numbers": true,
	"gameplay/confirm_before_restart": true,
	"access/screen_shake": 1.0,
	"access/flash_intensity": 1.0,
	"access/reduce_motion": false,
	"access/text_scale": 1.0,
	"dev/show_perf_overlay": false,
}

const OPTIONS: Dictionary = {
	"display/quality": ["low", "medium", "high", "ultra"],
}

const RANGES: Dictionary = {
	"audio/master_volume": [0.0, 1.0],
	"audio/music_volume": [0.0, 1.0],
	"audio/sfx_volume": [0.0, 1.0],
	"audio/ambience_volume": [0.0, 1.0],
	"audio/ui_volume": [0.0, 1.0],
	"access/screen_shake": [0.0, 1.0],
	"access/flash_intensity": [0.0, 1.0],
	"access/text_scale": [0.8, 1.5],
}

var _path: String
var _values: Dictionary = {}


func _init(path: String = "user://settings.cfg") -> void:
	_path = path
	_values = DEFAULTS.duplicate(true)


func get_path() -> String:
	return _path


func has_key(key: String) -> bool:
	return DEFAULTS.has(key)


func get_value(key: String) -> Variant:
	if _values.has(key):
		return _values[key]
	return DEFAULTS.get(key)


func get_default(key: String) -> Variant:
	return DEFAULTS.get(key)


func get_all() -> Dictionary:
	return _values.duplicate(true)


## Validates and stores one setting. Returns false (and changes nothing) for
## unknown keys, wrong types, or invalid option values. Numeric values are
## clamped to their allowed range.
func set_value(key: String, value: Variant) -> bool:
	if not DEFAULTS.has(key):
		return false

	var default_value: Variant = DEFAULTS[key]
	var normalized: Variant

	match typeof(default_value):
		TYPE_BOOL:
			if typeof(value) != TYPE_BOOL:
				return false
			normalized = value
		TYPE_FLOAT:
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				return false
			var bounds: Array = RANGES[key]
			normalized = clampf(float(value), float(bounds[0]), float(bounds[1]))
		TYPE_STRING:
			if typeof(value) != TYPE_STRING:
				return false
			var allowed: Array = OPTIONS[key]
			if not allowed.has(value):
				return false
			normalized = value
		_:
			return false

	if _values.has(key) and _values[key] == normalized:
		return true

	_values[key] = normalized
	value_changed.emit(key, normalized)
	return true


## Restores every setting to its default, emitting `value_changed` only for
## values that actually changed.
func reset_to_defaults() -> void:
	for key in DEFAULTS.keys():
		set_value(key, DEFAULTS[key])


## Loads from disk. Missing, unreadable, or incompatible files leave the store
## at defaults (or partially load any valid keys they contain).
func load_settings() -> void:
	_values = DEFAULTS.duplicate(true)

	if not FileAccess.file_exists(_path):
		return

	# Reject obvious garbage before handing the text to ConfigFile, which logs an
	# engine error on malformed input. A corrupt settings file fails silently.
	var text: String = FileAccess.get_file_as_string(_path)
	var first_line: String = text.strip_edges().get_slice("\n", 0).strip_edges()
	if not first_line.begins_with("[") or not first_line.ends_with("]"):
		return
	var config := ConfigFile.new()
	if config.parse(text) != OK:
		return

	var file_version: int = int(config.get_value(META_SECTION, "schema_version", 0))
	if file_version != SCHEMA_VERSION:
		# No migrations exist yet. Unknown versions fall back to defaults
		# rather than trusting values with different semantics.
		return

	for key in DEFAULTS.keys():
		if config.has_section_key(SECTION, key):
			set_value(key, config.get_value(SECTION, key))


## Persists all settings. Returns OK on success.
func save() -> Error:
	var config := ConfigFile.new()
	config.set_value(META_SECTION, "schema_version", SCHEMA_VERSION)
	for key in DEFAULTS.keys():
		config.set_value(SECTION, key, _values[key])
	return config.save(_path)
