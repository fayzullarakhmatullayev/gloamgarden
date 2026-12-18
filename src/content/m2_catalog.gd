class_name M2Catalog
extends RefCounted
## M2 "Vertical Slice" content: 8 flora, 9 Gloam enemies (including the
## Spitter-class Sporecap, the Rootbound Stag mini-boss and the Fortified
## Cairnback), 2 Heartwood abilities, and six Hearthgarden gardens
## (1-1 ... 1-6). Every function
## returns fresh objects so tests can mutate safely.
##
## Each level config carries:
##   "card_pool" - the flora offered on the pre-battle briefing (the selection
##                 the player fills LOADOUT_SLOTS = 6 slots from), and
##   "loadout"   - the garden's recommended six (briefing "Recommended",
##                 SliceBot / tests that start a level without a briefing).
## BattleSim reads "loadout"; "card_pool" is ignored by the simulation.
##
## M1Catalog stays untouched for the legacy greybox level and its tests.

const LANTERNBUD: StringName = &"lanternbud"
const THISTLE_SLINGER: StringName = &"thistle_slinger"
const BRAMBLE_BULWARK: StringName = &"bramble_bulwark"
const CINDERBLOOM: StringName = &"cinderbloom"
const FROSTFERN: StringName = &"frostfern"
const TWINBELL: StringName = &"twinbell"
const CALTROP_CREEPER: StringName = &"caltrop_creeper"
const HEARTROOT: StringName = &"heartroot"

const GLOAMLING: StringName = &"gloamling"
const SKITTER: StringName = &"skitter"
const BARKBACK: StringName = &"barkback"
const GLOAM_MOTH: StringName = &"gloam_moth"
const BURROWER: StringName = &"burrower"
const BLOATER: StringName = &"bloater"
const SPORECAP: StringName = &"sporecap"
const CAIRNBACK: StringName = &"cairnback"
const ROOTBOUND_STAG: StringName = &"rootbound_stag"

const DAWNLANCE: StringName = &"dawnlance"
const RAINCALL: StringName = &"raincall"

const PRODUCER: StringName = &"producer"
const SHOOTER: StringName = &"shooter"
const BLOCKER: StringName = &"blocker"
const LOBBER: StringName = &"lobber"
const TWIN_SHOOTER: StringName = &"twin_shooter"
const PULSER: StringName = &"pulser"
const HAZARD: StringName = &"hazard"
const BEAM: StringName = &"beam"

## Card slots the player fills on the pre-battle briefing (PLAN.md §2.10).
const LOADOUT_SLOTS: int = 6

const LEVEL_1_1: StringName = &"hearthgarden_1_1"
const LEVEL_1_2: StringName = &"hearthgarden_1_2"
const LEVEL_1_3: StringName = &"hearthgarden_1_3"
const LEVEL_1_4: StringName = &"hearthgarden_1_4"
const LEVEL_1_5: StringName = &"hearthgarden_1_5"
const LEVEL_1_6: StringName = &"hearthgarden_1_6"

## Level-select accent colour per garden (used by the level select cards).
const LEVEL_ACCENTS: Dictionary = {
	LEVEL_1_1: Color(1.0, 0.84, 0.50, 1.0),
	LEVEL_1_2: Color(0.56, 0.92, 0.60, 1.0),
	LEVEL_1_3: Color(0.86, 0.66, 1.0, 1.0),
	LEVEL_1_4: Color(0.50, 0.86, 1.0, 1.0),
	LEVEL_1_5: Color(1.0, 0.68, 0.46, 1.0),
	LEVEL_1_6: Color(0.72, 0.74, 1.0, 1.0),
}


static func full_loadout() -> Array[StringName]:
	return [
		LANTERNBUD, THISTLE_SLINGER, BRAMBLE_BULWARK, CINDERBLOOM,
		FROSTFERN, TWINBELL, CALTROP_CREEPER, HEARTROOT,
	]


## Recommended six for the daylight gardens (1-1, 1-2): economy, lane shooter,
## wall, splash, chill control and the twin anti-air shooter. When the pool
## grows past six, Caltrop Creeper is the first card left as a choice.
static func daylight_loadout() -> Array[StringName]:
	return [LANTERNBUD, THISTLE_SLINGER, BRAMBLE_BULWARK, CINDERBLOOM, FROSTFERN, TWINBELL]


## Recommended six for the full-roster gardens (1-3 ... 1-6): the daylight set
## swaps Frostfern for Heartroot, the armor-ignoring beam that staggers bosses.
## Frostfern and Caltrop Creeper are the two optional picks in those pools.
static func core_loadout() -> Array[StringName]:
	return [LANTERNBUD, THISTLE_SLINGER, BRAMBLE_BULWARK, CINDERBLOOM, TWINBELL, HEARTROOT]


static func flora_defs() -> Dictionary:
	var defs: Dictionary = M1Catalog.flora_defs()

	# M2 balance: Cinderbloom costs 175 in the slice (M1 greybox keeps 150).
	var cinder: FloraDef = defs[CINDERBLOOM] as FloraDef
	cinder.cost = 175
	cinder.description = "Lobs an ember pod that bursts over a wide area, ignoring armor. Ground only."

	var frostfern := FloraDef.new()
	frostfern.id = FROSTFERN
	frostfern.display_name = "Frostfern"
	frostfern.role = "Chill pulse \u00b7 3\u00d73"
	frostfern.description = "Pulses frost every 3 s, chilling ground Gloam in a 3\u00d73 area (slowing them). Chills longer after Dusk."
	frostfern.cost = 125
	frostfern.recharge_ticks = 600           # 10 s
	frostfern.max_hp = 80
	frostfern.behavior = PULSER
	frostfern.attack_interval_ticks = 180    # 3 s
	frostfern.chill_ticks = 150              # 2.5 s (3.75 s moonlit)
	frostfern.placeholder_color = Color(0.62, 0.90, 1.0, 1.0)
	defs[FROSTFERN] = frostfern

	var twinbell := FloraDef.new()
	twinbell.id = TWINBELL
	twinbell.display_name = "Twinbell"
	twinbell.role = "Dual-lane shooter"
	twinbell.description = "Alternates petal shots between its own lane and one adjacent lane. One of the few flora that can hit flyers."
	twinbell.cost = 150
	twinbell.recharge_ticks = 480            # 8 s
	twinbell.max_hp = 80
	twinbell.behavior = TWIN_SHOOTER
	twinbell.damage = 18
	twinbell.attack_interval_ticks = 90      # 1.5 s
	twinbell.projectile_kind = &"petal"
	twinbell.projectile_speed = 45
	twinbell.hits_air = true
	twinbell.ignores_armor = false
	twinbell.placeholder_color = Color(0.86, 0.72, 1.0, 1.0)
	defs[TWINBELL] = twinbell

	var caltrop := FloraDef.new()
	caltrop.id = CALTROP_CREEPER
	caltrop.display_name = "Caltrop Creeper"
	caltrop.role = "Ground hazard"
	caltrop.description = "Thorns that never block: ground Gloam walking over this plot are cut and slowed. Flyers pass over it."
	caltrop.cost = 75
	caltrop.recharge_ticks = 450             # 7.5 s
	caltrop.max_hp = 60
	caltrop.behavior = HAZARD
	caltrop.damage = 8
	caltrop.attack_interval_ticks = 30       # 0.5 s between thorn pulses
	caltrop.chill_ticks = 45                 # 0.75 s slow on each pulse
	caltrop.projectile_kind = &"caltrop"
	caltrop.ignores_armor = false
	caltrop.placeholder_color = Color(0.52, 0.60, 0.36, 1.0)
	defs[CALTROP_CREEPER] = caltrop

	var heartroot := FloraDef.new()
	heartroot.id = HEARTROOT
	heartroot.display_name = "Heartroot"
	heartroot.role = "Slice hero \u00b7 piercing beam"
	heartroot.description = "Charges a piercing beam that sears every Gloam in its lane, flyers included. Awakens at Dusk: charges faster once night falls."
	heartroot.cost = 300
	heartroot.recharge_ticks = 1200          # 20 s
	heartroot.max_hp = 160
	heartroot.behavior = BEAM
	heartroot.beam_damage = 120
	heartroot.charge_ticks = 420             # 7 s in Golden Hour
	heartroot.dusk_charge_ticks = 300        # 5 s from Dusk onward (moonlit)
	heartroot.ignores_armor = true
	heartroot.projectile_kind = &"beam"
	heartroot.placeholder_color = Color(1.0, 0.48, 0.56, 1.0)
	defs[HEARTROOT] = heartroot

	return defs


