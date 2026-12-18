class_name SimEnemy
extends RefCounted
## Pure-data enemy state. Movement, combat, and threshold logic live in BattleSim.

var id: int = 0
var kind: StringName = &"gloamling"
var lane: int = 0
var pos_x: int = 0  ## 1/1000 column units; decreases as the enemy advances
var hp: int = 0
var max_hp: int = 0
var speed: int = 0  ## 1/1000 column units per tick
var damage: int = 10
var attack_interval_ticks: int = 30
var attack_cooldown: int = 0  ## ticks remaining before the next bite is allowed
var armor: int = 0
var wave_index: int = 0       ## 0 = not part of a wave (raw spawn / tests)
var alive: bool = true

# --- M2 state ---
## Copied from the enemy definition at spawn: "walker", "flyer", "burrower",
## "bloater", or "charger" (mini-boss).
var behavior: StringName = &"walker"
var flying: bool = false
var spawn_tick: int = 0
var chill_ticks_left: int = 0   ## > 0 while chilled (slow 2/3)
var burrow_used: bool = false   ## burrower has already tunnelled under its first blocker

## Mini-boss ("charger") state machine.
const BOSS_WALK: int = 0
const BOSS_TELEGRAPH: int = 1
const BOSS_CHARGE: int = 2
const BOSS_STAGGERED: int = 3

var boss_state: int = BOSS_WALK  ## 0 walk, 1 telegraph, 2 charge, 3 staggered (weak point exposed)
var boss_phase: int = 1          ## 1 or 2 (phase 2 at <= half HP: faster charges + Skitter summons)
var boss_timer: int = 0          ## ticks until the next state change (charge wind-up / stagger recovery / cooldown)
var boss_summon_timer: int = 0   ## phase 2: ticks until the next Skitter summon
