class_name BattleLaunch
extends RefCounted
## Tiny hand-off between the menus and the battle scene.
##
## The battle scene is launched with `change_scene_to_file()`; this static var
## tells it which slice level to build. Leaving it empty (or setting an unknown
## id) falls back to Hearthgarden 1-1.

static var level_id: StringName = M2Catalog.LEVEL_1_1


static func launch(id: StringName) -> void:
	level_id = id if M2Catalog.level(id).size() > 0 else M2Catalog.LEVEL_1_1


static func current_or_default() -> StringName:
	if M2Catalog.level(level_id).size() > 0:
		return level_id
	return M2Catalog.LEVEL_1_1