static func enemy_defs() -> Dictionary:
	var defs: Dictionary = M1Catalog.enemy_defs()

	# One-line answer cues for the briefing's enemy preview (PLAN.md §2.10).
	# The three M1 enemies keep their stats; the cue travels with the def.
	(defs[GLOAMLING] as EnemyDef).answer_cue = "Slow and steady \u2014 a Thistle Slinger behind a Bramble wall holds it."
	(defs[SKITTER] as EnemyDef).answer_cue = "Fast and fragile \u2014 Thistles or Caltrop Creepers catch it."
	(defs[BARKBACK] as EnemyDef).answer_cue = "Armored \u2014 Cinderbloom, Heartroot or Dawnlance ignore its armor."

	var moth := EnemyDef.new()
	moth.id = GLOAM_MOTH
	moth.display_name = "Gloam Moth"
	moth.max_hp = 50
	moth.speed = 5
	moth.damage = 5
	moth.attack_interval_ticks = 24
	moth.armor = 0
	moth.behavior = &"flyer"
	moth.flying = true
	moth.answer_cue = "Air \u2014 wing-marked flora (Twinbell, Heartroot) or Dawnlance hit flyers."
	moth.placeholder_color = Color(0.34, 0.28, 0.46, 1.0)
	defs[GLOAM_MOTH] = moth

	var burrower := EnemyDef.new()
	burrower.id = BURROWER
	burrower.display_name = "Burrower"
	burrower.max_hp = 140
	burrower.speed = 3
	burrower.damage = 8
	burrower.attack_interval_ticks = 30
	burrower.armor = 0
	burrower.behavior = &"burrower"
	burrower.answer_cue = "Burrows under your first wall \u2014 Stone stops the tunnel."
	burrower.placeholder_color = Color(0.20, 0.16, 0.14, 1.0)
	defs[BURROWER] = burrower

	var bloater := EnemyDef.new()
	bloater.id = BLOATER
	bloater.display_name = "Bloater"
	bloater.max_hp = 130
	bloater.speed = 2
	bloater.damage = 6
	bloater.attack_interval_ticks = 40
	bloater.armor = 0
	bloater.behavior = &"bloater"
	bloater.split_kind = GLOAMLING
	bloater.split_count = 2
	bloater.split_delay_ticks = 30
	bloater.quick_kill_ticks = 60
	bloater.answer_cue = "Splits into two Gloamlings \u2014 chill it or finish it fast."
	bloater.placeholder_color = Color(0.30, 0.20, 0.36, 1.0)
	defs[BLOATER] = bloater

	# Spitter class (PLAN.md §2.6): a slow, rubbery-capped mushroom (Tough in
	# HP, unarmored) that stops out of melee reach and lobs spore globs at the
	# rightmost non-hazard flora in its lane, so a Bramble wall soaks the
	# globs and a shooter out-ranges it. It never bites and won't waste globs
	# on a Caltrop Creeper.
	var sporecap := EnemyDef.new()
	sporecap.id = SPORECAP
	sporecap.display_name = "Sporecap"
	sporecap.max_hp = 200
	sporecap.speed = 3
	sporecap.damage = 16
	sporecap.attack_interval_ticks = 60
	sporecap.armor = 0
	sporecap.behavior = &"spitter"
	sporecap.attack_range = 2200
	sporecap.answer_cue = "Stops out of reach and spits at your front flora \u2014 wall up; out-range it with shooters. Caltrops cut it too."
	sporecap.placeholder_color = Color(0.36, 0.22, 0.44, 1.0)
	defs[SPORECAP] = sporecap

	# Fortified class (PLAN.md §2.6): a slow stone-plated walker introduced in
	# the evening gardens. Thistles and Twinbells barely dent it; lobbed
	# Cinderbloom pods, the Heartroot beam and Dawnlance ignore its armor.
	var cairnback := EnemyDef.new()
	cairnback.id = CAIRNBACK
	cairnback.display_name = "Cairnback"
	cairnback.max_hp = 360
	cairnback.speed = 2
	cairnback.damage = 12
	cairnback.attack_interval_ticks = 40
	cairnback.armor = 7
	cairnback.behavior = &"walker"
	cairnback.answer_cue = "Fortified \u2014 thistles barely scratch it. Cinderbloom, Heartroot or Dawnlance ignore its armor."
	cairnback.placeholder_color = Color(0.36, 0.34, 0.44, 1.0)
	defs[CAIRNBACK] = cairnback

	var stag := EnemyDef.new()
	stag.id = ROOTBOUND_STAG
	stag.display_name = "The Rootbound Stag"
	stag.max_hp = 900
	stag.speed = 1
	stag.damage = 30
	stag.attack_interval_ticks = 45
	stag.armor = 8
	stag.behavior = &"charger"
	stag.charge_damage = 500
	stag.charge_speed = 12
	stag.charge_speed_p2 = 14
	stag.telegraph_ticks = 90
	stag.telegraph_ticks_p2 = 60
	stag.charge_cooldown_ticks = 420
	stag.charge_cooldown_ticks_p2 = 360
	stag.first_charge_ticks = 300
	stag.stagger_ticks = 150
	stag.summon_interval_ticks = 480
	stag.summon_kind = SKITTER
	stag.summon_count = 2
	stag.answer_cue = "Let its charge hit a wall, then strike the golden weak point."
	stag.placeholder_color = Color(0.16, 0.22, 0.18, 1.0)
	defs[ROOTBOUND_STAG] = stag

	return defs


static func abilities() -> Dictionary:
	return {
		"dawnlance": {
			"display_name": "Dawnlance",
			"description": "A piercing ray of dawn light sears every Gloam in one lane (150 damage, ignores armor).",
			"cooldown_ticks": 2700,   # 45 s
			"damage": 150,
			"ignores_armor": true,
		},
		"raincall": {
			"display_name": "Raincall",
			"description": "Gentle rain heals every flora for 35% of its max vitality and chills all Gloam for 4 s.",
			"cooldown_ticks": 3600,   # 60 s
			"heal_percent": 35,
			"chill_ticks": 240,
		},
	}


# ---------------------------------------------------------------------------
# Hearthgarden — Act I slice levels (biome 1)
# ---------------------------------------------------------------------------

const LEVEL_SEEDS: Dictionary = {
	LEVEL_1_1: 1101,
	LEVEL_1_2: 1202,
	LEVEL_1_3: 1303,
	LEVEL_1_4: 1404,
	LEVEL_1_5: 1505,
	LEVEL_1_6: 1606,
}


