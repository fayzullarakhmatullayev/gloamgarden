class_name BattleSim
extends RefCounted
## Deterministic, headless battle simulation.
##
## The sim owns all gameplay state and advances in fixed 60 Hz ticks, driven
## only by `tick()` calls and queued commands. It never reads wall-clock time,
## input devices, scene nodes, engine physics, or unseeded randomness.
## See docs/RULES_SPEC.md for the authoritative tick contract.
##
## M2 scope (SIM_VERSION 3): M1 rules plus terrain effects, the Dusk cycle,
## chill status, flying / burrowing / splitting / charging enemies, pulser /
## hazard / twin-shooter / beam flora, and Heartwood abilities (Dawnlance,
## Raincall). M1 levels (no terrain rows, no dusk, no abilities) keep their
## exact behaviour apart from the shared range/projectile rules.

# --- Event names ---
const EVENT_ENEMY_SPAWNED: StringName = &"enemy_spawned"
const EVENT_ENEMY_REMOVED: StringName = &"enemy_removed"
const EVENT_ENEMY_HIT: StringName = &"enemy_hit"
const EVENT_ENEMY_DIED: StringName = &"enemy_died"
const EVENT_WARDSTONE_TRIGGERED: StringName = &"wardstone_triggered"
const EVENT_LANE_BREACHED: StringName = &"lane_breached"
const EVENT_LUMEN_SPAWNED: StringName = &"lumen_spawned"
const EVENT_LUMEN_COLLECTED: StringName = &"lumen_collected"
const EVENT_LUMEN_EXPIRED: StringName = &"lumen_expired"
const EVENT_FLORA_PLANTED: StringName = &"flora_planted"
const EVENT_FLORA_REMOVED: StringName = &"flora_removed"
const EVENT_FLORA_HIT: StringName = &"flora_hit"
const EVENT_FLORA_DIED: StringName = &"flora_died"
const EVENT_PROJECTILE_FIRED: StringName = &"projectile_fired"
const EVENT_PROJECTILE_IMPACT: StringName = &"projectile_impact"
const EVENT_WAVE_STARTED: StringName = &"wave_started"
const EVENT_WAVE_CLEARED: StringName = &"wave_cleared"
const EVENT_BATTLE_WON: StringName = &"battle_won"
const EVENT_COMMAND_REJECTED: StringName = &"command_rejected"
# --- M2 events ---
const EVENT_DUSK_CHANGED: StringName = &"dusk_changed"
const EVENT_FLORA_PULSED: StringName = &"flora_pulsed"        ## Frostfern chill pulse / Caltrop thorn pulse
const EVENT_BEAM_FIRED: StringName = &"beam_fired"            ## Heartroot piercing beam
const EVENT_FLORA_HEALED: StringName = &"flora_healed"        ## Raincall
const EVENT_ABILITY_USED: StringName = &"ability_used"
const EVENT_ENEMY_BURROWED: StringName = &"enemy_burrowed"
const EVENT_ENEMY_SPLIT: StringName = &"enemy_split"          ## Bloater: pending children scheduled
const EVENT_ENEMY_SPAT: StringName = &"enemy_spat"            ## Spitter: spore glob launched at a flora
const EVENT_BOSS_TELEGRAPH: StringName = &"boss_telegraph"
const EVENT_BOSS_CHARGE_STARTED: StringName = &"boss_charge_started"
const EVENT_BOSS_IMPACT: StringName = &"boss_impact"
const EVENT_BOSS_STAGGERED: StringName = &"boss_staggered"
const EVENT_BOSS_PHASE_CHANGED: StringName = &"boss_phase_changed"

# --- Public state (read-only by convention; mutate only through commands) ---
var current_tick: int = 0
var rng: SimRng
var grid: SimGrid
var lumen: int = 0
var lumen_collected_total: int = 0
var enemies: Array[SimEnemy] = []
var flora: Array[SimFlora] = []
var projectiles: Array[SimProjectile] = []
var wardstones: Array[SimWardstone] = []
var lumen_drops: Array[SimLumenDrop] = []
var waves: Array[Dictionary] = []
var loadout: Array[StringName] = []
var is_lost: bool = false
var lost_tick: int = -1
var breached_lane: int = -1
var is_won: bool = false
var won_tick: int = -1

# --- Observability counters ---
var enemies_spawned: int = 0
var enemies_removed: int = 0
var enemies_killed: int = 0
var wardstones_triggered_count: int = 0
var flora_planted_count: int = 0
var flora_lost_count: int = 0
var projectiles_fired_count: int = 0

# --- Internal configuration ---
var _lanes: int = SimConstants.GRID_LANES
var _enemy_speed_default: int = SimConstants.DEFAULT_ENEMY_SPEED
var _flora_defs: Dictionary = {}
var _enemy_defs: Dictionary = {}
var _card_ready_tick: Dictionary = {}
var _lumen_enabled: bool = true
var _lumen_first_tick: int = 180
var _lumen_interval: int = 600
var _lumen_ttl: int = 480
var _lumen_value: int = SimConstants.DEFAULT_LUMEN_VALUE
var _lumen_max_drops: int = 12
# M2 configuration
var _dusk_tick: int = 0           ## first tick of Dusk; <= 0 disables the Dusk cycle
var _deep_night_tick: int = 0     ## first tick of Deep Night; <= _dusk_tick means no Deep Night
var _ability_defs: Dictionary = {}   ## ability name -> definition Dictionary

# --- Internal runtime state ---
var _next_lumen_tick: int = 180
var _last_dusk_phase: int = SimConstants.DUSK_GOLDEN_HOUR
var _ability_ready_tick: Dictionary = {}
var _pending_children: Array[Dictionary] = []
var _next_pending_order: int = 0
var _next_enemy_id: int = 1
var _next_drop_id: int = 1
var _next_flora_id: int = 1
var _next_projectile_id: int = 1
var _spawns: Array[Dictionary] = []
var _next_spawn_index: int = 0
var _commands: Array[Dictionary] = []
var _command_log: Array[Dictionary] = []
var _events: Array[SimEvent] = []


## config keys (all optional):
##   rng_stream: int = 0
##   enemy_speed: int = 3              (fallback speed for unknown enemy kinds)
##   starting_lumen: int = 0
##   wardstones_armed: Array[bool]     (per lane; default all true)
##   spawns: Array[Dictionary]         (raw spawns: {tick, lane, kind?, x?, speed?, hp?, damage?, armor?, attack_interval_ticks?})
##   waves: Array[Dictionary]          ({start_tick, spawns: [{delay?, lane, kind?, ...}]})
##   flora_defs: Dictionary            (kind -> FloraDef; default M1Catalog.flora_defs())
##   enemy_defs: Dictionary            (kind -> EnemyDef; default M1Catalog.enemy_defs())
##   loadout: Array                    (card kinds; default M1Catalog.default_loadout())
##   lumen_enabled: bool = true
##   lumen_first_tick: int = 180
##   lumen_interval_ticks: int = 600
##   lumen_ttl_ticks: int = 480        (8 seconds)
##   lumen_value: int = 25
##   lumen_max_drops: int = 12
##   terrain_rows: Array[String]       (5 rows x 9 chars; codes in SimGrid.TERRAIN_CHARS)
##   dusk_tick: int = 0                (first tick of Dusk; <= 0 disables the Dusk cycle)
##   deep_night_tick: int = 0          (first tick of Deep Night; <= dusk_tick = Dusk lasts to the end)
##   abilities: Dictionary             (name -> {cooldown_ticks, ...}; see M2Catalog.abilities())
func _init(seed_value: int, config: Dictionary = {}) -> void:
	rng = SimRng.new(seed_value, int(config.get("rng_stream", 0)))
	var terrain_rows: Variant = config.get("terrain_rows", null)
	if terrain_rows is Array:
		grid = SimGrid.from_rows(terrain_rows)
	else:
		grid = SimGrid.new()
	_lanes = grid.lanes()

	_dusk_tick = int(config.get("dusk_tick", 0))
	if _dusk_tick < 1:
		_dusk_tick = 0
		_deep_night_tick = 0
	else:
		_deep_night_tick = int(config.get("deep_night_tick", 0))
		if _deep_night_tick <= _dusk_tick:
			_deep_night_tick = 0

	var abilities_raw: Variant = config.get("abilities", null)
	if abilities_raw is Dictionary:
		for key in abilities_raw:
			var entry: Variant = abilities_raw[key]
			if entry is Dictionary:
				var ability_name: StringName = StringName(str(key))
				_ability_defs[ability_name] = (entry as Dictionary).duplicate(true)
				_ability_ready_tick[ability_name] = 0

	_enemy_speed_default = maxi(int(config.get("enemy_speed", SimConstants.DEFAULT_ENEMY_SPEED)), 1)
	lumen = maxi(int(config.get("starting_lumen", 0)), 0)

	var flora_defs_raw: Variant = config.get("flora_defs", null)
	_flora_defs = flora_defs_raw if flora_defs_raw is Dictionary else M1Catalog.flora_defs()
	var enemy_defs_raw: Variant = config.get("enemy_defs", null)
	_enemy_defs = enemy_defs_raw if enemy_defs_raw is Dictionary else M1Catalog.enemy_defs()

	_load_loadout(config.get("loadout", null))

	_lumen_enabled = bool(config.get("lumen_enabled", true))
	_lumen_first_tick = maxi(int(config.get("lumen_first_tick", 180)), 1)
	_lumen_interval = maxi(int(config.get("lumen_interval_ticks", 600)), 1)
	_lumen_ttl = maxi(int(config.get("lumen_ttl_ticks", 480)), 1)
	_lumen_value = maxi(int(config.get("lumen_value", SimConstants.DEFAULT_LUMEN_VALUE)), 0)
	_lumen_max_drops = maxi(int(config.get("lumen_max_drops", 12)), 0)
	_next_lumen_tick = _lumen_first_tick

	var armed_config_raw: Variant = config.get("wardstones_armed", [])
	var armed_config: Array = armed_config_raw if armed_config_raw is Array else []
	for lane in _lanes:
		var armed: bool = true
		if lane < armed_config.size():
			armed = bool(armed_config[lane])
		wardstones.append(SimWardstone.new(lane, armed))

	_load_spawns(config.get("spawns", []))
	_load_waves(config.get("waves", []))
	_spawns.sort_custom(_spawn_less)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Queues a player/bot command. Commands are executed at the start of the next
