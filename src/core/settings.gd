extends Node
## Autoload `Settings`: thin scene-tree shell around SettingsStore.
##
## Loads persisted settings at startup, forwards validated changes, keeps audio
## buses in sync, and exposes a single `setting_changed` signal for UI/audio.

signal setting_changed(key: String, value: Variant)

const BUS_BY_SETTING: Dictionary = {
	"audio/master_volume": "Master",
	"audio/music_volume": "Music",
	"audio/sfx_volume": "SFX",
	"audio/ambience_volume": "Ambience",
	"audio/ui_volume": "UI",
}

var store: SettingsStore


func _ready() -> void:
	_ensure_store()
	apply_all()


func _ensure_store() -> void:
	if store != null:
		return
	store = SettingsStore.new()
	store.value_changed.connect(_on_value_changed)
	store.load_settings()


func get_value(key: String) -> Variant:
	_ensure_store()
	return store.get_value(key)


## Stores and auto-saves one setting. Returns false if the value was rejected.
func set_value(key: String, value: Variant) -> bool:
	_ensure_store()
	var accepted: bool = store.set_value(key, value)
	if accepted:
		store.save()
	return accepted


func save() -> Error:
	_ensure_store()
	return store.save()


func reset_to_defaults() -> void:
	_ensure_store()
	store.reset_to_defaults()
	store.save()


func get_all() -> Dictionary:
	_ensure_store()
	return store.get_all()


func apply_all() -> void:
	for key in BUS_BY_SETTING.keys():
		_apply_audio(key, get_value(key))


func _on_value_changed(key: String, value: Variant) -> void:
	if BUS_BY_SETTING.has(key):
		_apply_audio(key, float(value))
	setting_changed.emit(key, value)


func _apply_audio(key: String, linear_volume: float) -> void:
	var bus_name: String = BUS_BY_SETTING[key]
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		# Buses are created with the full audio pass in M2; Master always exists.
		return
	AudioServer.set_bus_mute(bus_index, linear_volume <= 0.0001)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear_volume, 0.0001)))