static func level_ids() -> Array[StringName]:
	return [LEVEL_1_1, LEVEL_1_2, LEVEL_1_3, LEVEL_1_4, LEVEL_1_5, LEVEL_1_6]


## Deterministic simulation seed used for normal play of a slice level.
## (Same seeds as the SliceBot balance baselines in the M2 content tests.)
static func level_seed(level_id: StringName) -> int:
	return int(LEVEL_SEEDS.get(level_id, 1101))


## The slice level following `level_id`, or &"" when it is the last one.
static func next_level_id(level_id: StringName) -> StringName:
	var ids: Array[StringName] = level_ids()
	var idx: int = ids.find(level_id)
	if idx >= 0 and idx + 1 < ids.size():
		return ids[idx + 1]
	return &""


## Full BattleSim config for a slice level (pass to BattleSim.new(seed, cfg)).
## Extra keys ("id", "name", "short_name", "index", "blurb", "terrain_rows",
## "dusk_tick", "deep_night_tick") are ignored by BattleSim and read by the UI.
static func level(level_id: StringName) -> Dictionary:
	match level_id:
		LEVEL_1_1:
			return _level_1_1()
		LEVEL_1_2:
			return _level_1_2()
		LEVEL_1_3:
			return _level_1_3()
		LEVEL_1_4:
			return _level_1_4()
		LEVEL_1_5:
			return _level_1_5()
		LEVEL_1_6:
			return _level_1_6()
		_:
			return {}


static func levels() -> Dictionary:
	var result: Dictionary = {}
	for id in level_ids():
		result[id] = level(id)
	return result


## Flora offered in a garden's briefing selection (the pool the 6 slots are
## filled from). Empty for unknown levels.
static func level_pool(level_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for raw_kind in (level(level_id).get("card_pool", []) as Array):
		out.append(StringName(str(raw_kind)))
	return out


## The garden's recommended six (briefing "Recommended" auto-fill, and the
## loadout tools/tests use when they start a level without a briefing).
static func default_loadout(level_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for raw_kind in (level(level_id).get("loadout", []) as Array):
		out.append(StringName(str(raw_kind)))
	return out


## Checks a player-chosen loadout for a garden. Returns &"" when valid: exactly
## LOADOUT_SLOTS distinct flora, every one of them in the garden's card pool.
## Otherwise &"unknown_level", &"not_a_list", &"not_in_pool", &"duplicate" or
## &"wrong_size".
static func loadout_rejection(level_id: StringName, chosen: Variant) -> StringName:
	var cfg: Dictionary = level(level_id)
	if cfg.is_empty():
		return &"unknown_level"
	if not (chosen is Array):
		return &"not_a_list"
	var pool: Array = cfg.get("card_pool", []) as Array
	var seen: Dictionary = {}
	for raw_kind in (chosen as Array):
		var kind: StringName = StringName(str(raw_kind))
		if not pool.has(kind):
			return &"not_in_pool"
		if seen.has(kind):
			return &"duplicate"
		seen[kind] = true
	if seen.size() != LOADOUT_SLOTS:
		return &"wrong_size"
	return &""


## The loadout a battle actually starts with: `chosen` when valid, otherwise
## the garden's recommended six.
static func resolve_loadout(level_id: StringName, chosen: Variant = []) -> Array[StringName]:
	if loadout_rejection(level_id, chosen) == &"":
		var picked: Array[StringName] = []
		for raw_kind in (chosen as Array):
			var kind: StringName = StringName(str(raw_kind))
			if not picked.has(kind):
				picked.append(kind)
		return picked
	return default_loadout(level_id)


## Gloam kinds that can appear in a garden, built from the level's wave data
## (never a hand-maintained per-level list) — the briefing's "possible
## enemies". Rows come back in the catalog's roster order (the order
## `enemy_defs()` declares them), so the same creature keeps its place on
## every garden's briefing.
static func enemy_kinds_for(level_id: StringName) -> Array[StringName]:
	var cfg: Dictionary = level(level_id)
	var present: Array[StringName] = []
	for wave_raw in (cfg.get("waves", []) as Array):
		var wave: Dictionary = wave_raw
		for spawn_raw in (wave.get("spawns", []) as Array):
			var spawn: Dictionary = spawn_raw
			var kind: StringName = StringName(str(spawn.get("kind", &"")))
			if kind != &"" and not present.has(kind):
				present.append(kind)
	var ordered: Array[StringName] = []
	var defs: Dictionary = cfg.get("enemy_defs", {}) as Dictionary
	for raw_kind in defs.keys():
		var kind: StringName = StringName(str(raw_kind))
		if present.has(kind):
			ordered.append(kind)
	# Defensive: a spawn kind without a def still gets its row.
	for kind in present:
		if not ordered.has(kind):
			ordered.append(kind)
	return ordered


## Enemy preview entries for the pre-battle briefing: one dictionary per Gloam
## kind that can appear in the garden, in roster order (`enemy_kinds_for`).
## Keys: kind, name, def (EnemyDef), badges (Array[String]), cue (String),
## toughness, damage, movement, flying.
static func enemy_preview(level_id: StringName) -> Array[Dictionary]:
	var cfg: Dictionary = level(level_id)
	var defs: Dictionary = cfg.get("enemy_defs", {}) as Dictionary
	var entries: Array[Dictionary] = []
	for kind in enemy_kinds_for(level_id):
		var def: EnemyDef = defs.get(kind, null) as EnemyDef
		var entry: Dictionary = {
			"kind": kind,
			"name": def.display_name if def != null else String(kind).capitalize(),
			"def": def,
			"badges": def.threat_badges() if def != null else ([] as Array[String]),
			"cue": def.default_answer_cue() if def != null else "",
			"toughness": def.toughness_class() if def != null else &"",
			"damage": def.damage_class() if def != null else &"",
			"movement": def.movement_type() if def != null else &"",
			"flying": def.flying if def != null else false,
		}
		entries.append(entry)
	return entries


static func _abilities_for(names: Array) -> Dictionary:
	var all: Dictionary = abilities()
	var picked: Dictionary = {}
	for raw_name in names:
		var key: String = str(raw_name)
		if all.has(key):
			picked[key] = all[key]
	return picked


static func _lumen(first: int, interval: int, ttl: int = 600) -> Dictionary:
	return {
		"lumen_enabled": true,
		"lumen_first_tick": first,
		"lumen_interval_ticks": interval,
		"lumen_ttl_ticks": ttl,
		"lumen_value": 25,
		"lumen_max_drops": 12,
	}


static func _level_1_1() -> Dictionary:
	var cfg: Dictionary = _lumen(120, 420)
	cfg.merge({
		"id": LEVEL_1_1,
		"index": "1-1",
		"short_name": "First Light",
		"name": "Hearthgarden 1-1 \u2014 First Light",
		"biome": "Hearthgarden",
		"theme": "meadow_morning",
		"time_label": "Morning",
		"blurb": "Morning over the old garden. Learn the soil, gather Lumen, and hold five lanes.",
		"starting_lumen": 150,
		# Day-time ladder 1/6: morning. The pool is exactly the six slots, so
		# the first briefing is a simple confirm of the recommended loadout.
		"card_pool": daylight_loadout(),
		"loadout": daylight_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE]),
		"terrain_rows": [
			".H.....P.",
			".......P.",
			"...S.....",
			"D.......P",
			"...H...P.",
		],
		"dusk_tick": 15600,        # 260 s
		"deep_night_tick": 18000,  # 300 s
		# Pacing (2026-12-18 rebalance): 40 s before the first wave, 3 Gloamlings
		# only, then ~45-50 s between waves so the opening economy can breathe.
		"waves": [
			{   # 40 s — three slow walkers, three lanes: room to plant a first row
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 300, "lane": 1, "kind": GLOAMLING},
					{"delay": 600, "lane": 3, "kind": GLOAMLING},
				],
			},
			{   # 85 s
				"start_tick": 5100,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 3, "kind": SKITTER},
					{"delay": 720, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1320, "lane": 2, "kind": SKITTER},
				],
			},
			{   # 130 s — first Gloam Moths: Twinbell's turn
				"start_tick": 7800,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 360, "lane": 2, "kind": GLOAMLING},
					{"delay": 600, "lane": 0, "kind": GLOAMLING},
					{"delay": 840, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1080, "lane": 4, "kind": GLOAMLING},
					{"delay": 1260, "lane": 2, "kind": SKITTER},
					{"delay": 1380, "lane": 1, "kind": SKITTER},
				],
			},
			{   # 175 s — first Barkback
				"start_tick": 10500,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 300, "lane": 1, "kind": GLOAMLING},
					{"delay": 600, "lane": 3, "kind": GLOAMLING},
					{"delay": 900, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 4, "kind": SKITTER},
					{"delay": 1320, "lane": 0, "kind": GLOAMLING},
					{"delay": 1440, "lane": 4, "kind": SKITTER},
					{"delay": 1560, "lane": 3, "kind": GLOAMLING},
					{"delay": 1680, "lane": 1, "kind": GLOAM_MOTH},
				],
			},
			{   # 220 s — ends shortly before Dusk
				"start_tick": 13200,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 2, "kind": GLOAMLING},
					{"delay": 720, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 960, "lane": 0, "kind": SKITTER},
					{"delay": 1080, "lane": 4, "kind": SKITTER},
					{"delay": 1260, "lane": 1, "kind": GLOAMLING},
					{"delay": 1380, "lane": 3, "kind": GLOAMLING},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1620, "lane": 2, "kind": SKITTER},
					{"delay": 1740, "lane": 0, "kind": GLOAMLING},
				],
			},
			{   # 270 s — Dusk
				"start_tick": 16200,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 240, "lane": 0, "kind": BARKBACK},
					{"delay": 480, "lane": 1, "kind": GLOAMLING},
					{"delay": 600, "lane": 2, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 840, "lane": 4, "kind": GLOAMLING},
					{"delay": 960, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1020, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1080, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 2, "kind": SKITTER},
					{"delay": 1440, "lane": 4, "kind": SKITTER},
					{"delay": 1560, "lane": 0, "kind": GLOAMLING},
				],
			},
			{   # 320 s — final wave, always at Deep Night
				"start_tick": 19200,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 0, "lane": 3, "kind": BARKBACK},
					{"delay": 120, "lane": 0, "kind": GLOAMLING},
					{"delay": 240, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 4, "kind": GLOAMLING},
					{"delay": 480, "lane": 2, "kind": GLOAMLING},
					{"delay": 600, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 660, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 720, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 780, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 900, "lane": 1, "kind": SKITTER},
					{"delay": 960, "lane": 2, "kind": SKITTER},
					{"delay": 1020, "lane": 3, "kind": SKITTER},
					{"delay": 1100, "lane": 2, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": GLOAMLING},
					{"delay": 1300, "lane": 2, "kind": BARKBACK},
					{"delay": 1380, "lane": 4, "kind": SKITTER},
				],
			},
		],
	}, true)
	return cfg


