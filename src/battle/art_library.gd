class_name ArtLibrary
extends RefCounted
## Hand-illustrated character art loader.
##
## Each flora and Gloam creature has a hand-authored SVG portrait under
## `res://src/assets/art/` (256x256 viewBox, feet anchored at FOOT_RATIO of the
## height). Textures are imported by Godot and cached here on first use. If an
## asset is missing or failed to import, lookups return null and the caller
## falls back to PlaceholderArt so gameplay never breaks.

const ART_DIR := "res://src/assets/art/"
const FOOT_RATIO := 0.867  ## y of the ground contact line inside every 256px sprite

## Drawn on-board height in pixels at nominal scale (1.0).
const FLORA_HEIGHT: Dictionary = {
	&"lanternbud": 114.0,
	&"thistle_slinger": 116.0,
	&"bramble_bulwark": 122.0,
	&"cinderbloom": 120.0,
	&"frostfern": 120.0,
	&"twinbell": 120.0,
	&"caltrop_creeper": 112.0,
	&"heartroot": 130.0,
}
const ENEMY_HEIGHT: Dictionary = {
	&"gloamling": 100.0,
	&"skitter": 98.0,
	&"barkback": 126.0,
	&"gloam_moth": 112.0,
	&"burrower": 108.0,
	&"bloater": 106.0,
	&"sporecap": 110.0,
	&"cairnback": 132.0,
	&"rootbound_stag": 172.0,
}

static var _cache: Dictionary = {}
static var _missing: Dictionary = {}


static func flora_path(kind: StringName) -> String:
	return "%sflora_%s.svg" % [ART_DIR, kind]


static func enemy_path(kind: StringName) -> String:
	return "%senemy_%s.svg" % [ART_DIR, kind]


## Loads and caches a texture. Returns null when the resource is unavailable.
static func texture(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	if _missing.has(path):
		return null
	if not ResourceLoader.exists(path):
		_missing[path] = true
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		_cache[path] = res
		return res
	_missing[path] = true
	return null


static func flora_texture(kind: StringName) -> Texture2D:
	return texture(flora_path(kind))


static func enemy_texture(kind: StringName) -> Texture2D:
	return texture(enemy_path(kind))


static func has_flora_art(kind: StringName) -> bool:
	return flora_texture(kind) != null


static func has_enemy_art(kind: StringName) -> bool:
	return enemy_texture(kind) != null


static func flora_height(kind: StringName) -> float:
	return float(FLORA_HEIGHT.get(kind, 116.0))


static func enemy_height(kind: StringName) -> float:
	return float(ENEMY_HEIGHT.get(kind, 108.0))


## Clears cached lookups (tests only).
static func clear_cache() -> void:
	_cache.clear()
	_missing.clear()
