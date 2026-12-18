class_name M1Catalog
extends RefCounted
## M1 "First Bloom" content: 4 flora, 3 enemies, and the greybox level.
## Every function returns fresh objects so tests can mutate definitions safely.

const LANTERNBUD: StringName = &"lanternbud"
const THISTLE_SLINGER: StringName = &"thistle_slinger"
const BRAMBLE_BULWARK: StringName = &"bramble_bulwark"
const CINDERBLOOM: StringName = &"cinderbloom"

const GLOAMLING: StringName = &"gloamling"
const SKITTER: StringName = &"skitter"
const BARKBACK: StringName = &"barkback"

const PRODUCER: StringName = &"producer"
const SHOOTER: StringName = &"shooter"
const BLOCKER: StringName = &"blocker"
const LOBBER: StringName = &"lobber"


static func default_loadout() -> Array[StringName]:
	return [LANTERNBUD, THISTLE_SLINGER, BRAMBLE_BULWARK, CINDERBLOOM]


static func flora_defs() -> Dictionary:
	var defs: Dictionary = {}

	var lanternbud := FloraDef.new()
	lanternbud.id = LANTERNBUD
	lanternbud.display_name = "Lanternbud"
	lanternbud.role = "Lumen producer"
	lanternbud.description = "Drops Lumen motes. Fragile, so keep it behind the front line."
	lanternbud.cost = 50
	lanternbud.recharge_ticks = 450        # 7.5 s
	lanternbud.max_hp = 40
	lanternbud.behavior = PRODUCER
	lanternbud.produce_value = 25
	lanternbud.first_produce_ticks = 480   # 8 s
	lanternbud.produce_interval_ticks = 840  # 14 s
	lanternbud.placeholder_color = Color(0.56, 0.94, 0.78, 1.0)
	defs[LANTERNBUD] = lanternbud

	var thistle := FloraDef.new()
	thistle.id = THISTLE_SLINGER
	thistle.display_name = "Thistle Slinger"
	thistle.role = "Lane shooter"
	thistle.description = "Fires thorns down its lane. Reliable, cheap, stopped by armor."
	thistle.cost = 100
	thistle.recharge_ticks = 300           # 5 s
	thistle.max_hp = 80
	thistle.behavior = SHOOTER
	thistle.damage = 20
	thistle.attack_interval_ticks = 84     # 1.4 s
	thistle.projectile_kind = &"thistle"
	thistle.projectile_speed = 45
	thistle.ignores_armor = false
	thistle.placeholder_color = Color(0.42, 0.82, 0.58, 1.0)
	defs[THISTLE_SLINGER] = thistle

	var bulwark := FloraDef.new()
	bulwark.id = BRAMBLE_BULWARK
	bulwark.display_name = "Bramble Bulwark"
	bulwark.role = "Blocker"
	bulwark.description = "A thick wall of thorns that buys time for everything behind it."
	bulwark.cost = 50
	bulwark.recharge_ticks = 450           # 7.5 s
	bulwark.max_hp = 400
	bulwark.behavior = BLOCKER
	bulwark.placeholder_color = Color(0.62, 0.48, 0.34, 1.0)
	defs[BRAMBLE_BULWARK] = bulwark

	var cinder := FloraDef.new()
	cinder.id = CINDERBLOOM
	cinder.display_name = "Cinderbloom"
	cinder.role = "Lobbed area damage"
	cinder.description = "Lobs an ember pod that bursts over a wide area and ignores armor."
	cinder.cost = 150
	cinder.recharge_ticks = 720            # 12 s
	cinder.max_hp = 80
	cinder.behavior = LOBBER
	cinder.damage = 45
	cinder.attack_interval_ticks = 180     # 3 s
	cinder.projectile_kind = &"ember"
	cinder.flight_ticks = 60               # 1 s of visible flight
	cinder.splash_radius = 900             # 0.9 column; spills into adjacent lanes
	cinder.ignores_armor = true
	cinder.placeholder_color = Color(1.0, 0.62, 0.34, 1.0)
	defs[CINDERBLOOM] = cinder

	return defs