static func _level_1_2() -> Dictionary:
	var cfg: Dictionary = _lumen(120, 420)
	cfg.merge({
		"id": LEVEL_1_2,
		"index": "1-2",
		"short_name": "Root and Bramble",
		"name": "Hearthgarden 1-2 \u2014 Root and Bramble",
		"biome": "Hearthgarden",
		"theme": "terrace_noon",
		"time_label": "High Noon",
		"blurb": "Burrowers dig beneath your walls and Bloaters split when slain. Thorns, frost and rain keep the lanes honest.",
		"starting_lumen": 175,
		# Day-time ladder 2/6: high noon. The pool adds Caltrop Creeper as the
		# first real choice (7 cards for 6 slots); recommended stays the
		# daylight six.
		"card_pool": [LANTERNBUD, THISTLE_SLINGER, BRAMBLE_BULWARK, CINDERBLOOM, FROSTFERN, TWINBELL, CALTROP_CREEPER],
		"loadout": daylight_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE, RAINCALL]),
		"terrain_rows": [
			".H.....P.",
			".....P...",
			"..S...P..",
			"D..H.....",
			"....P...P",
		],
		"dusk_tick": 16800,        # 280 s
		"deep_night_tick": 19200,  # 320 s
		# Pacing (2026-12-18 rebalance): 40 s opening, 4 ground Gloamlings only,
		# then ~50 s between waves; Burrowers arrive in wave 2 at ~92 s.
		"waves": [
			{   # 40 s
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 3, "kind": GLOAMLING},
					{"delay": 720, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
				],
			},
			{   # 90 s — first Gloam Moth; first Burrower lands at ~107 s
				"start_tick": 5400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 360, "lane": 2, "kind": GLOAMLING},
					{"delay": 720, "lane": 0, "kind": GLOAMLING},
					{"delay": 1020, "lane": 3, "kind": BURROWER},
					{"delay": 1320, "lane": 2, "kind": SKITTER},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
				],
			},
			{   # 140 s — first Bloaters
				"start_tick": 8400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BLOATER},
					{"delay": 360, "lane": 1, "kind": GLOAMLING},
					{"delay": 660, "lane": 3, "kind": GLOAMLING},
					{"delay": 960, "lane": 1, "kind": BURROWER},
					{"delay": 1200, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 4, "kind": SKITTER},
					{"delay": 1620, "lane": 0, "kind": GLOAMLING},
				],
			},
			{   # 190 s
				"start_tick": 11400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 360, "lane": 3, "kind": BLOATER},
					{"delay": 720, "lane": 1, "kind": GLOAMLING},
					{"delay": 900, "lane": 4, "kind": GLOAMLING},
					{"delay": 1080, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1200, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": SKITTER},
					{"delay": 1500, "lane": 3, "kind": SKITTER},
					{"delay": 1680, "lane": 4, "kind": BURROWER},
				],
			},
			{   # 240 s — ends shortly before Dusk
				"start_tick": 14400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BURROWER},
					{"delay": 180, "lane": 1, "kind": BURROWER},
					{"delay": 420, "lane": 4, "kind": BLOATER},
					{"delay": 720, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 1, "kind": GLOAMLING},
					{"delay": 1080, "lane": 2, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": GLOAMLING},
					{"delay": 1320, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 1, "kind": SKITTER},
					{"delay": 1680, "lane": 4, "kind": SKITTER},
				],
			},
			{   # 290 s — Dusk
				"start_tick": 17400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 2, "kind": BLOATER},
					{"delay": 720, "lane": 0, "kind": GLOAMLING},
					{"delay": 840, "lane": 4, "kind": GLOAMLING},
					{"delay": 1020, "lane": 3, "kind": BURROWER},
					{"delay": 1200, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1620, "lane": 2, "kind": SKITTER},
					{"delay": 1740, "lane": 4, "kind": SKITTER},
					{"delay": 1860, "lane": 2, "kind": GLOAMLING},
				],
			},
			{   # 340 s — final wave at Deep Night
				"start_tick": 20400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 1, "kind": BLOATER},
					{"delay": 240, "lane": 3, "kind": BLOATER},
					{"delay": 360, "lane": 0, "kind": BURROWER},
					{"delay": 420, "lane": 4, "kind": BURROWER},
					{"delay": 600, "lane": 1, "kind": GLOAMLING},
					{"delay": 660, "lane": 2, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 840, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 4, "kind": GLOAMLING},
					{"delay": 1000, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1050, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1100, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1150, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1200, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1300, "lane": 1, "kind": SKITTER},
					{"delay": 1360, "lane": 3, "kind": SKITTER},
					{"delay": 1480, "lane": 2, "kind": GLOAMLING},
					{"delay": 1560, "lane": 2, "kind": GLOAMLING},
				],
			},
		],
	}, true)
	return cfg