## tick, in FIFO order. The dictionary is copied on enqueue.
func enqueue_command(command: Dictionary) -> void:
	_commands.append(command.duplicate(true))


## Advances the simulation by exactly one fixed tick (1/60 s).
## Once the battle is won or lost, further calls are a guaranteed no-op.
func tick() -> void:
	if is_lost or is_won:
		return

	current_tick += 1
	_process_dusk_transition()
	_process_commands()
	_process_wave_starts()
	_process_spawns()
	_step_lumen()
	_update_flora()
	_update_projectiles()
	_update_enemies()
	_step_threshold()
	_compact_entities()
	_process_wave_progress()


## Steps up to `ticks` ticks, stopping early if the battle ends.
func advance(ticks: int) -> void:
	for _i in maxi(ticks, 0):
		if is_lost or is_won:
			break
		tick()


## Returns all events emitted since the last drain and clears the queue.
func drain_events() -> Array[SimEvent]:
	var drained: Array[SimEvent] = []
	drained.assign(_events)
	_events.clear()
	return drained


func pending_event_count() -> int:
	return _events.size()


## Chronological log of executed commands: [{tick: int, command: Dictionary}].
func get_command_log() -> Array[Dictionary]:
	return _command_log.duplicate(true)


## True when the battle has ended in any way.
func is_finished() -> bool:
	return is_lost or is_won


func find_flora_by_id(flora_id: int) -> SimFlora:
	for plant in flora:
		if plant.id == flora_id and plant.alive:
			return plant
	return null


func get_flora_at(lane: int, column: int) -> SimFlora:
	for plant in flora:
		if plant.alive and plant.lane == lane and plant.column == column:
			return plant
	return null


func find_enemy(enemy_id: int) -> SimEnemy:
	for enemy in enemies:
		if enemy.id == enemy_id and enemy.alive:
			return enemy
	return null


func find_lumen_drop(drop_id: int) -> SimLumenDrop:
	for drop in lumen_drops:
		if drop.id == drop_id:
			return drop
	return null


func get_wardstone(lane: int) -> SimWardstone:
	if lane < 0 or lane >= wardstones.size():
		return null
	return wardstones[lane]


func get_flora_def(kind: StringName) -> FloraDef:
	return _flora_defs.get(kind, null) as FloraDef


func get_enemy_def(kind: StringName) -> EnemyDef:
	return _enemy_defs.get(kind, null) as EnemyDef


func get_card_ready_tick(kind: StringName) -> int:
	return int(_card_ready_tick.get(kind, 0))


## Ticks until the card can be used again (0 when ready).
func get_card_cooldown_remaining(kind: StringName) -> int:
	return maxi(get_card_ready_tick(kind) - current_tick, 0)


## Current Dusk cycle phase: SimConstants.DUSK_GOLDEN_HOUR, DUSK_DUSK or
## DUSK_DEEP_NIGHT. Always GOLDEN_HOUR when the level has no Dusk cycle.
func get_dusk_phase() -> int:
	if _dusk_tick <= 0 or current_tick < _dusk_tick:
		return SimConstants.DUSK_GOLDEN_HOUR
	if _deep_night_tick > 0 and current_tick >= _deep_night_tick:
		return SimConstants.DUSK_DEEP_NIGHT
	return SimConstants.DUSK_DUSK


func get_dusk_phase_name() -> String:
	return SimConstants.dusk_phase_name(get_dusk_phase())


## True from Dusk onward (phases where the moonlit Flora bonus applies).
func is_after_dusk() -> bool:
	return get_dusk_phase() >= SimConstants.DUSK_DUSK


func has_ability(ability: StringName) -> bool:
	return _ability_defs.has(ability)


## Definition dictionary for an ability, or an empty dictionary when the level
## does not offer it.
func get_ability_def(ability: StringName) -> Dictionary:
	return _ability_defs.get(ability, {})


func get_ability_ready_tick(ability: StringName) -> int:
	return int(_ability_ready_tick.get(ability, 0))


## Ticks until the ability can be used again (0 when ready). Returns -1 when
## the level does not offer the ability.
func get_ability_cooldown_remaining(ability: StringName) -> int:
	if not _ability_defs.has(ability):
		return -1
	return maxi(get_ability_ready_tick(ability) - current_tick, 0)


## Presentation helper (read-only): fraction 0..1 of a beam flora's charge
## still remaining, or 0.0 when it is fully charged / not a beam flora.
func get_flora_charge_fraction(plant: SimFlora) -> float:
	if plant == null or plant.charge_timer <= 0:
		return 0.0
	var def: FloraDef = _flora_defs.get(plant.kind, null) as FloraDef
	if def == null or def.behavior != &"beam":
		return 0.0
	var total: int = maxi(maxi(def.charge_ticks, def.dusk_charge_ticks), 1)
	return clampf(float(plant.charge_timer) / float(total), 0.0, 1.0)


## Returns &"" when `kind` may be planted at (lane, column) right now, otherwise
## one of: unknown_flora, not_in_loadout, out_of_bounds, not_plantable,
## cell_occupied, card_recharging, not_enough_lumen.
func get_plant_rejection(kind: StringName, lane: int, column: int) -> StringName:
	if not _flora_defs.has(kind):
		return &"unknown_flora"
	if not loadout.has(kind):
		return &"not_in_loadout"
	if not grid.in_bounds(lane, column):
		return &"out_of_bounds"
	if not grid.is_plantable(lane, column):
		return &"not_plantable"
	if get_flora_at(lane, column) != null:
		return &"cell_occupied"
	if current_tick < get_card_ready_tick(kind):
		return &"card_recharging"
	var def: FloraDef = _flora_defs[kind] as FloraDef
	if lumen < def.cost:
		return &"not_enough_lumen"
	return &""


## Derived wave status for HUD display. Empty when the sim has no waves.
func get_wave_status() -> Dictionary:
	if waves.is_empty():
		return {}
	var cleared_count: int = 0
	var active_index: int = 0
	var next_index: int = 0
	var next_in_ticks: int = -1
	for wave in waves:
		if bool(wave["cleared"]):
			cleared_count += 1
			continue
		if bool(wave["started"]):
			if active_index == 0:
				active_index = int(wave["index"])
		elif next_index == 0:
			next_index = int(wave["index"])
			next_in_ticks = maxi(int(wave["start_tick"]) - current_tick, 0)
	return {
		"total": waves.size(),
		"cleared_count": cleared_count,
		"active_index": active_index,
		"next_index": next_index,
		"next_in_ticks": next_in_ticks,
	}


## 16-hex-character fingerprint of the complete simulation state. Equal hashes
## after equal (seed, config, command log) mean the runs are indistinguishable.
func get_state_hash() -> String:
	var h := SimStateHash.new()
	h.begin()
	h.add_int(SimConstants.SIM_VERSION)
	h.add_int(current_tick)
	h.add_int(lumen)
	h.add_int(lumen_collected_total)
	h.add_int(enemies_spawned)
	h.add_int(enemies_removed)
	h.add_int(enemies_killed)
	h.add_int(wardstones_triggered_count)
	h.add_int(flora_planted_count)
	h.add_int(flora_lost_count)
	h.add_int(projectiles_fired_count)
	h.add_bool(is_lost)
	h.add_int(lost_tick)
	h.add_int(breached_lane)
	h.add_bool(is_won)
	h.add_int(won_tick)
	h.add_int(_next_enemy_id)
	h.add_int(_next_drop_id)
	h.add_int(_next_flora_id)
	h.add_int(_next_projectile_id)
	h.add_int(_next_spawn_index)
	h.add_int(_next_lumen_tick)
	h.add_int(rng.state_value())
	h.add_int(rng.inc_value())
	h.add_int(_dusk_tick)
	h.add_int(_deep_night_tick)
	h.add_int(get_dusk_phase())
	h.add_int(_next_pending_order)
	for pending in _pending_children:
		h.add_int(int(pending["resolve_tick"]))
		h.add_int(int(pending["order"]))
		h.add_string(String(pending["kind"]))
		h.add_int(int(pending["lane"]))
		h.add_int(int(pending["pos_x"]))
		h.add_int(int(pending["wave_index"]))
		h.add_int(int(pending["parent_id"]))
	for ability_name in _ability_defs:
		h.add_string(String(ability_name))
		h.add_int(int(_ability_ready_tick.get(ability_name, 0)))

	for kind in loadout:
		h.add_string(String(kind))
		h.add_int(get_card_ready_tick(kind))
	for stone in wardstones:
		h.add_int(stone.lane)
		h.add_bool(stone.armed)
		h.add_int(stone.triggered_tick)
	for wave in waves:
		h.add_int(int(wave["index"]))
		h.add_int(int(wave["start_tick"]))
		h.add_int(int(wave["total_spawns"]))
		h.add_int(int(wave["spawned"]))
		h.add_int(int(wave["alive"]))
		h.add_bool(bool(wave["started"]))
		h.add_bool(bool(wave["cleared"]))
	for drop in lumen_drops:
		h.add_int(drop.id)
		h.add_int(drop.lane)
		h.add_int(drop.pos_x)
		h.add_int(drop.value)
		h.add_int(drop.spawn_tick)
		h.add_int(drop.expires_tick)
	_hash_flora(h)
	_hash_projectiles(h)
	_hash_enemies(h)
	for lane in _lanes:
		for column in grid.columns():
			h.add_int(grid.get_terrain(lane, column))
	h.add_string("END")
	return h.to_hex()


