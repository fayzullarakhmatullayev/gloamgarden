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

## "walker" (default), "flyer" (Gloam Moth), "burrower", "bloater", or
## "charger" (The Rootbound Stag mini-boss).
@export var behavior: StringName = &"walker"
@export var flying: bool = false         ## ignores blockers/hazards, pond slow, shade regen, ground chill pulses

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