static func _level_1_3() -> Dictionary:
	var cfg: Dictionary = _lumen(150, 420)
	cfg.merge({
		"id": LEVEL_1_3,
		"index": "1-3",
		"short_name": "The Rootbound Stag",
		"name": "Hearthgarden 1-3 \u2014 The Rootbound Stag",
		"biome": "Hearthgarden",
		"theme": "grove_afternoon",
		"time_label": "Afternoon",
		"blurb": "Afternoon sun dapples the grove. Heartroot answers the moon, and when night falls deepest the Rootbound Stag charges \u2014 stagger it, then strike the weak point.",
		"starting_lumen": 200,
		# Day-time ladder 3/6: afternoon. Full pool of 8 for 6 slots; the
		# recommended six swap Frostfern for Heartroot.
		"card_pool": full_loadout(),
		"loadout": core_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE, RAINCALL]),
		"terrain_rows": [
			".H.....P.",
			"..P....P.",
			"...S.....",
			"D.H....P.",
			"....P..H.",
		],
		"dusk_tick": 17400,        # 290 s
		"deep_night_tick": 20700,  # 345 s
		# Pacing (2026-12-18 rebalance): 40 s opening with 3 Gloamlings, then
		# ~50-60 s gaps; Dusk falls before wave 6, Deep Night before wave 7.
		"waves": [
			{   # 40 s
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 420, "lane": 1, "kind": GLOAMLING},
					{"delay": 840, "lane": 3, "kind": GLOAMLING},
				],
			},
			{   # 90 s — first Burrower
				"start_tick": 5400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BURROWER},
					{"delay": 420, "lane": 1, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1320, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 2, "kind": SKITTER},
				],
			},
			{   # 145 s — first Bloaters
				"start_tick": 8700,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BLOATER},
					{"delay": 420, "lane": 3, "kind": BLOATER},
					{"delay": 840, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1260, "lane": 4, "kind": BURROWER},
					{"delay": 1440, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 1, "kind": SKITTER},
				],
			},
			{   # 200 s
				"start_tick": 12000,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 300, "lane": 0, "kind": BARKBACK},
					{"delay": 600, "lane": 1, "kind": BLOATER},
					{"delay": 900, "lane": 3, "kind": GLOAMLING},
					{"delay": 1080, "lane": 4, "kind": GLOAMLING},
					{"delay": 1260, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 2, "kind": BURROWER},
					{"delay": 1860, "lane": 0, "kind": SKITTER},
				],
			},
			{   # 250 s — ends shortly before Dusk
				"start_tick": 15000,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BURROWER},
					{"delay": 180, "lane": 3, "kind": BURROWER},
					{"delay": 420, "lane": 2, "kind": BLOATER},
					{"delay": 720, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 1, "kind": GLOAMLING},
					{"delay": 1080, "lane": 2, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": GLOAMLING},
					{"delay": 1320, "lane": 4, "kind": GLOAMLING},
					{"delay": 1500, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1620, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1800, "lane": 2, "kind": SKITTER},
					{"delay": 1920, "lane": 3, "kind": SKITTER},
				],
			},
			{   # 300 s — Dusk
				"start_tick": 18000,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 0, "kind": BLOATER},
					{"delay": 600, "lane": 4, "kind": BLOATER},
					{"delay": 720, "lane": 2, "kind": GLOAMLING},
					{"delay": 900, "lane": 1, "kind": GLOAMLING},
					{"delay": 1080, "lane": 2, "kind": BURROWER},
					{"delay": 1260, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 1, "kind": SKITTER},
					{"delay": 1740, "lane": 3, "kind": SKITTER},
					{"delay": 1860, "lane": 2, "kind": GLOAMLING},
					{"delay": 1980, "lane": 4, "kind": GLOAMLING},
				],
			},
			{   # 350 s — Deep Night
				"start_tick": 21000,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 0, "kind": BARKBACK},
					{"delay": 240, "lane": 4, "kind": BARKBACK},
					{"delay": 360, "lane": 1, "kind": BLOATER},
					{"delay": 480, "lane": 3, "kind": BLOATER},
					{"delay": 600, "lane": 1, "kind": BURROWER},
					{"delay": 660, "lane": 3, "kind": BURROWER},
					{"delay": 780, "lane": 0, "kind": GLOAMLING},
					{"delay": 840, "lane": 1, "kind": GLOAMLING},
					{"delay": 900, "lane": 2, "kind": GLOAMLING},
					{"delay": 960, "lane": 3, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1140, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1200, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": SKITTER},
					{"delay": 1460, "lane": 4, "kind": SKITTER},
					{"delay": 1560, "lane": 2, "kind": GLOAMLING},
					{"delay": 1640, "lane": 3, "kind": GLOAMLING},
				],
			},
			{   # 390 s — The Rootbound Stag, at Deep Night
				"start_tick": 23400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": ROOTBOUND_STAG},
					{"delay": 300, "lane": 1, "kind": GLOAMLING},
					{"delay": 420, "lane": 3, "kind": GLOAMLING},
					{"delay": 600, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 660, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 840, "lane": 1, "kind": SKITTER},
					{"delay": 900, "lane": 3, "kind": SKITTER},
					{"delay": 1200, "lane": 2, "kind": GLOAMLING},
					{"delay": 1500, "lane": 3, "kind": BLOATER},
					{"delay": 1800, "lane": 1, "kind": GLOAMLING},
					{"delay": 1900, "lane": 3, "kind": GLOAMLING},
					{"delay": 2100, "lane": 4, "kind": SKITTER},
				],
			},
		],
	}, true)
	return cfg