func _hash_flora(h: SimStateHash) -> void:
	for plant in flora:
		h.add_int(plant.id)
		h.add_string(String(plant.kind))
		h.add_int(plant.lane)
		h.add_int(plant.column)
		h.add_int(plant.pos_x)
		h.add_int(plant.hp)
		h.add_int(plant.max_hp)
		h.add_bool(plant.alive)
		h.add_int(plant.attack_cooldown)
		h.add_int(plant.produce_timer)
		h.add_bool(plant.alt_adjacent)
		h.add_int(plant.charge_timer)


func _hash_projectiles(h: SimStateHash) -> void:
	for shot in projectiles:
		h.add_int(shot.id)
		h.add_string(String(shot.kind))
		h.add_int(shot.lane)
		h.add_int(shot.pos_x)
		h.add_int(shot.start_x)
		h.add_int(shot.impact_x)
		h.add_int(shot.speed)
		h.add_int(shot.damage)
		h.add_int(shot.source_flora_id)
		h.add_int(shot.target_id)
		h.add_int(shot.flight_ticks_left)
		h.add_int(shot.total_flight_ticks)
		h.add_int(shot.splash_radius)
		h.add_bool(shot.ignores_armor)
		h.add_bool(shot.hits_air)
		h.add_bool(shot.is_lobbed)


func _hash_enemies(h: SimStateHash) -> void:
	for enemy in enemies:
		h.add_int(enemy.id)
		h.add_string(String(enemy.kind))
		h.add_int(enemy.lane)
		h.add_int(enemy.pos_x)
		h.add_int(enemy.hp)
		h.add_int(enemy.max_hp)
		h.add_int(enemy.speed)
		h.add_int(enemy.damage)
		h.add_int(enemy.attack_interval_ticks)
		h.add_int(enemy.attack_cooldown)
		h.add_int(enemy.armor)
		h.add_int(enemy.wave_index)
		h.add_bool(enemy.alive)
		h.add_string(String(enemy.behavior))
		h.add_bool(enemy.flying)
		h.add_int(enemy.spawn_tick)
		h.add_int(enemy.chill_ticks_left)
		h.add_bool(enemy.burrow_used)
		h.add_int(enemy.boss_state)
		h.add_int(enemy.boss_phase)
		h.add_int(enemy.boss_timer)
		h.add_int(enemy.boss_summon_timer)


# ---------------------------------------------------------------------------
# Tick phases (order is part of the rules contract — do not reorder)
# ---------------------------------------------------------------------------

func _process_commands() -> void:
	while not _commands.is_empty():
		var command: Dictionary = _commands.pop_front()
		_command_log.append({"tick": current_tick, "command": command.duplicate(true)})
		_execute_command(command)


func _execute_command(command: Dictionary) -> void:
	var type: StringName = StringName(str(command.get("type", "")))
	match type:
		&"collect_lumen":
			_cmd_collect_lumen(int(command.get("drop_id", -1)))
		&"plant_flora":
			_cmd_plant_flora(command)
		&"shovel":
			_cmd_shovel(command)
		&"use_ability":
			_cmd_use_ability(command)
		_:
			_emit(EVENT_COMMAND_REJECTED, {"type": type, "reason": "unknown_command"})


func _cmd_collect_lumen(drop_id: int) -> void:
	var index: int = -1
	for i in lumen_drops.size():
		if lumen_drops[i].id == drop_id:
			index = i
			break

	if index == -1:
		_emit(EVENT_COMMAND_REJECTED, {
			"type": &"collect_lumen",
			"reason": "lumen_not_found",
			"drop_id": drop_id,
		})
		return

	var drop: SimLumenDrop = lumen_drops[index]
	lumen_drops.remove_at(index)
	lumen += drop.value
	lumen_collected_total += drop.value
	_emit(EVENT_LUMEN_COLLECTED, {
		"drop_id": drop.id,
		"value": drop.value,
		"lumen": lumen,
		"lane": drop.lane,
		"x": drop.pos_x,
		"expires_tick": drop.expires_tick,
	})


func _cmd_plant_flora(command: Dictionary) -> void:
	var kind: StringName = StringName(str(command.get("flora", "")))
	var lane: int = int(command.get("lane", -1))
	var column: int = int(command.get("column", -1))
	var rejection: StringName = get_plant_rejection(kind, lane, column)
	if rejection != &"":
		_emit(EVENT_COMMAND_REJECTED, {
			"type": &"plant_flora",
			"reason": rejection,
			"flora": kind,
			"lane": lane,
			"column": column,
		})
		return

	var def: FloraDef = _flora_defs[kind] as FloraDef
	lumen -= def.cost
	_card_ready_tick[kind] = current_tick + maxi(def.recharge_ticks, 0)

	var plant := SimFlora.new()
	plant.id = _next_flora_id
	_next_flora_id += 1
	plant.kind = kind
	plant.lane = lane
	plant.column = column
	plant.pos_x = SimConstants.column_center_x(column)
	plant.hp = def.max_hp
	plant.max_hp = def.max_hp
	plant.alive = true
	plant.attack_cooldown = 0
	plant.produce_timer = maxi(def.first_produce_ticks, 0) if def.behavior == &"producer" else -1
	plant.alt_adjacent = false
	plant.charge_timer = _beam_charge_duration(def) if def.behavior == &"beam" else 0
	flora.append(plant)
	flora_planted_count += 1

	_emit(EVENT_FLORA_PLANTED, {
		"flora_id": plant.id,
		"kind": kind,
		"lane": lane,
		"column": column,
		"x": plant.pos_x,
		"cost": def.cost,
		"hp": plant.hp,
		"max_hp": plant.max_hp,
	})


func _cmd_shovel(command: Dictionary) -> void:
	var lane: int = int(command.get("lane", -1))
	var column: int = int(command.get("column", -1))
	var plant: SimFlora = get_flora_at(lane, column)
	if plant == null:
		_emit(EVENT_COMMAND_REJECTED, {
			"type": &"shovel",
			"reason": "no_flora",
			"lane": lane,
			"column": column,
		})
		return

	plant.alive = false
	flora_lost_count += 1
	_emit(EVENT_FLORA_REMOVED, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"reason": "shovel",
	})


## use_ability {ability, lane?}
## Rejections: unknown_ability, invalid_lane, ability_not_ready.
func _cmd_use_ability(command: Dictionary) -> void:
	var ability: StringName = StringName(str(command.get("ability", "")))
	var rejection: StringName = &""
	if not _ability_defs.has(ability):
		rejection = &"unknown_ability"
	elif current_tick < get_ability_ready_tick(ability):
		rejection = &"ability_not_ready"
	var lane: int = int(command.get("lane", -1))
	if rejection == &"" and ability == &"dawnlance" and (lane < 0 or lane >= _lanes):
		rejection = &"invalid_lane"
	if rejection != &"":
		_emit(EVENT_COMMAND_REJECTED, {
			"type": &"use_ability",
			"reason": rejection,
			"ability": ability,
			"lane": lane,
		})
		return

	var def: Dictionary = _ability_defs[ability]
	_ability_ready_tick[ability] = current_tick + maxi(int(def.get("cooldown_ticks", 0)), 0)

	match ability:
		&"dawnlance":
			_cmd_dawnlance(lane, def)
		&"raincall":
			_cmd_raincall(def)
		_:
			pass


func _cmd_dawnlance(lane: int, def: Dictionary) -> void:
	var damage: int = maxi(int(def.get("damage", 150)), 1)
	var ignores_armor: bool = bool(def.get("ignores_armor", true))
	var targets: Array[SimEnemy] = []
	var hit_ids: Array[int] = []
	for enemy in enemies:
		if enemy.alive and enemy.lane == lane:
			targets.append(enemy)
			hit_ids.append(enemy.id)
	_emit(EVENT_ABILITY_USED, {
		"ability": &"dawnlance",
		"lane": lane,
		"hit_enemy_ids": hit_ids,
		"damage": damage,
		"cooldown_ticks": maxi(int(def.get("cooldown_ticks", 0)), 0),
	})
	for enemy in targets:
		_damage_enemy(enemy, damage, ignores_armor, &"dawnlance", 0)


