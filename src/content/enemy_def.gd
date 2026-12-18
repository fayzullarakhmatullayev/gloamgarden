class_name EnemyDef
extends Resource
## Data definition for one Gloam enemy archetype.

@export var id: StringName = &""
@export var display_name: String = ""
@export var max_hp: int = 100
@export var speed: int = 3               ## position units (1/1000 column) per tick
@export var damage: int = 10             ## damage per bite against flora
@export var attack_interval_ticks: int = 30
@export var armor: int = 0               ## flat reduction vs. non-armor-piercing direct hits (min 1 damage)
@export var placeholder_color: Color = Color(0.09, 0.07, 0.12, 1.0)

## "walker" (default), "flyer" (Gloam Moth), "burrower", "bloater",
## "spitter" (Sporecap: stops out of reach and spits), or "charger"
## (The Rootbound Stag mini-boss).
@export var behavior: StringName = &"walker"
@export var flying: bool = false         ## ignores blockers/hazards, pond slow, shade regen, ground chill pulses

# Spitter (behavior "spitter"): never bites; stops and spits at the rightmost
# non-hazard flora ahead of it in its lane once it is this close (1/1000 column
# units from the flora's plot center). 0 = melee (unused by other behaviours).
@export var attack_range: int = 0

# Bloater splitting (behavior "bloater")
@export var split_kind: StringName = &"gloamling"
@export var split_count: int = 2
@export var split_delay_ticks: int = 30   ## ticks between death and the children appearing
@export var quick_kill_ticks: int = 60    ## killed within this many ticks of spawning: no split

# Mini-boss charger (behavior "charger"); _p2 = values used in phase 2 (<= half HP)
@export var charge_damage: int = 0        ## damage dealt to the flora it stamps through
@export var charge_speed: int = 0         ## position units per tick while charging
@export var charge_speed_p2: int = 0
@export var telegraph_ticks: int = 0      ## wind-up before a charge (vulnerable to nothing special, just visible)
@export var telegraph_ticks_p2: int = 0
@export var charge_cooldown_ticks: int = 0  ## rest after a stagger before the next charge wind-up
@export var charge_cooldown_ticks_p2: int = 0
@export var first_charge_ticks: int = 0   ## ticks after spawning before the first charge wind-up
@export var stagger_ticks: int = 0        ## weak-point window after an impact
@export var summon_interval_ticks: int = 0  ## phase 2 only: ticks between Skitter summons
@export var summon_kind: StringName = &"skitter"
@export var summon_count: int = 0

## One-line answer cue shown on the briefing's enemy preview (PLAN.md §2.10).
## Data, not UI copy, so every new enemy ships with its own hint.
@export var answer_cue: String = ""


# ---------------------------------------------------------------------------
# Toughness / damage taxonomy (PLAN.md §2.6). The briefing's enemy preview
# shows these without any hand-maintained per-level list.
# ---------------------------------------------------------------------------

## Toughness class: &"light", &"standard", &"tough", &"fortified" or &"boss".
func toughness_class() -> StringName:
	if behavior == &"charger":
		return &"boss"
	if armor >= 6 and max_hp >= 320:
		return &"fortified"
	if armor >= 3 or max_hp >= 180:
		return &"tough"
	if max_hp <= 80:
		return &"light"
	return &"standard"


## Damage class: &"bite" (steady melee), &"spit" (ranged, attacks flora from
## a distance), &"siege" (boss-grade burst against blockers), or &"" when the
## creature never attacks (Gloam Moth).
func damage_class() -> StringName:
	if behavior == &"charger":
		return &"siege"
	if flying:
		return &""
	if behavior == &"spitter":
		return &"spit"
	return &"bite"


## Movement type: &"air", &"burrow" or &"ground".
func movement_type() -> StringName:
	if flying:
		return &"air"
	if behavior == &"burrower":
		return &"burrow"
	return &"ground"


## Short threat badges for the enemy preview, most defining first:
## Boss, Air / Ground, Fortified / Armored, Burrower, Splitter, Spitter
## (PLAN.md §2.10).
func threat_badges() -> Array[String]:
	var badges: Array[String] = []
	if behavior == &"charger":
		badges.append("Boss")
	if flying:
		badges.append("Air")
	else:
		badges.append("Ground")
	if behavior != &"charger":
		if armor >= 6 and max_hp >= 320:
			badges.append("Fortified")
		elif armor > 0:
			badges.append("Armored")
	if behavior == &"burrower":
		badges.append("Burrower")
	if behavior == &"bloater":
		badges.append("Splitter")
	if behavior == &"spitter":
		badges.append("Spitter")
	return badges


## Fallback cue when catalog data does not set `answer_cue`.
func default_answer_cue() -> String:
	if answer_cue != "":
		return answer_cue
	if behavior == &"charger":
		return "Let its charge hit a wall, then strike the golden weak point."
	if flying:
		return "Wing-marked flora (Twinbell, Heartroot) or Dawnlance hit flyers."
	if behavior == &"burrower":
		return "Stone directly left of a blocker stops the tunnel."
	if behavior == &"bloater":
		return "Chill it (Frostfern, Caltrop, Raincall) or finish it fast."
	if behavior == &"spitter":
		return "Stops out of reach and spits \u2014 wall up and out-range it with shooters."
	if armor >= 6 and max_hp >= 320:
		return "Too hard for thistles \u2014 Cinderbloom, Heartroot or Dawnlance ignore armor."
	if armor > 0:
		return "Cinderbloom, Heartroot or Dawnlance ignore its armor."
	if max_hp <= 80:
		return "Fast and fragile \u2014 a Thistle Slinger or Caltrop Creeper catches it."
	return "A Thistle Slinger behind a Bramble wall holds the lane."