static func _level_1_4() -> Dictionary:
	var cfg: Dictionary = _lumen(150, 420)
	cfg.merge({
		"id": LEVEL_1_4,
		"index": "1-4",
		"short_name": "Lilypond Crossing",
		"name": "Hearthgarden 1-4 \u2014 Lilypond Crossing",
		"biome": "Hearthgarden",
		"theme": "pond_golden",
		"time_label": "Golden Hour",
		"blurb": "Golden hour turns the lilyponds to amber. Burrowers circle the water while Gloam Moths ride the warm air.",
		"starting_lumen": 225,
		# Day-time ladder 4/6: golden hour.
		"card_pool": full_loadout(),
		"loadout": core_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE, RAINCALL]),
		"terrain_rows": [
			".P..H..P.",
			"P...P....",
			"..P.S..P.",
			"D..P...P.",
			".P..H..P.",
		],
		"dusk_tick": 17100,        # 285 s
		"deep_night_tick": 20100,  # 335 s
		# Pacing: 40 s opener with 4 Gloamlings, ~50 s between waves; Dusk falls
		# before wave 6, Deep Night before wave 7.
		"waves": [
			{   # 40 s
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 3, "kind": GLOAMLING},
					{"delay": 720, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
				],
			},
			{   # 90 s — first Gloam Moths and Burrower
				"start_tick": 5400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 300, "lane": 2, "kind": GLOAMLING},
					{"delay": 600, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 3, "kind": BURROWER},
					{"delay": 1200, "lane": 2, "kind": SKITTER},
					{"delay": 1380, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 1, "kind": GLOAMLING},
				],
			},
			{   # 140 s — first Bloaters
				"start_tick": 8400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BLOATER},
					{"delay": 300, "lane": 1, "kind": GLOAMLING},
					{"delay": 540, "lane": 3, "kind": GLOAMLING},
					{"delay": 780, "lane": 1, "kind": BURROWER},
					{"delay": 1020, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1080, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 4, "kind": SKITTER},
					{"delay": 1440, "lane": 0, "kind": GLOAMLING},
					{"delay": 1620, "lane": 4, "kind": BLOATER},
					{"delay": 1800, "lane": 2, "kind": GLOAMLING},
				],
			},
			{   # 190 s
				"start_tick": 11400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 300, "lane": 3, "kind": BLOATER},
					{"delay": 540, "lane": 1, "kind": GLOAMLING},
					{"delay": 720, "lane": 4, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 960, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1020, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1200, "lane": 2, "kind": SKITTER},
					{"delay": 1320, "lane": 3, "kind": SKITTER},
					{"delay": 1500, "lane": 4, "kind": BURROWER},
					{"delay": 1680, "lane": 1, "kind": GLOAMLING},
					{"delay": 1800, "lane": 2, "kind": GLOAMLING},
				],
			},
			{   # 240 s — ends shortly before Dusk; first Sporecaps (Spitter)
				"start_tick": 14400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BURROWER},
					{"delay": 180, "lane": 1, "kind": BURROWER},
					{"delay": 420, "lane": 4, "kind": BLOATER},
					{"delay": 600, "lane": 4, "kind": SPORECAP},
					{"delay": 660, "lane": 0, "kind": GLOAMLING},
					{"delay": 780, "lane": 0, "kind": SPORECAP},
					{"delay": 780, "lane": 1, "kind": GLOAMLING},
					{"delay": 900, "lane": 1, "kind": SPORECAP},
					{"delay": 900, "lane": 2, "kind": GLOAMLING},
					{"delay": 1020, "lane": 2, "kind": SPORECAP},
					{"delay": 1020, "lane": 3, "kind": GLOAMLING},
					{"delay": 1140, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 3, "kind": SPORECAP},
					{"delay": 1200, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 2, "kind": SKITTER},
					{"delay": 1620, "lane": 4, "kind": SKITTER},
					{"delay": 1800, "lane": 0, "kind": BARKBACK},
					{"delay": 1920, "lane": 3, "kind": GLOAMLING},
				],
			},
			{   # 290 s — Dusk
				"start_tick": 17400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 2, "kind": BLOATER},
					{"delay": 660, "lane": 0, "kind": BLOATER},
					{"delay": 780, "lane": 0, "kind": SPORECAP},
					{"delay": 840, "lane": 2, "kind": GLOAMLING},
					{"delay": 960, "lane": 2, "kind": SPORECAP},
					{"delay": 960, "lane": 4, "kind": GLOAMLING},
					{"delay": 1080, "lane": 2, "kind": BURROWER},
					{"delay": 1080, "lane": 4, "kind": SPORECAP},
					{"delay": 1200, "lane": 3, "kind": SPORECAP},
					{"delay": 1260, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 1, "kind": SKITTER},
					{"delay": 1740, "lane": 3, "kind": SKITTER},
					{"delay": 1860, "lane": 2, "kind": GLOAMLING},
					{"delay": 1980, "lane": 4, "kind": GLOAMLING},
				],
			},
			{   # 340 s — Deep Night
				"start_tick": 20400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 0, "kind": BARKBACK},
					{"delay": 240, "lane": 4, "kind": BARKBACK},
					{"delay": 360, "lane": 1, "kind": BLOATER},
					{"delay": 480, "lane": 3, "kind": BLOATER},
					{"delay": 600, "lane": 1, "kind": BURROWER},
					{"delay": 660, "lane": 3, "kind": BURROWER},
					{"delay": 780, "lane": 0, "kind": GLOAMLING},
					{"delay": 840, "lane": 1, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": SPORECAP},
					{"delay": 900, "lane": 2, "kind": GLOAMLING},
					{"delay": 960, "lane": 1, "kind": SPORECAP},
					{"delay": 960, "lane": 3, "kind": GLOAMLING},
					{"delay": 1020, "lane": 2, "kind": SPORECAP},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1080, "lane": 3, "kind": SPORECAP},
					{"delay": 1140, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 4, "kind": SPORECAP},
					{"delay": 1200, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": SKITTER},
					{"delay": 1440, "lane": 4, "kind": SKITTER},
					{"delay": 1560, "lane": 2, "kind": GLOAMLING},
				],
			},
			{   # 390 s — final wave, always at Deep Night
				"start_tick": 23400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 1, "kind": BARKBACK},
					{"delay": 300, "lane": 3, "kind": BLOATER},
					{"delay": 420, "lane": 0, "kind": BLOATER},
					{"delay": 540, "lane": 4, "kind": BURROWER},
					{"delay": 600, "lane": 1, "kind": BURROWER},
					{"delay": 720, "lane": 1, "kind": SPORECAP},
					{"delay": 720, "lane": 2, "kind": GLOAMLING},
					{"delay": 780, "lane": 0, "kind": GLOAMLING},
					{"delay": 840, "lane": 2, "kind": SPORECAP},
					{"delay": 840, "lane": 4, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": SPORECAP},
					{"delay": 960, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 960, "lane": 4, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1080, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 2, "kind": SKITTER},
					{"delay": 1320, "lane": 3, "kind": SKITTER},
					{"delay": 1380, "lane": 3, "kind": SPORECAP},
					{"delay": 1440, "lane": 2, "kind": GLOAMLING},
				],
			},
		],
	}, true)
	return cfg


