class_name ProgressStore
extends RefCounted
## Local campaign progress (which gardens are cleared, best times).
##
## Stored in a tiny ConfigFile under `user://progress.cfg`. All access is
## null-safe and failure-tolerant: a missing or unreadable file simply means
## "nothing cleared yet". Tests point `file_path` at a scratch file.

static var file_path: String = "user://progress.cfg"


static func _load() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(file_path):
		cfg.load(file_path)
	return cfg


static func is_cleared(level_id: StringName) -> bool:
	var cfg: ConfigFile = _load()
	return bool(cfg.get_value("cleared", String(level_id), false))


## Best (fastest) clear time in seconds, or -1.0 when not yet cleared.
static func get_best_seconds(level_id: StringName) -> float:
	var cfg: ConfigFile = _load()
	if not bool(cfg.get_value("cleared", String(level_id), false)):
		return -1.0
	return float(cfg.get_value("best_seconds", String(level_id), -1.0))


## Records a clear. Returns true when this run set (or first set) a best time.
static func mark_cleared(level_id: StringName, seconds: float) -> bool:
	var cfg: ConfigFile = _load()
	var key: String = String(level_id)
	var previous: float = float(cfg.get_value("best_seconds", key, -1.0))
	var improved: bool = previous < 0.0 or seconds < previous
	cfg.set_value("cleared", key, true)
	if improved:
		cfg.set_value("best_seconds", key, seconds)
	cfg.set_value("meta", "cleared_count", total_cleared_in(cfg))
	cfg.save(file_path)
	return improved


static func total_cleared_in(cfg: ConfigFile) -> int:
	var count: int = 0
	for id in M2Catalog.level_ids():
		if bool(cfg.get_value("cleared", String(id), false)):
			count += 1
	return count


static func total_cleared() -> int:
	return total_cleared_in(_load())


## Wipes all recorded progress (used by tests and a future "reset save" option).
static func reset_all() -> void:
	var cfg := ConfigFile.new()
	cfg.save(file_path)