func _cmd_raincall(def: Dictionary) -> void:
	var heal_percent: int = maxi(int(def.get("heal_percent", 35)), 0)
	var chill_ticks: int = maxi(int(def.get("chill_ticks", 240)), 0)
	var healed_ids: Array[int] = []
	for plant in flora:
		if not plant.alive or plant.hp >= plant.max_hp:
			continue
		var heal: int = maxi((plant.max_hp * heal_percent) / 100, 1)
		var before: int = plant.hp
		plant.hp = mini(plant.hp + heal, plant.max_hp)
		var gained: int = plant.hp - before
		if gained > 0:
			healed_ids.append(plant.id)
			_emit(EVENT_FLORA_HEALED, {
				"flora_id": plant.id,
				"kind": plant.kind,
				"lane": plant.lane,
				"column": plant.column,
				"x": plant.pos_x,
				"amount": gained,
				"hp": plant.hp,
			})
	var chilled_ids: Array[int] = []
	for enemy in enemies:
		if enemy.alive and _apply_chill(enemy, chill_ticks):
			chilled_ids.append(enemy.id)
	_emit(EVENT_ABILITY_USED, {
		"ability": &"raincall",
		"healed_flora_ids": healed_ids,
		"chilled_enemy_ids": chilled_ids,
		"chill_ticks": chill_ticks,
		"cooldown_ticks": maxi(int(def.get("cooldown_ticks", 0)), 0),
	})


func _process_dusk_transition() -> void:
	var phase: int = get_dusk_phase()
	if phase != _last_dusk_phase:
		_last_dusk_phase = phase
		_emit(EVENT_DUSK_CHANGED, {
			"phase": phase,
			"name": SimConstants.dusk_phase_name(phase),
			"tick": current_tick,
		})


func _process_wave_starts() -> void:
	for wave in waves:
		if not bool(wave["started"]) and int(wave["start_tick"]) <= current_tick:
			wave["started"] = true
			_emit(EVENT_WAVE_STARTED, {
				"wave_index": int(wave["index"]),
				"total_waves": waves.size(),
				"enemy_count": int(wave["total_spawns"]),
				"start_tick": int(wave["start_tick"]),
			})


func _process_spawns() -> void:
	# 1. Due pending children (Bloater splits, mini-boss summons) in scheduling order.
	var i: int = 0
	while i < _pending_children.size():
		var pending: Dictionary = _pending_children[i]
		if int(pending["resolve_tick"]) > current_tick:
			i += 1
			continue
		_pending_children.remove_at(i)
		var spec: Dictionary = _resolve_spawn_spec({
			"kind": String(pending["kind"]),
			"lane": int(pending["lane"]),
			"x": int(pending["pos_x"]),
		}, current_tick)
		if spec.is_empty():
			continue
		spec["wave_index"] = int(pending["wave_index"])
		spec["parent_id"] = int(pending["parent_id"])
		_spawn_enemy(spec)

	# 2. Regular raw / wave spawns in (tick, order) order.
	while _next_spawn_index < _spawns.size():
		var queued: Dictionary = _spawns[_next_spawn_index]
		if int(queued["tick"]) > current_tick:
			break
		_next_spawn_index += 1
		_spawn_enemy(queued)


func _spawn_enemy(spec: Dictionary) -> void:
	var enemy := SimEnemy.new()
	enemy.id = _next_enemy_id
	_next_enemy_id += 1
	enemy.kind = StringName(str(spec["kind"]))
	enemy.lane = int(spec["lane"])
	enemy.pos_x = int(spec["pos_x"])
	enemy.speed = int(spec["speed"])
	enemy.hp = int(spec["hp"])
	enemy.max_hp = int(spec["hp"])
	enemy.damage = int(spec["damage"])
	enemy.attack_interval_ticks = int(spec["attack_interval_ticks"])
	enemy.attack_cooldown = 0
	enemy.armor = int(spec["armor"])
	enemy.wave_index = int(spec["wave_index"])
	enemy.alive = true
	enemy.spawn_tick = current_tick
	enemy.chill_ticks_left = 0
	enemy.burrow_used = false

	var def: EnemyDef = _enemy_defs.get(enemy.kind, null) as EnemyDef
	if def != null:
		enemy.behavior = def.behavior
		enemy.flying = def.flying
	if enemy.behavior == &"charger" and def != null:
		enemy.boss_state = SimEnemy.BOSS_WALK
		enemy.boss_phase = 1
		enemy.boss_timer = maxi(def.first_charge_ticks, 0)
		enemy.boss_summon_timer = maxi(def.summon_interval_ticks, 0)

	enemies_spawned += 1
	enemies.append(enemy)
	if enemy.wave_index > 0 and enemy.wave_index <= waves.size():
		var wave: Dictionary = waves[enemy.wave_index - 1]
		wave["spawned"] = int(wave["spawned"]) + 1
		wave["alive"] = int(wave["alive"]) + 1

	_emit(EVENT_ENEMY_SPAWNED, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"hp": enemy.hp,
		"max_hp": enemy.max_hp,
		"speed": enemy.speed,
		"armor": enemy.armor,
		"behavior": enemy.behavior,
		"flying": enemy.flying,
		"wave_index": enemy.wave_index,
		"parent_id": int(spec.get("parent_id", 0)),
	})


func _spawn_lumen_drop(lane: int, pos_x: int, value: int, ttl: int, source: StringName, source_flora_id: int) -> SimLumenDrop:
	var drop := SimLumenDrop.new()
	drop.id = _next_drop_id
	_next_drop_id += 1
	drop.lane = lane
	drop.pos_x = pos_x
	drop.value = value
	drop.spawn_tick = current_tick
	drop.expires_tick = current_tick + ttl
	drop.source = source
	drop.source_flora_id = source_flora_id
	lumen_drops.append(drop)
	_emit(EVENT_LUMEN_SPAWNED, {
		"drop_id": drop.id,
		"lane": drop.lane,
		"x": drop.pos_x,
		"value": drop.value,
		"expires_tick": drop.expires_tick,
		"source": source,
		"source_flora_id": source_flora_id,
	})
	return drop


func _step_lumen() -> void:
	# 1. Sky drops (only when enabled). RNG order is fixed: lane first, then
	#    column. Max-drop skips reschedule without consuming RNG.
	if _lumen_enabled and current_tick >= _next_lumen_tick:
		if _lumen_max_drops > 0 and lumen_drops.size() < _lumen_max_drops:
			var lane: int = rng.next_int(_lanes)
			var column: int = rng.next_int(SimConstants.GRID_COLUMNS)
			_spawn_lumen_drop(lane, SimConstants.column_center_x(column), _lumen_value, _lumen_ttl, &"sky", 0)
		_next_lumen_tick += _sky_lumen_interval()

	# 2. Expire drops that reached their TTL (sky and producer drops alike).
	#    Commands already ran this tick, so a drop may still be collected on its
	#    expiry tick.
	var i: int = 0
	while i < lumen_drops.size():
		var drop: SimLumenDrop = lumen_drops[i]
		if current_tick >= drop.expires_tick:
			lumen_drops.remove_at(i)
			_emit(EVENT_LUMEN_EXPIRED, {
				"drop_id": drop.id,
				"lane": drop.lane,
				"x": drop.pos_x,
			})
		else:
			i += 1


func _update_flora() -> void:
	var snapshot: Array[SimFlora] = []
	snapshot.assign(flora)
	for plant in snapshot:
		if not plant.alive:
			continue
		var def: FloraDef = _flora_defs.get(plant.kind, null) as FloraDef
		if def == null:
			continue
		if plant.attack_cooldown > 0:
			plant.attack_cooldown -= 1
		match def.behavior:
			&"producer":
				_update_producer(plant, def)
			&"shooter":
				_update_shooter(plant, def)
			&"twin_shooter":
				_update_twin_shooter(plant, def)
			&"lobber":
				_update_lobber(plant, def)
			&"pulser":
				_update_pulser(plant, def)
			&"hazard":
				_update_hazard(plant, def)
			&"beam":
				_update_beam(plant, def)
			_:
				pass  # blockers just sit there


func _update_producer(plant: SimFlora, def: FloraDef) -> void:
	if plant.produce_timer <= 0:
		return
	plant.produce_timer -= 1
	if plant.produce_timer > 0:
		return
	# Ready to drop, but respect the active-drop cap: hold at 1 and retry next tick.
	if _lumen_max_drops <= 0 or lumen_drops.size() >= _lumen_max_drops:
		plant.produce_timer = 1
		return
	var value: int = def.produce_value
	if grid.get_terrain(plant.lane, plant.column) == SimGrid.Terrain.SHADE:
		value = maxi(value / 2, 1)
	_spawn_lumen_drop(plant.lane, plant.pos_x, value, _lumen_ttl, &"lanternbud", plant.id)
	plant.produce_timer = maxi(def.produce_interval_ticks, 1)


## Sky Lumen interval adjusted for the Dusk cycle (slower at night).
func _sky_lumen_interval() -> int:
	match get_dusk_phase():
		SimConstants.DUSK_DUSK:
			return maxi((_lumen_interval * 3) / 2, 1)
		SimConstants.DUSK_DEEP_NIGHT:
			return maxi(_lumen_interval * 2, 1)
		_:
			return _lumen_interval


## Heartroot charge duration for a charge that begins now (moonlit bonus after Dusk).
func _beam_charge_duration(def: FloraDef) -> int:
	if is_after_dusk() and def.dusk_charge_ticks > 0:
		return maxi(def.dusk_charge_ticks, 1)
	return maxi(def.charge_ticks, 1)


func _is_high_ground(plant: SimFlora) -> bool:
	return grid.get_terrain(plant.lane, plant.column) == SimGrid.Terrain.HIGH_GROUND


## Inclusive maximum enemy x this flora can target (base range + high-ground bonus).
func _flora_max_target_x(plant: SimFlora) -> int:
	var max_x: int = plant.pos_x + SimConstants.BASE_TARGET_RANGE
	if _is_high_ground(plant):
		max_x += SimConstants.HIGH_GROUND_RANGE_BONUS
	return max_x


