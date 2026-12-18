class_name BattleSim
extends RefCounted
## Deterministic, headless battle simulation.
##
## The sim owns all gameplay state and advances in fixed 60 Hz ticks, driven
## only by `tick()` calls and queued commands. It never reads wall-clock time,
## input devices, scene nodes, engine physics, or unseeded randomness.
## See docs/RULES_SPEC.md for the authoritative tick contract.
##
## M1 scope: M0 rules plus flora placement/cards, Lanternbud production,
## Thistle Slinger direct shots, Cinderbloom lobbed splash, Bramble Bulwark
## blocking, enemy bites, waves, and victory.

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

# --- Internal runtime state ---
var _next_lumen_tick: int = 180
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
func _init(seed_value: int, config: Dictionary = {}) -> void:
	rng = SimRng.new(seed_value, int(config.get("rng_stream", 0)))
	grid = SimGrid.new()
	_lanes = grid.lanes()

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
	while _next_spawn_index < _spawns.size():
		var spec: Dictionary = _spawns[_next_spawn_index]
		if int(spec["tick"]) > current_tick:
			break
		_next_spawn_index += 1
		_spawn_enemy(spec)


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
		"wave_index": enemy.wave_index,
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
		_next_lumen_tick += _lumen_interval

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
			&"lobber":
				_update_lobber(plant, def)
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
	_spawn_lumen_drop(plant.lane, plant.pos_x, def.produce_value, _lumen_ttl, &"lanternbud", plant.id)
	plant.produce_timer = maxi(def.produce_interval_ticks, 1)


func _find_target_for_flora(plant: SimFlora) -> SimEnemy:
	# Nearest-to-threshold living enemy in the same lane, to the right of the flora.
	# Ties keep the earlier enemy in array order (strict '<').
	var best: SimEnemy = null
	var best_x: int = 0
	for enemy in enemies:
		if not enemy.alive or enemy.lane != plant.lane:
			continue
		if enemy.pos_x <= plant.pos_x:
			continue
		if best == null or enemy.pos_x < best_x:
			best = enemy
			best_x = enemy.pos_x
	return best


func _update_shooter(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var target: SimEnemy = _find_target_for_flora(plant)
	if target == null:
		return
	var shot := SimProjectile.new()
	shot.id = _next_projectile_id
	_next_projectile_id += 1
	shot.kind = def.projectile_kind
	shot.lane = plant.lane
	shot.start_x = plant.pos_x + 120
	shot.pos_x = shot.start_x
	shot.speed = maxi(def.projectile_speed, 1)
	shot.damage = def.damage
	shot.source_flora_id = plant.id
	shot.target_id = target.id
	shot.is_lobbed = false
	shot.ignores_armor = def.ignores_armor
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


func _update_lobber(plant: SimFlora, def: FloraDef) -> void:
	if plant.attack_cooldown > 0:
		return
	var target: SimEnemy = _find_target_for_flora(plant)
	if target == null:
		return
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
	shot.total_flight_ticks = maxi(def.flight_ticks, 1)
	shot.flight_ticks_left = shot.total_flight_ticks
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
		if not enemy.alive:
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
	var absorbed: int = 0
	if not ignores_armor and enemy.armor > 0:
		absorbed = mini(enemy.armor, maxi(raw_damage - 1, 0))
	var amount: int = maxi(raw_damage - absorbed, 1)
	enemy.hp = maxi(enemy.hp - amount, 0)

	_emit(EVENT_ENEMY_HIT, {
		"enemy_id": enemy.id,
		"kind": enemy.kind,
		"lane": enemy.lane,
		"x": enemy.pos_x,
		"amount": amount,
		"raw_damage": raw_damage,
		"armor_absorbed": absorbed,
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
	return amount


func _update_enemies() -> void:
	var snapshot: Array[SimEnemy] = []
	snapshot.assign(enemies)
	for enemy in snapshot:
		if not enemy.alive:
			continue
		if enemy.attack_cooldown > 0:
			enemy.attack_cooldown -= 1

		var target: SimFlora = _engageable_flora(enemy)
		if target == null:
			enemy.pos_x -= enemy.speed
			target = _engageable_flora(enemy)

		if target != null and enemy.attack_cooldown <= 0:
			_enemy_attack(enemy, target)


## The flora an enemy is currently in biting range of, or null.
func _engageable_flora(enemy: SimEnemy) -> SimFlora:
	var column: int = SimConstants.x_to_grid_column(enemy.pos_x)
	if column < 0:
		return null
	if enemy.pos_x > SimConstants.flora_contact_x(column):
		return null
	return get_flora_at(enemy.lane, column)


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