static func _level_1_5() -> Dictionary:
	var cfg: Dictionary = _lumen(150, 420)
	cfg.merge({
		"id": LEVEL_1_5,
		"index": "1-5",
		"short_name": "Ember Orchard",
		"name": "Hearthgarden 1-5 \u2014 Ember Orchard",
		"biome": "Hearthgarden",
		"theme": "orchard_evening",
		"time_label": "Evening",
		"blurb": "The orchard glows amber as evening settles in. Swarms come thick and fast \u2014 let thorns and frost do the quiet work.",
		"starting_lumen": 250,
		# Day-time ladder 5/6: evening.
		"card_pool": full_loadout(),
		"loadout": core_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE, RAINCALL]),
		"terrain_rows": [
			"H...S...P",
			"..P...H..",
			".S...P...",
			"D....S..P",
			"..H...P..",
		],
		"dusk_tick": 17100,        # 285 s
		"deep_night_tick": 20400,  # 340 s
		# Pacing: 40 s opener with 4 Gloamlings, ~50 s between waves; Dusk falls
		# before wave 6, Deep Night before wave 7.
		"waves": [
			{   # 40 s
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 1, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 1080, "lane": 4, "kind": GLOAMLING},
				],
			},
			{   # 90 s
				"start_tick": 5400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": SKITTER},
					{"delay": 240, "lane": 3, "kind": GLOAMLING},
					{"delay": 480, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 720, "lane": 0, "kind": GLOAMLING},
					{"delay": 960, "lane": 4, "kind": BURROWER},
					{"delay": 1200, "lane": 2, "kind": SKITTER},
					{"delay": 1440, "lane": 3, "kind": GLOAM_MOTH},
				],
			},
			{   # 140 s — first Bloaters
				"start_tick": 8400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BLOATER},
					{"delay": 300, "lane": 0, "kind": BLOATER},
					{"delay": 540, "lane": 1, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 900, "lane": 4, "kind": BURROWER},
					{"delay": 1080, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 3, "kind": SKITTER},
					{"delay": 1440, "lane": 4, "kind": SKITTER},
					{"delay": 1620, "lane": 2, "kind": GLOAMLING},
				],
			},
			{   # 190 s
				"start_tick": 11400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 240, "lane": 4, "kind": BARKBACK},
					{"delay": 480, "lane": 1, "kind": BLOATER},
					{"delay": 720, "lane": 2, "kind": BURROWER},
					{"delay": 900, "lane": 0, "kind": GLOAMLING},
					{"delay": 1020, "lane": 1, "kind": GLOAMLING},
					{"delay": 1140, "lane": 3, "kind": GLOAMLING},
					{"delay": 1260, "lane": 4, "kind": GLOAMLING},
					{"delay": 1380, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 2, "kind": SKITTER},
					{"delay": 1800, "lane": 3, "kind": SKITTER},
				],
			},
			{   # 240 s — ends shortly before Dusk
				"start_tick": 14400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BURROWER},
					{"delay": 180, "lane": 3, "kind": BURROWER},
					{"delay": 420, "lane": 2, "kind": BLOATER},
					{"delay": 600, "lane": 0, "kind": BLOATER},
					{"delay": 780, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": SPORECAP},
					{"delay": 900, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 1, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": GLOAMLING},
					{"delay": 1140, "lane": 2, "kind": SPORECAP},
					{"delay": 1140, "lane": 3, "kind": GLOAMLING},
					{"delay": 1260, "lane": 3, "kind": SPORECAP},
					{"delay": 1260, "lane": 4, "kind": GLOAMLING},
					{"delay": 1380, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 4, "kind": SPORECAP},
					{"delay": 1440, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 2, "kind": SKITTER},
					{"delay": 1800, "lane": 4, "kind": SKITTER},
					{"delay": 1980, "lane": 2, "kind": BARKBACK},
					{"delay": 2100, "lane": 3, "kind": CAIRNBACK},   # first Cairnback: Fortified
				],
			},
			{   # 290 s — Dusk
				"start_tick": 17400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 2, "kind": BLOATER},
					{"delay": 660, "lane": 4, "kind": BLOATER},
					{"delay": 780, "lane": 4, "kind": SPORECAP},
					{"delay": 840, "lane": 0, "kind": BURROWER},
					{"delay": 960, "lane": 0, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": BURROWER},
					{"delay": 1140, "lane": 2, "kind": SPORECAP},
					{"delay": 1200, "lane": 1, "kind": GLOAMLING},
					{"delay": 1260, "lane": 2, "kind": GLOAMLING},
					{"delay": 1320, "lane": 1, "kind": SPORECAP},
					{"delay": 1320, "lane": 3, "kind": GLOAMLING},
					{"delay": 1440, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 3, "kind": SPORECAP},
					{"delay": 1500, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1620, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1860, "lane": 1, "kind": SKITTER},
					{"delay": 1920, "lane": 3, "kind": SKITTER},
					{"delay": 2040, "lane": 4, "kind": GLOAMLING},
					{"delay": 2160, "lane": 0, "kind": CAIRNBACK},
				],
			},
			{   # 340 s — Deep Night
				"start_tick": 20400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 0, "kind": BARKBACK},
					{"delay": 240, "lane": 4, "kind": BARKBACK},
					{"delay": 420, "lane": 1, "kind": BLOATER},
					{"delay": 540, "lane": 3, "kind": BLOATER},
					{"delay": 660, "lane": 1, "kind": BURROWER},
					{"delay": 720, "lane": 3, "kind": BURROWER},
					{"delay": 900, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": SPORECAP},
					{"delay": 960, "lane": 1, "kind": GLOAMLING},
					{"delay": 960, "lane": 1, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": GLOAMLING},
					{"delay": 1020, "lane": 2, "kind": SPORECAP},
					{"delay": 1080, "lane": 3, "kind": GLOAMLING},
					{"delay": 1080, "lane": 3, "kind": SPORECAP},
					{"delay": 1140, "lane": 4, "kind": GLOAMLING},
					{"delay": 1140, "lane": 4, "kind": SPORECAP},
					{"delay": 1260, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1440, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 2, "kind": SKITTER},
					{"delay": 1620, "lane": 4, "kind": SKITTER},
					{"delay": 1740, "lane": 2, "kind": GLOAMLING},
					{"delay": 1800, "lane": 3, "kind": GLOAMLING},
					{"delay": 1920, "lane": 4, "kind": CAIRNBACK},
				],
			},
			{   # 390 s — final wave, always at Deep Night
				"start_tick": 23400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 0, "kind": BLOATER},
					{"delay": 600, "lane": 4, "kind": BLOATER},
					{"delay": 720, "lane": 1, "kind": BURROWER},
					{"delay": 780, "lane": 3, "kind": BURROWER},
					{"delay": 840, "lane": 1, "kind": SPORECAP},
					{"delay": 900, "lane": 2, "kind": GLOAMLING},
					{"delay": 900, "lane": 3, "kind": SPORECAP},
					{"delay": 960, "lane": 0, "kind": GLOAMLING},
					{"delay": 1020, "lane": 2, "kind": SPORECAP},
					{"delay": 1020, "lane": 4, "kind": GLOAMLING},
					{"delay": 1080, "lane": 0, "kind": SPORECAP},
					{"delay": 1140, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1140, "lane": 4, "kind": SPORECAP},
					{"delay": 1200, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1320, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 0, "kind": SKITTER},
					{"delay": 1560, "lane": 4, "kind": SKITTER},
					{"delay": 1680, "lane": 2, "kind": GLOAMLING},
					{"delay": 2100, "lane": 0, "kind": CAIRNBACK},
					{"delay": 2160, "lane": 4, "kind": CAIRNBACK},
				],
			},
		],
	}, true)
	return cfg