## Nearest-to-threshold living enemy in `lane` with min_x < pos_x <= max_x.
## Flying enemies are skipped unless `hits_air`. Ties keep array order (strict '<').
func _nearest_enemy_in_lane(lane: int, min_x_exclusive: int, max_x_inclusive: int, hits_air: bool) -> SimEnemy:
	var best: SimEnemy = null
	var best_x: int = 0
	for enemy in enemies:
		if not enemy.alive or enemy.lane != lane:
			continue
		if enemy.flying and not hits_air:
			continue
		if enemy.pos_x <= min_x_exclusive or enemy.pos_x > max_x_inclusive:
			continue
		if best == null or enemy.pos_x < best_x:
			best = enemy
			best_x = enemy.pos_x
	return best


func _find_target_for_flora(plant: SimFlora, def: FloraDef) -> SimEnemy:
	return _nearest_enemy_in_lane(plant.lane, plant.pos_x, _flora_max_target_x(plant), def.hits_air)


func _spawn_direct_shot(plant: SimFlora, def: FloraDef, target: SimEnemy, lane: int) -> void:
	var speed: int = maxi(def.projectile_speed, 1)
	if _is_high_ground(plant):
		speed = maxi((speed * SimConstants.HIGH_GROUND_SPEED_NUM) / SimConstants.HIGH_GROUND_SPEED_DEN, speed)
	var shot := SimProjectile.new()
	shot.id = _next_projectile_id
	_next_projectile_id += 1
	shot.kind = def.projectile_kind
	shot.lane = lane
	shot.start_x = plant.pos_x + 120
	shot.pos_x = shot.start_x
	shot.speed = speed
	shot.damage = def.damage
	shot.source_flora_id = plant.id
	shot.target_id = target.id
	shot.is_lobbed = false
	shot.ignores_armor = def.ignores_armor
	shot.hits_air = def.hits_air
	shot.splash_radius = 0
	projectiles.append(shot)
	projectiles_fired_count += 1
	plant.attack_cooldown = maxi(def.attack_interval_ticks, 1)
	_emit(EVENT_PROJECTILE_FIRED, {
		"projectile_id": shot.id,
		"kind": shot.kind,
		"lane": shot.lane,
		"x": shot.pos_x,
		"target_id": shot.target_id,
		"source_flora_id": shot.source_flora_id,
		"is_lobbed": false,
	})


func _update_shooter(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var target: SimEnemy = _find_target_for_flora(plant, def)
	if target == null:
		return
	_spawn_direct_shot(plant, def, target, plant.lane)


## Twinbell: preferred lane alternates between its own lane and the adjacent
## lane with the nearest-to-threshold target (ties: lower lane index). When the
## preferred side has no target it falls back to the other side.
func _update_twin_shooter(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var max_x: int = _flora_max_target_x(plant)
	var target: SimEnemy = null
	var lane_fired: int = plant.lane
	if not plant.alt_adjacent:
		target = _nearest_enemy_in_lane(plant.lane, plant.pos_x, max_x, def.hits_air)
		lane_fired = plant.lane
	if target == null:
		for adj_lane: int in [plant.lane - 1, plant.lane + 1]:
			if adj_lane < 0 or adj_lane >= _lanes:
				continue
			var candidate: SimEnemy = _nearest_enemy_in_lane(adj_lane, plant.pos_x, max_x, def.hits_air)
			if candidate != null and (target == null or candidate.pos_x < target.pos_x):
				target = candidate
				lane_fired = adj_lane
	if plant.alt_adjacent and target == null:
		target = _nearest_enemy_in_lane(plant.lane, plant.pos_x, max_x, def.hits_air)
		if target != null:
			lane_fired = plant.lane
	if target == null:
		return
	_spawn_direct_shot(plant, def, target, lane_fired)
	plant.alt_adjacent = lane_fired == plant.lane


func _update_lobber(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var target: SimEnemy = _find_target_for_flora(plant, def)
	if target == null:
		return
	var flight: int = maxi(def.flight_ticks, 1)
	if _is_high_ground(plant):
		flight = maxi((flight * SimConstants.HIGH_GROUND_SPEED_DEN) / SimConstants.HIGH_GROUND_SPEED_NUM, 1)
	var shot := SimProjectile.new()
	shot.id = _next_projectile_id
	_next_projectile_id += 1
	shot.kind = def.projectile_kind
	shot.lane = plant.lane
	shot.start_x = plant.pos_x
	shot.pos_x = plant.pos_x
	shot.impact_x = target.pos_x
	shot.speed = 0
	shot.damage = def.damage
	shot.source_flora_id = plant.id
	shot.target_id = target.id
	shot.total_flight_ticks = flight
	shot.flight_ticks_left = flight
	shot.splash_radius = def.splash_radius
	shot.ignores_armor = def.ignores_armor
	shot.is_lobbed = true
	projectiles.append(shot)
	projectiles_fired_count += 1
	plant.attack_cooldown = maxi(def.attack_interval_ticks, 1)
	_emit(EVENT_PROJECTILE_FIRED, {
		"projectile_id": shot.id,
		"kind": shot.kind,
		"lane": shot.lane,
		"x": shot.pos_x,
		"impact_x": shot.impact_x,
		"flight_ticks": shot.total_flight_ticks,
		"target_id": shot.target_id,
		"source_flora_id": shot.source_flora_id,
		"is_lobbed": true,
	})


## Applies (or refreshes) chill. The strongest active multiplier wins and no
## stacking happens, so the remaining duration is simply raised to `ticks`.
## Mini-bosses are immune. Returns true when the enemy accepted the chill.
func _apply_chill(enemy: SimEnemy, ticks: int) -> bool:
	if not enemy.alive or ticks <= 0:
		return false
	if enemy.behavior == &"charger":
		return false
	enemy.chill_ticks_left = maxi(enemy.chill_ticks_left, ticks)
	return true


## Frostfern: periodic chill pulse over the 3x3 area centred on its cell.
## Always emits `flora_pulsed` (even with no targets) so the view can show the ring.
func _update_pulser(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	plant.attack_cooldown = maxi(def.attack_interval_ticks, 1)
	var chill: int = def.chill_ticks
	if is_after_dusk():
		chill = (chill * SimConstants.MOONLIT_CHILL_NUM) / SimConstants.MOONLIT_CHILL_DEN
	var chilled_ids: Array[int] = []
	for enemy in enemies:
		if not enemy.alive or enemy.flying:
			continue
		if absi(enemy.lane - plant.lane) > 1:
			continue
		var column: int = SimConstants.x_to_grid_column(enemy.pos_x)
		if column < plant.column - 1 or column > plant.column + 1:
			continue
		if _apply_chill(enemy, chill):
			chilled_ids.append(enemy.id)
	_emit(EVENT_FLORA_PULSED, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"behavior": &"pulser",
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"radius_lanes": 1,
		"radius_columns": 1,
		"chill_ticks": chill,
		"hit_enemy_ids": chilled_ids,
	})


## Caltrop Creeper: ground hazard in its own cell column. Stays armed until a
## ground enemy stands inside the cell, then chills and damages every such
## enemy and starts its cooldown. Never blocks and never targets flyers.
func _update_hazard(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var x_lo: int = plant.column * SimConstants.POS_UNITS_PER_COLUMN
	var x_hi: int = (plant.column + 1) * SimConstants.POS_UNITS_PER_COLUMN
	var targets: Array[SimEnemy] = []
	var hit_ids: Array[int] = []
	for enemy in enemies:
		if not enemy.alive or enemy.flying or enemy.lane != plant.lane:
			continue
		if enemy.pos_x < x_lo or enemy.pos_x >= x_hi:
			continue
		targets.append(enemy)
		hit_ids.append(enemy.id)
	if targets.is_empty():
		return
	plant.attack_cooldown = maxi(def.attack_interval_ticks, 1)
	var chilled_ids: Array[int] = []
	for enemy in targets:
		if _apply_chill(enemy, def.chill_ticks):
			chilled_ids.append(enemy.id)
	_emit(EVENT_FLORA_PULSED, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"behavior": &"hazard",
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"radius_lanes": 0,
		"radius_columns": 0,
		"chill_ticks": def.chill_ticks,
		"hit_enemy_ids": hit_ids,
	})
	var source: StringName = def.projectile_kind if def.projectile_kind != &"" else plant.kind
	for enemy in targets:
		_damage_enemy(enemy, def.damage, def.ignores_armor, source, plant.id)


## Heartroot: charges, then fires a piercing beam that hits every living enemy
## ahead in its own lane (ground and flying, armor ignored). While no enemy is
## ahead it waits fully charged. Moonlit bonus: shorter charge from Dusk onward.
func _update_beam(plant: SimFlora, def: FloraDef) -> void:
	if plant.charge_timer > 0:
		plant.charge_timer -= 1
		if plant.charge_timer > 0:
			return
	var targets: Array[SimEnemy] = []
	var hit_ids: Array[int] = []
	for enemy in enemies:
		if enemy.alive and enemy.lane == plant.lane and enemy.pos_x > plant.pos_x:
			targets.append(enemy)
			hit_ids.append(enemy.id)
	if targets.is_empty():
		return
	plant.charge_timer = _beam_charge_duration(def)
	_emit(EVENT_BEAM_FIRED, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"hit_enemy_ids": hit_ids,
	})
	var source: StringName = def.projectile_kind if def.projectile_kind != &"" else plant.kind
	for enemy in targets:
		_damage_enemy(enemy, def.beam_damage, def.ignores_armor, source, plant.id)


func _update_projectiles() -> void:
	var snapshot: Array[SimProjectile] = []
	snapshot.assign(projectiles)
	for shot in snapshot:
		if not shot.alive:
			continue
		if shot.is_lobbed:
			_update_lobbed_projectile(shot)
		else:
			_update_direct_projectile(shot)


func _update_direct_projectile(shot: SimProjectile) -> void:
	shot.pos_x += shot.speed
	var hit: SimEnemy = null
	for enemy in enemies:
		if not enemy.alive or enemy.lane != shot.lane:
			continue
		if enemy.flying and not shot.hits_air:
			continue
		if absi(shot.pos_x - enemy.pos_x) <= SimConstants.PROJECTILE_HIT_RADIUS:
			hit = enemy
			break

	if hit != null:
		shot.alive = false
		var hit_ids: Array[int] = [hit.id]
		_emit(EVENT_PROJECTILE_IMPACT, {
			"projectile_id": shot.id,
			"kind": shot.kind,
			"lane": shot.lane,
			"x": shot.pos_x,
			"hit_enemy_ids": hit_ids,
			"source_flora_id": shot.source_flora_id,
			"is_lobbed": false,
		})
		_damage_enemy(hit, shot.damage, shot.ignores_armor, shot.kind, shot.source_flora_id)
	elif shot.pos_x > SimConstants.PROJECTILE_DESPAWN_X:
		shot.alive = false


func _update_lobbed_projectile(shot: SimProjectile) -> void:
	if shot.target_id != -1:
		var target: SimEnemy = find_enemy(shot.target_id)
		if target != null:
			shot.impact_x = target.pos_x
	shot.flight_ticks_left -= 1
	var total: int = maxi(shot.total_flight_ticks, 1)
	var progress_num: int = total - maxi(shot.flight_ticks_left, 0)
	shot.pos_x = shot.start_x + ((shot.impact_x - shot.start_x) * progress_num) / total
	if shot.flight_ticks_left <= 0:
		_resolve_lob_impact(shot)


func _resolve_lob_impact(shot: SimProjectile) -> void:
	shot.alive = false
	var targets: Array[SimEnemy] = []
	var hit_ids: Array[int] = []
	for enemy in enemies:
		if not enemy.alive or enemy.flying:
			continue
		if absi(enemy.lane - shot.lane) > 1:
			continue
		if absi(enemy.pos_x - shot.impact_x) > shot.splash_radius:
			continue
		targets.append(enemy)
		hit_ids.append(enemy.id)

	_emit(EVENT_PROJECTILE_IMPACT, {
		"projectile_id": shot.id,
		"kind": shot.kind,
		"lane": shot.lane,
		"x": shot.impact_x,
		"hit_enemy_ids": hit_ids,
		"source_flora_id": shot.source_flora_id,
		"is_lobbed": true,
	})
	for target in targets:
		_damage_enemy(target, shot.damage, shot.ignores_armor, shot.kind, shot.source_flora_id)


func _damage_enemy(enemy: SimEnemy, raw_damage: int, ignores_armor: bool, source_kind: StringName, source_flora_id: int) -> int:
	if not enemy.alive:
		return 0
	# Mini-boss weak point: a staggered charger takes 3/2 damage with armor ignored.
	var weak_point: bool = enemy.behavior == &"charger" and enemy.boss_state == SimEnemy.BOSS_STAGGERED
	var effective_raw: int = raw_damage
	var effective_ignores: bool = ignores_armor
	if weak_point:
		effective_raw = (raw_damage * SimConstants.WEAK_POINT_DAMAGE_NUM) / SimConstants.WEAK_POINT_DAMAGE_DEN
		effective_ignores = true
	var absorbed: int = 0
	if not effective_ignores and enemy.armor > 0:
		absorbed = mini(enemy.armor, maxi(effective_raw - 1, 0))
	var amount: int = maxi(effective_raw - absorbed, 1)
	enemy.hp = maxi(enemy.hp - amount, 0)

	_emit(EVENT_ENEMY_HIT, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"amount": amount,
		"raw_damage": effective_raw,
		"armor_absorbed": absorbed,
		"weak_point": weak_point,
		"hp": enemy.hp,
		"source": source_kind,
		"source_flora_id": source_flora_id,
	})

	if enemy.hp <= 0:
		enemy.alive = false
		enemies_killed += 1
		enemies_removed += 1
		_on_enemy_left_field(enemy)
		_emit(EVENT_ENEMY_DIED, {
			"enemy_id": enemy.id,
			"kind": enemy.kind,
			"lane": enemy.lane,
			"x": enemy.pos_x,
			"source": source_kind,
			"source_flora_id": source_flora_id,
		})
		_maybe_split_bloater(enemy)
		return amount

	# Mini-boss phase 2 triggers at <= half HP (first time only).
	if enemy.behavior == &"charger" and enemy.boss_phase < 2 and enemy.hp * 2 <= enemy.max_hp:
		_enter_boss_phase_two(enemy)
	return amount


func _maybe_split_bloater(enemy: SimEnemy) -> void:
	if enemy.behavior != &"bloater":
		return
	var def: EnemyDef = _enemy_defs.get(enemy.kind, null) as EnemyDef
	if def == null or def.split_count <= 0:
		return
	# Chilled at the moment of death or felled quickly after spawning: no split.
	if enemy.chill_ticks_left > 0:
		return
	if current_tick - enemy.spawn_tick < def.quick_kill_ticks:
		return
	var entries: Array[Dictionary] = []
	for i in def.split_count:
		var offset: int = -120 if i % 2 == 0 else 120
		entries.append({
			"kind": def.split_kind,
			"lane": enemy.lane,
			"pos_x": enemy.pos_x + offset,
		})
	_schedule_children(entries, enemy.wave_index, def.split_delay_ticks, enemy.id)
	_emit(EVENT_ENEMY_SPLIT, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"resolve_tick": current_tick + maxi(def.split_delay_ticks, 0),
		"children": entries.size(),
	})