static func enemy_defs() -> Dictionary:
	var defs: Dictionary = {}

	var gloamling := EnemyDef.new()
	gloamling.id = GLOAMLING
	gloamling.display_name = "Gloamling"
	gloamling.max_hp = 100
	gloamling.speed = 3
	gloamling.damage = 10
	gloamling.attack_interval_ticks = 30
	gloamling.armor = 0
	gloamling.placeholder_color = Color(0.13, 0.11, 0.20, 1.0)
	defs[GLOAMLING] = gloamling

	var skitter := EnemyDef.new()
	skitter.id = SKITTER
	skitter.display_name = "Skitter"
	skitter.max_hp = 60
	skitter.speed = 6
	skitter.damage = 6
	skitter.attack_interval_ticks = 20
	skitter.armor = 0
	skitter.placeholder_color = Color(0.20, 0.13, 0.26, 1.0)
	defs[SKITTER] = skitter

	var barkback := EnemyDef.new()
	barkback.id = BARKBACK
	barkback.display_name = "Barkback"
	barkback.max_hp = 220
	barkback.speed = 2
	barkback.damage = 14
	barkback.attack_interval_ticks = 36
	barkback.armor = 5
	barkback.placeholder_color = Color(0.24, 0.16, 0.13, 1.0)
	defs[BARKBACK] = barkback

	return defs


## Builds a BattleSim config for the M1 greybox level. The caller chooses the
## seed: BattleSim.new(seed, M1Catalog.greybox_level()).
static func greybox_level() -> Dictionary:
	return {
		"name": "Hearthgarden \u2014 First Bloom (Greybox)",
		"starting_lumen": 150,
		"loadout": default_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"lumen_enabled": true,
		"lumen_first_tick": 180,      # 3 s
		"lumen_interval_ticks": 480,  # 8 s
		"lumen_ttl_ticks": 600,       # 10 s
		"lumen_value": 25,
		"lumen_max_drops": 12,
		"waves": [
			{
				"start_tick": 1200,  # 20 s
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 150, "lane": 1, "kind": GLOAMLING},
					{"delay": 300, "lane": 2, "kind": GLOAMLING},
					{"delay": 450, "lane": 3, "kind": GLOAMLING},
				],
			},
			{
				"start_tick": 2700,  # 45 s
				"spawns": [
					{"delay": 0, "lane": 0, "kind": GLOAMLING},
					{"delay": 120, "lane": 4, "kind": GLOAMLING},
					{"delay": 240, "lane": 1, "kind": SKITTER},
					{"delay": 360, "lane": 3, "kind": SKITTER},
					{"delay": 500, "lane": 2, "kind": GLOAMLING},
					{"delay": 700, "lane": 2, "kind": GLOAMLING},
				],
			},
			{
				"start_tick": 4500,  # 75 s
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 150, "lane": 1, "kind": GLOAMLING},
					{"delay": 300, "lane": 3, "kind": GLOAMLING},
					{"delay": 450, "lane": 0, "kind": SKITTER},
					{"delay": 600, "lane": 4, "kind": SKITTER},
					{"delay": 750, "lane": 2, "kind": GLOAMLING},
					{"delay": 900, "lane": 1, "kind": SKITTER},
					{"delay": 1050, "lane": 3, "kind": GLOAMLING},
				],
			},
			{
				"start_tick": 6600,  # 110 s
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 0, "lane": 3, "kind": BARKBACK},
					{"delay": 150, "lane": 0, "kind": GLOAMLING},
					{"delay": 300, "lane": 2, "kind": GLOAMLING},
					{"delay": 450, "lane": 4, "kind": GLOAMLING},
					{"delay": 600, "lane": 0, "kind": SKITTER},
					{"delay": 750, "lane": 4, "kind": SKITTER},
					{"delay": 900, "lane": 2, "kind": SKITTER},
					{"delay": 1050, "lane": 1, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": GLOAMLING},
				],
			},
		],
	}