static func _level_1_6() -> Dictionary:
	var cfg: Dictionary = _lumen(150, 420)
	cfg.merge({
		"id": LEVEL_1_6,
		"index": "1-6",
		"short_name": "Heartwood Midnight",
		"name": "Hearthgarden 1-6 \u2014 Heartwood Midnight",
		"biome": "Hearthgarden",
		"theme": "heartwood_night",
		"time_label": "Midnight",
		"blurb": "Every Gloam kind marches on the midnight garden \u2014 and the Rootbound Stag returns for the last dance.",
		"starting_lumen": 275,
		# Day-time ladder 6/6: midnight.
		"card_pool": full_loadout(),
		"loadout": core_loadout(),
		"flora_defs": flora_defs(),
		"enemy_defs": enemy_defs(),
		"abilities": _abilities_for([DAWNLANCE, RAINCALL]),
		"terrain_rows": [
			"H..P.S...",
			".P....H.P",
			"..S..P...",
			"D.P...P..",
			".H...P..P",
		],
		"dusk_tick": 16800,        # 280 s
		"deep_night_tick": 20400,  # 340 s
		# Pacing: 40 s opener with 4 spawns, ~50 s between waves; Dusk falls
		# before wave 6, Deep Night before wave 7, the Stag leads wave 8.
		"waves": [
			{   # 40 s
				"start_tick": 2400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": GLOAMLING},
					{"delay": 360, "lane": 1, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": GLOAMLING},
					{"delay": 1020, "lane": 4, "kind": SKITTER},
				],
			},
			{   # 90 s
				"start_tick": 5400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 360, "lane": 2, "kind": GLOAMLING},
					{"delay": 720, "lane": 3, "kind": BURROWER},
					{"delay": 1020, "lane": 0, "kind": GLOAMLING},
					{"delay": 1260, "lane": 2, "kind": SKITTER},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
				],
			},
			{   # 140 s — first Bloaters
				"start_tick": 8400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BLOATER},
					{"delay": 360, "lane": 0, "kind": BLOATER},
					{"delay": 720, "lane": 1, "kind": BURROWER},
					{"delay": 960, "lane": 3, "kind": GLOAMLING},
					{"delay": 1140, "lane": 4, "kind": GLOAMLING},
					{"delay": 1320, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 2, "kind": SKITTER},
					{"delay": 1740, "lane": 0, "kind": GLOAMLING},
				],
			},
			{   # 190 s
				"start_tick": 11400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 300, "lane": 3, "kind": BLOATER},
					{"delay": 540, "lane": 1, "kind": BLOATER},
					{"delay": 780, "lane": 4, "kind": BURROWER},
					{"delay": 1020, "lane": 0, "kind": GLOAMLING},
					{"delay": 1080, "lane": 1, "kind": GLOAMLING},
					{"delay": 1140, "lane": 2, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": GLOAMLING},
					{"delay": 1260, "lane": 4, "kind": GLOAMLING},
					{"delay": 1440, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 2, "kind": SKITTER},
				],
			},
			{   # 240 s — ends shortly before Dusk; first Sporecaps (Spitter)
				"start_tick": 14400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BURROWER},
					{"delay": 180, "lane": 4, "kind": BURROWER},
					{"delay": 420, "lane": 1, "kind": BLOATER},
					{"delay": 600, "lane": 3, "kind": BLOATER},
					{"delay": 780, "lane": 0, "kind": GLOAMLING},
					{"delay": 900, "lane": 0, "kind": SPORECAP},
					{"delay": 900, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 1, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": GLOAMLING},
					{"delay": 1140, "lane": 2, "kind": SPORECAP},
					{"delay": 1140, "lane": 3, "kind": GLOAMLING},
					{"delay": 1260, "lane": 3, "kind": SPORECAP},
					{"delay": 1260, "lane": 4, "kind": GLOAMLING},
					{"delay": 1380, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 4, "kind": SPORECAP},
					{"delay": 1440, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1620, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1800, "lane": 2, "kind": SKITTER},
					{"delay": 1920, "lane": 3, "kind": SKITTER},
					{"delay": 2100, "lane": 3, "kind": CAIRNBACK},   # first Cairnback: Fortified
				],
			},
			{   # 290 s — Dusk
				"start_tick": 17400,
				"spawns": [
					{"delay": 0, "lane": 1, "kind": BARKBACK},
					{"delay": 240, "lane": 3, "kind": BARKBACK},
					{"delay": 480, "lane": 0, "kind": BLOATER},
					{"delay": 600, "lane": 2, "kind": BLOATER},
					{"delay": 720, "lane": 4, "kind": BLOATER},
					{"delay": 900, "lane": 1, "kind": BURROWER},
					{"delay": 1020, "lane": 1, "kind": SPORECAP},
					{"delay": 1020, "lane": 3, "kind": BURROWER},
					{"delay": 1140, "lane": 3, "kind": SPORECAP},
					{"delay": 1200, "lane": 2, "kind": GLOAMLING},
					{"delay": 1260, "lane": 2, "kind": SPORECAP},
					{"delay": 1320, "lane": 0, "kind": GLOAMLING},
					{"delay": 1440, "lane": 0, "kind": SPORECAP},
					{"delay": 1440, "lane": 4, "kind": GLOAMLING},
					{"delay": 1500, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1560, "lane": 4, "kind": SPORECAP},
					{"delay": 1620, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1680, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1740, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 1920, "lane": 1, "kind": SKITTER},
					{"delay": 1980, "lane": 3, "kind": SKITTER},
					{"delay": 2100, "lane": 2, "kind": GLOAMLING},
					{"delay": 2220, "lane": 4, "kind": CAIRNBACK},
				],
			},
			{   # 340 s — Deep Night
				"start_tick": 20400,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": BARKBACK},
					{"delay": 120, "lane": 0, "kind": BARKBACK},
					{"delay": 240, "lane": 4, "kind": BARKBACK},
					{"delay": 420, "lane": 1, "kind": BLOATER},
					{"delay": 540, "lane": 3, "kind": BLOATER},
					{"delay": 660, "lane": 1, "kind": BURROWER},
					{"delay": 780, "lane": 3, "kind": BURROWER},
					{"delay": 900, "lane": 0, "kind": GLOAMLING},
					{"delay": 960, "lane": 1, "kind": GLOAMLING},
					{"delay": 1020, "lane": 0, "kind": SPORECAP},
					{"delay": 1020, "lane": 2, "kind": GLOAMLING},
					{"delay": 1080, "lane": 1, "kind": SPORECAP},
					{"delay": 1080, "lane": 3, "kind": GLOAMLING},
					{"delay": 1140, "lane": 2, "kind": SPORECAP},
					{"delay": 1140, "lane": 4, "kind": GLOAMLING},
					{"delay": 1200, "lane": 3, "kind": SPORECAP},
					{"delay": 1260, "lane": 1, "kind": GLOAM_MOTH},
					{"delay": 1260, "lane": 4, "kind": SPORECAP},
					{"delay": 1320, "lane": 2, "kind": GLOAM_MOTH},
					{"delay": 1380, "lane": 3, "kind": GLOAM_MOTH},
					{"delay": 1500, "lane": 2, "kind": SKITTER},
					{"delay": 1620, "lane": 4, "kind": SKITTER},
					{"delay": 1740, "lane": 2, "kind": GLOAMLING},
					{"delay": 1860, "lane": 0, "kind": CAIRNBACK},
				],
			},
			{   # 400 s — The Rootbound Stag leads the final wave at Deep Night
				"start_tick": 24000,
				"spawns": [
					{"delay": 0, "lane": 2, "kind": ROOTBOUND_STAG},
					{"delay": 300, "lane": 1, "kind": GLOAMLING},
					{"delay": 420, "lane": 3, "kind": GLOAMLING},
					{"delay": 480, "lane": 1, "kind": SPORECAP},
					{"delay": 600, "lane": 0, "kind": GLOAM_MOTH},
					{"delay": 600, "lane": 3, "kind": SPORECAP},
					{"delay": 660, "lane": 4, "kind": GLOAM_MOTH},
					{"delay": 840, "lane": 1, "kind": SKITTER},
					{"delay": 900, "lane": 3, "kind": SKITTER},
					{"delay": 1200, "lane": 4, "kind": BLOATER},
					{"delay": 1320, "lane": 4, "kind": SPORECAP},
					{"delay": 1440, "lane": 2, "kind": GLOAMLING},
					{"delay": 1500, "lane": 0, "kind": BURROWER},
					{"delay": 1620, "lane": 4, "kind": BURROWER},
					{"delay": 1500, "lane": 3, "kind": CAIRNBACK},
					{"delay": 1620, "lane": 2, "kind": SPORECAP},
					{"delay": 1680, "lane": 0, "kind": SPORECAP},
					{"delay": 1800, "lane": 1, "kind": GLOAMLING},
					{"delay": 1900, "lane": 3, "kind": GLOAMLING},
					{"delay": 2100, "lane": 0, "kind": SKITTER},
					{"delay": 2200, "lane": 4, "kind": CAIRNBACK},
				],
			},
		],
	}, true)
	return cfg