## Queues child enemies (Bloater splits, mini-boss summons) to spawn at
## `current_tick + delay_ticks`. Wave children immediately raise the wave's
## total_spawns; the regular spawn step later raises spawned/alive, so the
## wave cannot clear while children are pending.
func _schedule_children(entries: Array[Dictionary], wave_index: int, delay_ticks: int, parent_id: int) -> void:
	if entries.is_empty():
		return
	if wave_index > 0 and wave_index <= waves.size():
		var wave: Dictionary = waves[wave_index - 1]
		wave["total_spawns"] = int(wave["total_spawns"]) + entries.size()
	var resolve_tick: int = current_tick + maxi(delay_ticks, 0)
	for entry in entries:
		_pending_children.append({
			"resolve_tick": resolve_tick,
			"order": _next_pending_order,
			"kind": StringName(str(entry["kind"])),
			"lane": int(entry["lane"]),
			"pos_x": int(entry["pos_x"]),
			"wave_index": wave_index,
			"parent_id": parent_id,
		})
		_next_pending_order += 1


func _update_enemies() -> void:
	var snapshot: Array[SimEnemy] = []
	snapshot.assign(enemies)
	for enemy in snapshot:
		if not enemy.alive:
			continue
		if enemy.attack_cooldown > 0:
			enemy.attack_cooldown -= 1

		# SHADE regeneration: ground Gloam inside a shade cell heal 1 HP every 20 ticks.
		if enemy.hp < enemy.max_hp and not enemy.flying \
				and current_tick % SimConstants.SHADE_REGEN_INTERVAL_TICKS == 0 \
				and _terrain_at_x(enemy.lane, enemy.pos_x) == SimGrid.Terrain.SHADE:
			enemy.hp = mini(enemy.hp + SimConstants.SHADE_REGEN_AMOUNT, enemy.max_hp)

		match enemy.behavior:
			&"flyer":
				enemy.pos_x -= _enemy_move_speed(enemy, enemy.speed)
			&"charger":
				_update_charger(enemy)
			&"spitter":
				_update_spitter(enemy)
			_:
				_update_walker(enemy)

		if enemy.chill_ticks_left > 0:
			enemy.chill_ticks_left -= 1


func _terrain_at_x(lane: int, pos_x: int) -> int:
	var column: int = SimConstants.x_to_grid_column(pos_x)
	if column < 0:
		return SimGrid.Terrain.LOAM
	return grid.get_terrain(lane, column)


## Effective per-tick movement for an enemy. Applied in this order:
## Deep Night +1 speed (non-boss), pond halving (ground only), chill 2/3 (min 1).
func _enemy_move_speed(enemy: SimEnemy, base_speed: int) -> int:
	var speed: int = base_speed
	if get_dusk_phase() == SimConstants.DUSK_DEEP_NIGHT and enemy.behavior != &"charger":
		speed += SimConstants.DEEP_NIGHT_SPEED_BONUS
	if not enemy.flying and _terrain_at_x(enemy.lane, enemy.pos_x) == SimGrid.Terrain.POND:
		speed = maxi(speed / SimConstants.POND_SPEED_DIVISOR, 1)
	if enemy.chill_ticks_left > 0:
		speed = maxi((speed * SimConstants.CHILL_SPEED_NUM) / SimConstants.CHILL_SPEED_DEN, 1)
	return maxi(speed, 1)


func _flora_def_of(plant: SimFlora) -> FloraDef:
	return _flora_defs.get(plant.kind, null) as FloraDef


func _flora_is_blocker(plant: SimFlora) -> bool:
	var def: FloraDef = _flora_def_of(plant)
	return def != null and def.behavior == &"blocker"


