class_name BattleLaunch
extends RefCounted
## Tiny hand-off between the menus, the pre-battle briefing and the battle scene.
##
## The next scene is launched with `change_scene_to_file()`; these static vars
## tell it which slice level to build and which six-card loadout the player
## chose on the briefing. Leaving the loadout empty (or passing one that is not
## valid for the garden) falls back to the garden's recommended six
## (`M2Catalog.resolve_loadout`). An unknown level id falls back to 1-1.

static var level_id: StringName = M2Catalog.LEVEL_1_1
static var loadout: Array[StringName] = []


## Sets the level and, optionally, the player's chosen loadout (an Array of
## LOADOUT_SLOTS distinct flora from the garden's card pool). An empty or
## invalid loadout clears any earlier choice so the recommended six is used.
static func launch(id: StringName, chosen_loadout: Array = []) -> void:
	level_id = id if M2Catalog.level(id).size() > 0 else M2Catalog.LEVEL_1_1
	if M2Catalog.loadout_rejection(level_id, chosen_loadout) == &"":
		loadout = M2Catalog.resolve_loadout(level_id, chosen_loadout)
	else:
		loadout.clear()


static func current_or_default() -> StringName:
	if M2Catalog.level(level_id).size() > 0:
		return level_id
	return M2Catalog.LEVEL_1_1


## The loadout a battle for the current level starts with: the player's valid
## briefing choice, otherwise the garden's recommended six.
static func current_loadout() -> Array[StringName]:
	return M2Catalog.resolve_loadout(current_or_default(), loadout)