## Ground walkers: flyer exclusion is handled by the caller. Burrowers tunnel
## under the first blocker they contact (unless STONE sits directly beyond it).
func _update_walker(enemy: SimEnemy) -> void:
	var target: SimFlora = _engageable_flora(enemy)
	if target != null and _try_burrow(enemy, target):
		return
	if target == null:
		enemy.pos_x -= _enemy_move_speed(enemy, enemy.speed)
		target = _engageable_flora(enemy)
		if target != null and _try_burrow(enemy, target):
			return
	if target != null and enemy.attack_cooldown <= 0:
		_enemy_attack(enemy, target)


## Spitters (Sporecap): ground creatures that never bite. They walk left until
## the rightmost non-hazard flora ahead of them in their lane is within
## `def.attack_range` (and they are on the lawn, x < GRID_COLUMNS * 1000), then
## stand still and spit every `attack_interval_ticks`. The glob lands
## immediately; its arc in the view is presentation only. Hazards (Caltrop
## Creeper) are never targeted, so a spitter may stand on thorns while it spits.
func _update_spitter(enemy: SimEnemy) -> void:
	var def: EnemyDef = _enemy_defs.get(enemy.kind, null) as EnemyDef
	var attack_range: int = maxi(def.attack_range, 0) if def != null else 0
	var target: SimFlora = _spitter_target(enemy, attack_range)
	if target == null:
		enemy.pos_x -= _enemy_move_speed(enemy, enemy.speed)
		target = _spitter_target(enemy, attack_range)
	if target != null and enemy.attack_cooldown <= 0:
		_enemy_spit(enemy, target)


## The rightmost living non-hazard flora ahead of (or under) a spitter in its
## lane that lies within `attack_range` of it, or null. Requires the spitter to
## be on the lawn already: it walks in from the mist road before it can spit.
func _spitter_target(enemy: SimEnemy, attack_range: int) -> SimFlora:
	if attack_range <= 0 or enemy.pos_x >= SimConstants.GRID_COLUMNS * SimConstants.POS_UNITS_PER_COLUMN:
		return null
	var best: SimFlora = null
	for plant in flora:
		if not plant.alive or plant.lane != enemy.lane:
			continue
		if plant.pos_x > enemy.pos_x:
			continue
		if enemy.pos_x - plant.pos_x > attack_range:
			continue
		var def: FloraDef = _flora_def_of(plant)
		if def != null and def.behavior == &"hazard":
			continue
		if best == null or plant.pos_x > best.pos_x:
			best = plant
	return best


func _enemy_spit(enemy: SimEnemy, plant: SimFlora) -> void:
	enemy.attack_cooldown = maxi(enemy.attack_interval_ticks, 1)
	plant.hp = maxi(plant.hp - enemy.damage, 0)
	_emit(EVENT_FLORA_HIT, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"damage": enemy.damage,
		"hp": plant.hp,
		"enemy_id": enemy.id,
	})
	_emit(EVENT_ENEMY_SPAT, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"flora_id": plant.id,
		"target_kind": plant.kind,
		"column": plant.column,
		"target_x": plant.pos_x,
		"damage": enemy.damage,
		"hp": plant.hp,
	})
	if plant.hp <= 0:
		plant.alive = false
		flora_lost_count += 1
		_emit(EVENT_FLORA_DIED, {
			"flora_id": plant.id,
			"kind": plant.kind,
			"lane": plant.lane,
			"column": plant.column,
			"x": plant.pos_x,
			"reason": "spat",
			"enemy_id": enemy.id,
		})


## Burrower tunnel: passes under the blocker's whole column in one action
## (pos_x -= 1000, no bite, no normal move). Blocked when the cell directly to
## the left of the blocker is STONE.
func _try_burrow(enemy: SimEnemy, plant: SimFlora) -> bool:
	if enemy.behavior != &"burrower" or enemy.burrow_used:
		return false
	if not _flora_is_blocker(plant):
		return false
	var dest_column: int = plant.column - 1
	if dest_column >= 0 and grid.get_terrain(enemy.lane, dest_column) == SimGrid.Terrain.STONE:
		return false
	enemy.burrow_used = true
	enemy.pos_x -= SimConstants.POS_UNITS_PER_COLUMN
	_emit(EVENT_ENEMY_BURROWED, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"flora_id": plant.id,
		"column": plant.column,
	})
	return true


## The Rootbound Stag state machine (see RULES_SPEC v3 for the exact order).
func _update_charger(enemy: SimEnemy) -> void:
	var def: EnemyDef = _enemy_defs.get(enemy.kind, null) as EnemyDef
	if def == null or def.behavior != &"charger":
		_update_walker(enemy)
		return
	var phase_two: bool = enemy.boss_phase >= 2

	match enemy.boss_state:
		SimEnemy.BOSS_WALK:
			if enemy.boss_timer > 0:
				enemy.boss_timer -= 1
			var target: SimFlora = _engageable_flora(enemy)
			if target == null:
				enemy.pos_x -= _enemy_move_speed(enemy, enemy.speed)
				target = _engageable_flora(enemy)
			if target != null and enemy.attack_cooldown <= 0:
				_enemy_attack(enemy, target)
			if enemy.boss_timer <= 0:
				enemy.boss_state = SimEnemy.BOSS_TELEGRAPH
				enemy.boss_timer = maxi(def.telegraph_ticks_p2 if phase_two else def.telegraph_ticks, 1)
				_emit(EVENT_BOSS_TELEGRAPH, {
					"enemy_id": enemy.id,
					"kind": enemy.kind,
					"lane": enemy.lane,
					"x": enemy.pos_x,
					"duration_ticks": enemy.boss_timer,
					"phase": enemy.boss_phase,
				})
		SimEnemy.BOSS_TELEGRAPH:
			enemy.boss_timer -= 1
			if enemy.boss_timer <= 0:
				enemy.boss_state = SimEnemy.BOSS_CHARGE
				_emit(EVENT_BOSS_CHARGE_STARTED, {
					"enemy_id": enemy.id,
					"kind": enemy.kind,
					"lane": enemy.lane,
					"x": enemy.pos_x,
					"speed": def.charge_speed_p2 if phase_two else def.charge_speed,
					"phase": enemy.boss_phase,
				})
		SimEnemy.BOSS_CHARGE:
			var charge_speed: int = def.charge_speed_p2 if phase_two else def.charge_speed
			enemy.pos_x -= _enemy_move_speed(enemy, maxi(charge_speed, 1))
			var column: int = SimConstants.x_to_grid_column(enemy.pos_x)
			var victim: SimFlora = null
			if column >= 0 and enemy.pos_x <= SimConstants.flora_contact_x(column):
				victim = get_flora_at(enemy.lane, column)
			if victim != null:
				_boss_impact(enemy, victim, def)
		SimEnemy.BOSS_STAGGERED:
			enemy.boss_timer -= 1
			if enemy.boss_timer <= 0:
				enemy.boss_state = SimEnemy.BOSS_WALK
				enemy.boss_timer = maxi(def.charge_cooldown_ticks_p2 if phase_two else def.charge_cooldown_ticks, 0)

	# Phase 2 summon timer runs in every state (walk, telegraph, charge, stagger).
	if phase_two and def.summon_count > 0 and def.summon_interval_ticks > 0:
		enemy.boss_summon_timer -= 1
		if enemy.boss_summon_timer <= 0:
			enemy.boss_summon_timer = def.summon_interval_ticks
			_boss_summon(enemy, def)


func _boss_impact(enemy: SimEnemy, plant: SimFlora, def: EnemyDef) -> void:
	enemy.boss_state = SimEnemy.BOSS_STAGGERED
	enemy.boss_timer = maxi(def.stagger_ticks, 1)
	plant.hp = maxi(plant.hp - def.charge_damage, 0)
	_emit(EVENT_FLORA_HIT, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"damage": def.charge_damage,
		"hp": plant.hp,
		"enemy_id": enemy.id,
	})
	var destroyed: bool = plant.hp <= 0
	if destroyed:
		plant.alive = false
		flora_lost_count += 1
		_emit(EVENT_FLORA_DIED, {
			"flora_id": plant.id,
			"kind": plant.kind,
			"lane": plant.lane,
			"column": plant.column,
			"x": plant.pos_x,
			"reason": "stampede",
			"enemy_id": enemy.id,
		})
	_emit(EVENT_BOSS_IMPACT, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"flora_id": plant.id,
		"column": plant.column,
		"destroyed": destroyed,
		"stagger_ticks": enemy.boss_timer,
		"phase": enemy.boss_phase,
	})
	_emit(EVENT_BOSS_STAGGERED, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"duration_ticks": enemy.boss_timer,
	})


func _enter_boss_phase_two(enemy: SimEnemy) -> void:
	enemy.boss_phase = 2
	var def: EnemyDef = _enemy_defs.get(enemy.kind, null) as EnemyDef
	_emit(EVENT_BOSS_PHASE_CHANGED, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"phase": 2,
		"hp": enemy.hp,
		"max_hp": enemy.max_hp,
	})
	if def != null and def.summon_count > 0:
		_boss_summon(enemy, def)
		enemy.boss_summon_timer = maxi(def.summon_interval_ticks, 1)


## Summons `def.summon_count` of `def.summon_kind` from the mist road (SPAWN_X),
## one per adjacent lane alternating (edge lanes send both to their single
## adjacent lane). They spawn at the next tick's spawn step (pending queue).
func _boss_summon(enemy: SimEnemy, def: EnemyDef) -> void:
	var lanes: Array[int] = []
	if enemy.lane - 1 >= 0:
		lanes.append(enemy.lane - 1)
	if enemy.lane + 1 < _lanes:
		lanes.append(enemy.lane + 1)
	if lanes.is_empty():
		lanes.append(enemy.lane)
	var entries: Array[Dictionary] = []
	for i in def.summon_count:
		entries.append({
			"kind": def.summon_kind,
			"lane": lanes[i % lanes.size()],
			"pos_x": SimConstants.SPAWN_X,
		})
	_schedule_children(entries, enemy.wave_index, 0, enemy.id)


## The flora an enemy is currently in biting range of, or null. Ground hazards
## (Caltrop Creeper) never block and are never targeted.
func _engageable_flora(enemy: SimEnemy) -> SimFlora:
	var column: int = SimConstants.x_to_grid_column(enemy.pos_x)
	if column < 0:
		return null
	if enemy.pos_x > SimConstants.flora_contact_x(column):
		return null
	var plant: SimFlora = get_flora_at(enemy.lane, column)
	if plant == null:
		return null
	var def: FloraDef = _flora_def_of(plant)
	if def != null and def.behavior == &"hazard":
		return null
	return plant


func _enemy_attack(enemy: SimEnemy, plant: SimFlora) -> void:
	enemy.attack_cooldown = maxi(enemy.attack_interval_ticks, 1)
	plant.hp = maxi(plant.hp - enemy.damage, 0)
	_emit(EVENT_FLORA_HIT, {
		"flora_id": plant.id,
		"kind": plant.kind,
		"lane": plant.lane,
		"column": plant.column,
		"x": plant.pos_x,
		"damage": enemy.damage,
		"hp": plant.hp,
		"enemy_id": enemy.id,
	})
	if plant.hp <= 0:
		plant.alive = false
		flora_lost_count += 1
		_emit(EVENT_FLORA_DIED, {
			"flora_id": plant.id,
			"kind": plant.kind,
			"lane": plant.lane,
			"column": plant.column,
			"x": plant.pos_x,
			"reason": "eaten",
			"enemy_id": enemy.id,
		})


func _step_threshold() -> void:
	while not is_lost:
		var reach_index: int = -1
		for i in enemies.size():
			var enemy: SimEnemy = enemies[i]
			if enemy.alive and enemy.pos_x <= SimConstants.THRESHOLD_X:
				reach_index = i
				break
		if reach_index == -1:
			break
		_resolve_threshold(enemies[reach_index])


func _resolve_threshold(enemy: SimEnemy) -> void:
	var lane: int = enemy.lane
	var stone: SimWardstone = wardstones[lane]

	if stone.armed:
		stone.armed = false
		stone.triggered_tick = current_tick
		wardstones_triggered_count += 1

		var swept: Array[SimEnemy] = []
		var swept_ids: Array[int] = []
		for other in enemies:
			if other.alive and other.lane == lane:
				other.alive = false
				swept.append(other)
				swept_ids.append(other.id)
				enemies_removed += 1
				_on_enemy_left_field(other)

		_emit(EVENT_WARDSTONE_TRIGGERED, {
			"lane": lane,
			"trigger_enemy_id": enemy.id,
			"enemy_ids": swept_ids,
		})
		for other in swept:
			_emit(EVENT_ENEMY_REMOVED, {
				"enemy_id": other.id,
				"kind": other.kind,
				"lane": other.lane,
				"reason": "wardstone",
			})
	else:
		enemy.alive = false
		enemies_removed += 1
		_on_enemy_left_field(enemy)
		is_lost = true
		lost_tick = current_tick
		breached_lane = lane
		_emit(EVENT_ENEMY_REMOVED, {
			"enemy_id": enemy.id,
			"kind": enemy.kind,
			"lane": lane,
			"reason": "breach",
		})
		_emit(EVENT_LANE_BREACHED, {
			"lane": lane,
			"enemy_id": enemy.id,
			"kind": enemy.kind,
		})


func _compact_entities() -> void:
	var i: int = 0
	while i < projectiles.size():
		if projectiles[i].alive:
			i += 1
		else:
			projectiles.remove_at(i)

	i = 0
	while i < flora.size():
		if flora[i].alive:
			i += 1
		else:
			flora.remove_at(i)

	i = 0
	while i < enemies.size():
		if enemies[i].alive:
			i += 1
		else:
			enemies.remove_at(i)


func _process_wave_progress() -> void:
	if is_lost or is_won or waves.is_empty():
		return

	for wave in waves:
		if bool(wave["cleared"]) or not bool(wave["started"]):
			continue
		if int(wave["spawned"]) >= int(wave["total_spawns"]) and int(wave["alive"]) <= 0:
			wave["cleared"] = true
			_emit(EVENT_WAVE_CLEARED, {
				"wave_index": int(wave["index"]),
				"total_waves": waves.size(),
			})

	var all_cleared: bool = true
	for wave in waves:
		if not bool(wave["cleared"]):
			all_cleared = false
			break
	if all_cleared:
		is_won = true
		won_tick = current_tick
		_emit(EVENT_BATTLE_WON, {"tick": current_tick, "waves": waves.size()})


func _on_enemy_left_field(enemy: SimEnemy) -> void:
	if enemy.wave_index > 0 and enemy.wave_index <= waves.size():
		var wave: Dictionary = waves[enemy.wave_index - 1]
		wave["alive"] = maxi(int(wave["alive"]) - 1, 0)


# ---------------------------------------------------------------------------
# Setup helpers
# ---------------------------------------------------------------------------

func _load_loadout(raw_loadout: Variant) -> void:
	if raw_loadout is Array and not raw_loadout.is_empty():
		for raw_kind in raw_loadout:
			var kind: StringName = StringName(str(raw_kind))
			if not loadout.has(kind):
				loadout.append(kind)
	else:
		loadout = M1Catalog.default_loadout()
	for kind in loadout:
		_card_ready_tick[kind] = 0


func _resolve_spawn_spec(entry: Dictionary, at_tick: int) -> Dictionary:
	var kind: StringName = StringName(str(entry.get("kind", "gloamling")))
	var lane: int = int(entry.get("lane", -1))
	var def: EnemyDef = _enemy_defs.get(kind, null) as EnemyDef

	var speed: int = int(entry.get("speed", def.speed if def != null else _enemy_speed_default))
	var hp: int = int(entry.get("hp", def.max_hp if def != null else SimConstants.DEFAULT_ENEMY_HP))
	var damage: int = int(entry.get("damage", def.damage if def != null else SimConstants.DEFAULT_ENEMY_DAMAGE))
	var interval: int = int(entry.get("attack_interval_ticks", def.attack_interval_ticks if def != null else SimConstants.DEFAULT_ENEMY_ATTACK_INTERVAL))
	var armor: int = int(entry.get("armor", def.armor if def != null else 0))

	if at_tick < 1 or lane < 0 or lane >= _lanes or speed <= 0 or hp <= 0 or interval <= 0 or armor < 0 or damage < 0:
		push_warning("BattleSim: ignoring invalid spawn spec %s" % str(entry))
		return {}

	return {
		"tick": at_tick,
		"kind": kind,
		"lane": lane,
		"pos_x": int(entry.get("x", SimConstants.SPAWN_X)),
		"speed": speed,
		"hp": hp,
		"damage": damage,
		"attack_interval_ticks": interval,
		"armor": armor,
		"wave_index": 0,
		"order": 0,
	}


func _load_spawns(raw_spawns: Variant) -> void:
	if not (raw_spawns is Array):
		return
	for raw_entry in raw_spawns:
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = raw_entry
		var spec: Dictionary = _resolve_spawn_spec(entry, int(entry.get("tick", 0)))
		if spec.is_empty():
			continue
		spec["wave_index"] = 0
		spec["order"] = _spawns.size()
		_spawns.append(spec)


func _load_waves(raw_waves: Variant) -> void:
	if not (raw_waves is Array):
		return
	for raw_wave in raw_waves:
		if not (raw_wave is Dictionary):
			continue
		var wave_entry: Dictionary = raw_wave
		var start_tick: int = int(wave_entry.get("start_tick", 0))
		var raw_spawns: Variant = wave_entry.get("spawns", [])
		if start_tick < 1 or not (raw_spawns is Array) or raw_spawns.is_empty():
			push_warning("BattleSim: ignoring invalid wave spec %s" % str(wave_entry))
			continue

		var specs: Array[Dictionary] = []
		for raw_entry in raw_spawns:
			if not (raw_entry is Dictionary):
				continue
			var entry: Dictionary = raw_entry
			var delay: int = int(entry.get("delay", 0))
			if delay < 0:
				push_warning("BattleSim: ignoring spawn with negative delay %s" % str(entry))
				continue
			var spec: Dictionary = _resolve_spawn_spec(entry, start_tick + delay)
			if spec.is_empty():
				continue
			specs.append(spec)

		if specs.is_empty():
			push_warning("BattleSim: ignoring wave with no valid spawns %s" % str(wave_entry))
			continue

		var index: int = waves.size() + 1
		waves.append({
			"index": index,
			"start_tick": start_tick,
			"total_spawns": specs.size(),
			"spawned": 0,
			"alive": 0,
			"started": false,
			"cleared": false,
		})
		for spec in specs:
			spec["wave_index"] = index
			spec["order"] = _spawns.size()
			_spawns.append(spec)


func _spawn_less(a: Dictionary, b: Dictionary) -> bool:
	if int(a["tick"]) != int(b["tick"]):
		return int(a["tick"]) < int(b["tick"])
	return int(a["order"]) < int(b["order"])


func _emit(event_type: StringName, data: Dictionary) -> void:
	_events.append(SimEvent.new(event_type, current_tick, data))
