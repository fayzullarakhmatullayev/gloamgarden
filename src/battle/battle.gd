extends Node2D
## Battle controller for the Hearthgarden vertical slice (M2).
##
## Owns the deterministic BattleSim and bridges it to the presentation layer:
##   - fixed-timestep stepping at 60 Hz with a speed multiplier and accumulator
##   - mouse/keyboard/tool/ability input translated into simulation commands
##   - simulation events forwarded to the world view, the HUD and the Sfx director
##   - pause / win / lose flow, retry, next-garden flow and progress recording
## The simulation never reads anything from this script; all player actions
## are queued commands and the view only reacts to drained events.

const SPEEDS: Array[float] = [1.0, 1.5, 2.0]
const SPEED_LABELS: Array[String] = ["Speed 1x", "Speed 1.5x", "Speed 2x"]
const TICK_DELTA: float = 1.0 / float(SimConstants.TICK_RATE)
const MAX_FRAME_DELTA: float = 0.1
const MAX_TICKS_PER_FRAME: int = 30
const HINT_OVERRIDE_SECONDS: float = 2.2
const TITLE_SCENE: String = "res://src/ui/main_menu.tscn"
const LEVEL_SELECT_SCENE: String = "res://src/ui/level_select.tscn"
const BRIEFING_SCENE: String = "res://src/ui/briefing.tscn"
const BATTLE_SCENE: String = "res://src/battle/battle.tscn"

var sim: BattleSim = null
var view: BattleView = null
var hud: BattleHud = null

var level_id: StringName = M2Catalog.LEVEL_1_1
var level_cfg: Dictionary = {}
var ability_names: Array[StringName] = []

# Presentation-facing input state (read by the view each frame).
var hovered_cell: Vector2i = Vector2i(-1, -1)
var hovered_drop_id: int = -1
var selected_card: int = -1
var shovel_active: bool = false
var paused: bool = false
## Ability currently waiting for a lane click (e.g. &"dawnlance"), or &"".
var targeting_ability: StringName = &""

## Dev/capture hook: when set to a non-negative position, hover logic uses
## this point instead of the OS mouse cursor. Leave at (-1, -1) in normal play.
var debug_hover_pos: Vector2 = Vector2(-1.0, -1.0)

var _speed_index: int = 0
var _accumulator: float = 0.0
var _result_shown: bool = false
var _hint_override: Dictionary = {}
var _ability_was_ready: Dictionary = {}  # ability -> bool (for the "ready" chime)
var _result_new_best: bool = false
var _hud_built: bool = false
var _flyer_hint_shown: bool = false

# Performance overlay sampling.
var _perf_enabled: bool = false
var _perf_window_time: float = 0.0
var _perf_window_frames: int = 0
var _perf_window_ticks: int = 0
var _perf_window_tick_usec: int = 0


func _ready() -> void:
	view = BattleView.new()
	view.name = "BattleView"
	view.controller = self
	add_child(view)

	hud = BattleHud.new()
	hud.name = "BattleHud"
	add_child(hud)
	hud.card_pressed.connect(_on_card_pressed)
	hud.shovel_pressed.connect(_on_shovel_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.resume_pressed.connect(_on_resume_pressed)
	hud.retry_pressed.connect(_on_retry_pressed)
	hud.title_pressed.connect(_on_title_pressed)
	hud.next_level_pressed.connect(_on_next_level_pressed)
	hud.level_select_pressed.connect(_on_level_select_pressed)
	hud.ability_pressed.connect(_on_ability_pressed)

	_start_level(BattleLaunch.current_or_default())
	hud.set_speed_text(SPEED_LABELS[_speed_index])
	Audio.music(self, true)


## Builds a fresh simulation for `id` (used on first load and when moving to
## the next garden). HUD controls are built once and re-populated afterwards.
func _start_level(id: StringName) -> void:
	level_id = id
	level_cfg = M2Catalog.level(level_id)
	if level_cfg.is_empty():
		level_id = M2Catalog.LEVEL_1_1
		level_cfg = M2Catalog.level(level_id)
	# Loadout: the six cards chosen on the briefing when they belong to this
	# garden; otherwise (or on retry, which keeps the same battle's choice)
	# the garden's recommended six. The sim hashes the loadout with its state.
	var chosen: Array[StringName] = M2Catalog.default_loadout(level_id)
	if level_id == BattleLaunch.level_id and not BattleLaunch.loadout.is_empty():
		chosen = M2Catalog.resolve_loadout(level_id, BattleLaunch.loadout)
	level_cfg["loadout"] = chosen
	BattleLaunch.launch(level_id, chosen)
	var seed_value: int = M2Catalog.level_seed(level_id)
	sim = BattleSim.new(seed_value, level_cfg)
	ability_names.clear()
	for key in (level_cfg.get("abilities", {}) as Dictionary).keys():
		ability_names.append(StringName(str(key)))
	_ability_was_ready.clear()
	for ability in ability_names:
		_ability_was_ready[ability] = true
	_accumulator = 0.0
	paused = false
	_result_shown = false
	_result_new_best = false
	_speed_index = 0
	_cancel_tool()
	_hint_override = {}
	_flyer_hint_shown = false
	hovered_cell = Vector2i(-1, -1)
	hovered_drop_id = -1
	if not _hud_built:
		hud.build(sim, level_cfg, ability_names)
		_hud_built = true
	else:
		hud.rebuild(sim, level_cfg, ability_names)
		hud.hide_result()
		hud.set_speed_text(SPEED_LABELS[_speed_index])
	if view != null:
		view.reset()
		view.queue_redraw()


func _process(delta: float) -> void:
	var frame_delta: float = minf(delta, MAX_FRAME_DELTA)

	_step_simulation(frame_delta)
	_update_hover()
	_update_hint()
	_check_ability_ready_chime()
	_update_perf(frame_delta)
	view.queue_redraw()


# ---------------------------------------------------------------------------
# Simulation stepping
# ---------------------------------------------------------------------------

func _step_simulation(frame_delta: float) -> void:
	if not sim.is_finished() and not paused:
		_accumulator += frame_delta * SPEEDS[_speed_index]
		var ticks_run: int = 0
		var batch_start_usec: int = Time.get_ticks_usec()
		while _accumulator >= TICK_DELTA and ticks_run < MAX_TICKS_PER_FRAME:
			_accumulator -= TICK_DELTA
			sim.tick()
			ticks_run += 1
			if sim.is_finished():
				break
		if ticks_run > 0:
			_perf_window_tick_usec += Time.get_ticks_usec() - batch_start_usec
			_perf_window_ticks += ticks_run
		if ticks_run >= MAX_TICKS_PER_FRAME:
			# We fell far behind (e.g. after a hitch). Drop the backlog rather
			# than spiralling; the simulation itself is unaffected.
			_accumulator = 0.0
		_handle_events()

	if sim.is_finished() and not _result_shown:
		_result_shown = true
		_cancel_tool()
		_lower_hints_clear()
		_finish_battle()


func _finish_battle() -> void:
	var seconds: float = float(sim.won_tick if sim.is_won else sim.current_tick) / float(SimConstants.TICK_RATE)
	_result_new_best = false
	if sim.is_won:
		_result_new_best = ProgressStore.mark_cleared(level_id, seconds)
	hud.set_result_context(M2Catalog.next_level_id(level_id) != &"", seconds, _result_new_best)
	hud.show_result(sim)


func _handle_events() -> void:
	if sim.pending_event_count() <= 0:
		return
	var events: Array[SimEvent] = sim.drain_events()
	for event in events:
		if view != null:
			view.on_sim_event(event)
		_play_event_sound(event)
		if event.type == BattleSim.EVENT_COMMAND_REJECTED:
			var reason: StringName = StringName(str(event.data.get("reason", "")))
			if reason != &"unknown_command":
				var info: Dictionary = _rejection_hint(reason)
				_show_hint_override(str(info["title"]), str(info["body"]))
				Audio.ui(self, &"ui_deny", -4.0)


## Maps simulation events to procedural sound effects.
func _play_event_sound(event: SimEvent) -> void:
	var data: Dictionary = event.data
	match event.type:
		BattleSim.EVENT_FLORA_PLANTED:
			Audio.sfx(self, &"plant", -4.0)
		BattleSim.EVENT_FLORA_HIT:
			Audio.sfx(self, &"flora_hit", -6.0)
		BattleSim.EVENT_FLORA_DIED:
			Audio.sfx(self, &"flora_die", -3.0)
		BattleSim.EVENT_FLORA_REMOVED:
			Audio.sfx(self, &"shovel", -3.0)
		BattleSim.EVENT_FLORA_HEALED:
			Audio.sfx(self, &"heal", -6.0)
		BattleSim.EVENT_FLORA_PULSED:
			var behavior: StringName = StringName(str(data.get("behavior", &"pulser")))
			var hits: Array = data.get("hit_enemy_ids", [])
			if behavior == &"hazard":
				if not hits.is_empty():
					Audio.sfx(self, &"caltrop", -8.0)
			elif not hits.is_empty():
				Audio.sfx(self, &"hit_chill", -8.0)
		BattleSim.EVENT_BEAM_FIRED:
			Audio.sfx(self, &"beam_fire", -2.0)
		BattleSim.EVENT_ENEMY_SPAWNED:
			if StringName(str(data.get("behavior", &"walker"))) == &"flyer":
				Audio.sfx(self, &"enemy_fly", -8.0)
		BattleSim.EVENT_ENEMY_HIT:
			var source_kind: StringName = StringName(str(data.get("source", &"")))
			if bool(data.get("weak_point", false)):
				Audio.sfx(self, &"boss_weak_hit", -1.0)
			elif source_kind != &"beam" and source_kind != &"dawnlance":
				Audio.sfx(self, &"hit_soft", -10.0)
		BattleSim.EVENT_ENEMY_DIED:
			if StringName(str(data.get("kind", &""))) == M2Catalog.ROOTBOUND_STAG:
				Audio.sfx(self, &"boss_die", -1.0)
			else:
				Audio.sfx(self, &"enemy_die", -7.0)
		BattleSim.EVENT_ENEMY_SPLIT:
			Audio.sfx(self, &"enemy_split", -4.0)
		BattleSim.EVENT_ENEMY_BURROWED:
			Audio.sfx(self, &"enemy_burrow", -3.0)
		BattleSim.EVENT_ENEMY_SPAT:
			Audio.sfx(self, &"enemy_spit", -6.0)
		BattleSim.EVENT_WARDSTONE_TRIGGERED:
			Audio.sfx(self, &"wardstone_break", 0.0)
		BattleSim.EVENT_LUMEN_SPAWNED:
			Audio.sfx(self, &"lumen_spawn", -10.0)
		BattleSim.EVENT_LUMEN_COLLECTED:
			Audio.sfx(self, &"lumen_collect", -5.0, 1.0 + float(int(data.get("drop_id", 0)) % 3) * 0.03)
		BattleSim.EVENT_LUMEN_EXPIRED:
			Audio.sfx(self, &"lumen_expire", -12.0)
		BattleSim.EVENT_PROJECTILE_FIRED:
			var shot_kind: StringName = StringName(str(data.get("kind", &"thistle")))
			if shot_kind == &"ember":
				Audio.sfx(self, &"shoot_ember", -8.0)
			elif shot_kind == &"petal":
				Audio.sfx(self, &"shoot_petal", -8.0)
			else:
				Audio.sfx(self, &"shoot_thistle", -10.0)
		BattleSim.EVENT_WAVE_STARTED:
			Audio.sfx(self, &"wave_horn", -3.0)
		BattleSim.EVENT_WAVE_CLEARED:
			Audio.sfx(self, &"wave_clear", -6.0)
		BattleSim.EVENT_DUSK_CHANGED:
			if str(data.get("name", "dusk")) == "deep_night":
				Audio.sfx(self, &"deep_night", -3.0)
			else:
				Audio.sfx(self, &"dusk_fall", -3.0)
		BattleSim.EVENT_ABILITY_USED:
			if StringName(str(data.get("ability", &""))) == &"dawnlance":
				Audio.sfx(self, &"ability_dawnlance", -1.0)
			else:
				Audio.sfx(self, &"ability_raincall", -1.0)
		BattleSim.EVENT_BOSS_TELEGRAPH:
			Audio.sfx(self, &"boss_roar", -2.0)
		BattleSim.EVENT_BOSS_CHARGE_STARTED:
			Audio.sfx(self, &"boss_charge", -2.0)
		BattleSim.EVENT_BOSS_IMPACT:
			Audio.sfx(self, &"boss_impact", 0.0)
		BattleSim.EVENT_BOSS_STAGGERED:
			Audio.sfx(self, &"boss_stagger", -2.0)
		BattleSim.EVENT_BOSS_PHASE_CHANGED:
			Audio.sfx(self, &"boss_phase", 0.0)
		BattleSim.EVENT_BATTLE_WON:
			Audio.sfx(self, &"victory", 0.0)


func _check_ability_ready_chime() -> void:
	if paused or _result_shown or sim.is_finished():
		return
	for ability in ability_names:
		var ready: bool = sim.get_ability_cooldown_remaining(ability) == 0
		if ready and not bool(_ability_was_ready.get(ability, true)):
			Audio.ui(self, &"ability_ready", -5.0)
		_ability_was_ready[ability] = ready


# ---------------------------------------------------------------------------
# Hover + hint
# ---------------------------------------------------------------------------

func _logical_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _mouse_in_playfield(mouse_pos: Vector2) -> bool:
	var view_size: Vector2 = _logical_size()
	return mouse_pos.y >= BattleLayout.TOP_BAR_HEIGHT and mouse_pos.y < view_size.y - BattleLayout.BOTTOM_BAR_HEIGHT


func _nearest_drop_at(point: Vector2) -> int:
	var best_id: int = -1
	var best_dist_sq: float = BattleLayout.DROP_CLICK_RADIUS * BattleLayout.DROP_CLICK_RADIUS
	for drop in sim.lumen_drops:
		# Click the star where it is drawn: sky stars fall from the top, Lanternbud
		# stars fade in at their ground nook; both rest in the nook.
		var center: Vector2 = BattleLayout.drop_pos(drop, sim.current_tick)
		var dist_sq: float = center.distance_squared_to(point)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best_id = drop.id
	return best_id


func _update_hover() -> void:
	if paused or _result_shown or sim.is_finished():
		hovered_cell = Vector2i(-1, -1)
		hovered_drop_id = -1
		return
	var mouse_pos: Vector2 = debug_hover_pos if debug_hover_pos.x >= 0.0 else get_viewport().get_mouse_position()
	if not _mouse_in_playfield(mouse_pos):
		hovered_cell = Vector2i(-1, -1)
		hovered_drop_id = -1
		return
	hovered_drop_id = _nearest_drop_at(mouse_pos)
	if hovered_drop_id >= 0:
		hovered_cell = Vector2i(-1, -1)
		return
	var cell: Vector2i = BattleLayout.cell_at(mouse_pos)
	if cell.x < 0 or cell.x >= SimConstants.GRID_LANES or cell.y < 0 or cell.y >= SimConstants.GRID_COLUMNS:
		hovered_cell = Vector2i(-1, -1)
	else:
		hovered_cell = cell


func _has_living_flyer() -> bool:
	for enemy in sim.enemies:
		if enemy.alive and enemy.flying:
			return true
	return false


func _update_hint() -> void:
	var air_alert: bool = _has_living_flyer() and not sim.is_finished()
	# First sighting of a flyer each level: explain the golden wing mark once.
	if air_alert and not _flyer_hint_shown and not paused and not _result_shown:
		_flyer_hint_shown = true
		_show_hint_override("Winged Gloam!", _flyer_hint_body(), 6.5)

	if not _hint_override.is_empty():
		_hint_override["time"] = float(_hint_override["time"]) - get_process_delta_time()
		if float(_hint_override["time"]) > 0.0:
			hud.update_state(sim, selected_card, shovel_active, str(_hint_override["title"]), str(_hint_override["body"]), targeting_ability, air_alert)
			return
		_hint_override = {}

	var title: String = ""
	var body: String = ""
	if targeting_ability != &"":
		var ability_def: Dictionary = sim.get_ability_def(targeting_ability)
		title = "%s \u2014 choose a lane" % str(ability_def.get("display_name", "Ability"))
		body = "%s\nClick any lane to unleash it.  Right-click or Esc to cancel." % str(ability_def.get("description", ""))
	elif shovel_active:
		title = "Shovel"
		body = "Click a planted flora to uproot it. No Lumen is refunded, and its card keeps recharging.\nRight-click or Esc to put the shovel away."
	elif selected_card >= 0 and selected_card < sim.loadout.size():
		var kind: StringName = sim.loadout[selected_card]
		var def: FloraDef = sim.get_flora_def(kind)
		if def != null:
			title = "Planting: %s" % def.display_name
			var wing_note: String = "Can hit flyers (gold wing mark)." if def.hits_flyers() else "Cannot hit flyers."
			body = "%s\n%s  %s  Right-click or Esc to cancel." % [def.description, _flora_stat_line(def), wing_note]
	else:
		if sim.is_finished():
			title = "Battle Over"
			body = "The garden's fate is decided."
		elif not _any_wave_started() and level_id == M2Catalog.LEVEL_1_1:
			var step: Dictionary = _opening_step()
			title = str(step["title"])
			body = str(step["body"])
		elif not _any_wave_started():
			title = str(level_cfg.get("short_name", "Prepare the Garden"))
			body = _intro_hint_body()
		else:
			title = "Hold the Line"
			body = _hold_hint_body()
	hud.update_state(sim, selected_card, shovel_active, title, body, targeting_ability, air_alert)


## First-garden onboarding: three tiny, action-first steps that finish as soon
## as the player has done each one (no wall of text before the first wave).
func _opening_step() -> Dictionary:
	var has_bud: bool = false
	var has_shooter: bool = false
	for plant in sim.flora:
		if not plant.alive:
			continue
		if plant.kind == M2Catalog.LANTERNBUD:
			has_bud = true
		elif plant.kind == M2Catalog.THISTLE_SLINGER:
			has_shooter = true
	if not has_bud:
		return {"title": "Step 1 \u00b7 Plant a Lanternbud", "body": "Press 1 (or click its card), then click a glowing plot on the LEFT. Lanternbuds grow the Lumen that pays for every other flora."}
	if not has_shooter:
		return {"title": "Step 2 \u00b7 Plant a Thistle Slinger", "body": "Press 2 and click a plot in any lane. It shoots down its whole lane \u2014 and it has the gold WING MARK, so it hits flying Gloam too."}
	return {"title": "Step 3 \u00b7 Gather Lumen", "body": "Click the glowing Lumen motes to collect them, and keep planting \u2014 the first wave arrives at 0:40. Right-click cancels \u00b7 Tab speeds up \u00b7 Esc pauses."}


func _flyer_hint_body() -> String:
	var names: Array[String] = []
	for raw_kind in sim.loadout:
		var def: FloraDef = sim.get_flora_def(StringName(raw_kind))
		if def != null and def.hits_flyers():
			names.append(def.display_name)
	return "Gloam Moths fly over blockers and ground shots. Cards with the gold WING MARK can hit them: %s. They are glowing now!" % ", ".join(names)


func _intro_hint_body() -> String:
	var card_count: int = sim.loadout.size()
	var ability_line: String = ""
	if ability_names.has(&"dawnlance") and ability_names.has(&"raincall"):
		ability_line = "  %s Dawnlance (lane blast) \u00b7 %s Raincall (heal + chill)." % [_ability_key_label(&"dawnlance"), _ability_key_label(&"raincall")]
	elif ability_names.has(&"dawnlance"):
		ability_line = "  %s Dawnlance blasts one lane." % _ability_key_label(&"dawnlance")
	return "%s\nPick a card (1\u2013%d or click) and plant it on a plot. Gather Lumen motes by clicking them.%s\nRight-click cancels \u00b7 Tab speed \u00b7 Esc pause." % [
		str(level_cfg.get("blurb", "Plant flora to defend the Wardstones.")), card_count, ability_line,
	]


func _hold_hint_body() -> String:
	var tone: String = "Terrain matters: ponds slow ground Gloam, stone stops Burrowers, shade feeds them, high ground extends reach."
	if level_id == M2Catalog.LEVEL_1_3:
		tone = "When the Rootbound Stag lowers its antlers, brace! After it strikes it staggers \u2014 hit the golden weak point."
	elif level_id == M2Catalog.LEVEL_1_2:
		tone = "Wing-marked cards (Thistle Slinger, Twinbell, Heartroot) hit flyers. Finish Bloaters fast or chill them before they split."
	elif level_id == M2Catalog.LEVEL_1_1:
		tone = "See a gold WING MARK over a Gloam Moth? Its card can hit flyers. Other cards are ground-only."
	return "%s\nWardstones fire once per lane \u2014 a last resort.\nRight-click cancels \u00b7 Tab speed \u00b7 Esc pause." % tone


func _ability_key_label(ability: StringName) -> String:
	var idx: int = ability_names.find(ability)
	if idx < 0:
		return "?"
	var setting: String = "ability_%d" % (idx + 1)
	if InputMap.has_action(setting):
		for ev in InputMap.action_get_events(setting):
			if ev is InputEventKey and not ev.echo:
				var key: InputEventKey = ev
				var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
				return OS.get_keycode_string(code)
	return str(idx + 1)


func _any_wave_started() -> bool:
	for wave in sim.waves:
		if bool(wave.get("started", false)):
			return true
	return false


func _flora_stat_line(def: FloraDef) -> String:
	match def.behavior:
		M2Catalog.PRODUCER:
			return "Yields %d Lumen every %.1f s (first at %.1f s)." % [def.produce_value, SimConstants.ticks_to_seconds(def.produce_interval_ticks), SimConstants.ticks_to_seconds(def.first_produce_ticks)]
		M2Catalog.SHOOTER:
			return "%d damage every %.1f s along its lane." % [def.damage, SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M2Catalog.TWIN_SHOOTER:
			return "%d damage every %.1f s; alternates its own lane and a neighbour lane. Petals strike flyers." % [def.damage, SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M2Catalog.LOBBER:
			return "%d damage every %.1f s in a splash, ignoring armor. Cannot hit flyers." % [def.damage, SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M2Catalog.BLOCKER:
			return "%d HP wall that soaks up bites." % def.max_hp
		M2Catalog.PULSER:
			return "Pulses every %.1f s: chills ground Gloam in a 3\u00d73 patch (chilled foes move at two-thirds speed for %.1f s). Cannot chill the Stag." % [SimConstants.ticks_to_seconds(def.attack_interval_ticks), SimConstants.ticks_to_seconds(def.chill_ticks)]
		M2Catalog.HAZARD:
			return "Thorns cut ground Gloam in its plot for %d damage and chill them %.1f s every %.1f s. Never blocks or gets eaten; flyers pass over." % [def.damage, SimConstants.ticks_to_seconds(def.chill_ticks), SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M2Catalog.BEAM:
			return "%d damage to every Gloam ahead in its lane, piercing armor and hitting flyers. Charges %.1f s (%.1f s from Dusk onward)." % [def.beam_damage, SimConstants.ticks_to_seconds(def.charge_ticks), SimConstants.ticks_to_seconds(def.dusk_charge_ticks)]
	return ""


func _show_hint_override(title: String, body: String, seconds: float = HINT_OVERRIDE_SECONDS) -> void:
	_hint_override = {"title": title, "body": body, "time": seconds}


func _lower_hints_clear() -> void:
	_hint_override = {}


func _rejection_hint(reason: StringName) -> Dictionary:
	match reason:
		&"not_in_loadout":
			return {"title": "Not in your loadout", "body": "That flora is not part of this garden's palette."}
		&"out_of_bounds":
			return {"title": "Outside the garden", "body": "Plant on one of the tilled plots."}
		&"not_plantable":
			return {"title": "Cannot plant there", "body": "Ponds and stone refuse roots. Loam, shade and high ground accept them alike."}
		&"cell_occupied":
			return {"title": "Plot already taken", "body": "Something is already growing here. Shovel it first to replant."}
		&"card_recharging":
			return {"title": "Card recharging", "body": "This seed card is still recovering. Watch the veil rising on its card."}
		&"not_enough_lumen":
			return {"title": "Not enough Lumen", "body": "Gather more glowing Lumen motes, or plant a Lanternbud to make your own."}
		&"no_flora":
			return {"title": "Nothing to shovel", "body": "That plot is empty. Click a planted flora, or right-click to put the shovel away."}
		&"ability_not_ready":
			return {"title": "Ability recharging", "body": "That gift of the Heartwood is still gathering light. Watch the cooldown ring on its button."}
		&"invalid_lane":
			return {"title": "No lane there", "body": "Choose one of the five lanes to aim the ability."}
		&"unknown_ability":
			return {"title": "Unknown ability", "body": "That ability is not offered in this garden."}
		_:
			return {"title": "Cannot do that right now", "body": "Try another plot or another tool."}


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return

	# Action bindings (keyboard + joypad), handled before raw mouse buttons so
	# right-click / joypad B cancel tools through the same action.
	for i in mini(_ability_names_count(), 3):
		if event.is_action_pressed(StringName("ability_%d" % (i + 1))):
			_on_ability_pressed(i)
			get_viewport().set_input_as_handled()
			return
	for i in mini(sim.loadout.size(), 8):
		if event.is_action_pressed(StringName("plant_%d" % (i + 1))):
			_on_card_pressed(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"shovel"):
		_on_shovel_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"cancel_placement"):
		if not paused and not _result_shown:
			_cancel_tool()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"speed_toggle"):
		_on_speed_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause"):
		if _result_shown:
			return
		if selected_card >= 0 or shovel_active or targeting_ability != &"":
			_cancel_tool()
		else:
			_on_pause_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"toggle_perf_overlay"):
		_toggle_perf()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_left_click(event.position)
		get_viewport().set_input_as_handled()


func _ability_names_count() -> int:
	return ability_names.size()


func _on_ability_pressed(index: int) -> void:
	if paused or _result_shown or sim.is_finished():
		return
	if index < 0 or index >= ability_names.size():
		return
	_activate_ability(ability_names[index])


## Arms a lane-targeted ability, or fires an instant one straight away.
func _activate_ability(ability: StringName) -> void:
	var def: Dictionary = sim.get_ability_def(ability)
	if def.is_empty():
		return
	var remaining: int = sim.get_ability_cooldown_remaining(ability)
	if remaining > 0:
		var info: Dictionary = _rejection_hint(&"ability_not_ready")
		_show_hint_override(str(info["title"]), "%s  (%.1f s until ready)" % [str(info["body"]), SimConstants.ticks_to_seconds(remaining)])
		Audio.ui(self, &"ui_deny", -4.0)
		return
	if ability == &"dawnlance":
		shovel_active = false
		selected_card = -1
		if targeting_ability == ability:
			targeting_ability = &""
		else:
			targeting_ability = ability
			Audio.ui(self, &"ui_click", -4.0)
		return
	# Instant abilities (Raincall) resolve on the next simulation tick.
	targeting_ability = &""
	sim.enqueue_command({"type": &"use_ability", "ability": String(ability)})
	Audio.ui(self, &"ui_click", -4.0)


func _handle_left_click(point: Vector2) -> void:
	if paused or _result_shown or sim.is_finished():
		return
	if not _mouse_in_playfield(point):
		return

	# 1. Lumen motes take priority over planting/tool/ability use.
	var drop_id: int = _nearest_drop_at(point)
	if drop_id >= 0:
		sim.enqueue_command({"type": &"collect_lumen", "drop_id": drop_id})
		return

	# 2. Lane-targeted ability (Dawnlance).
	if targeting_ability != &"":
		var t_cell: Vector2i = BattleLayout.cell_at(point)
		if t_cell.x >= 0 and t_cell.x < SimConstants.GRID_LANES:
			sim.enqueue_command({"type": &"use_ability", "ability": String(targeting_ability), "lane": t_cell.x})
			targeting_ability = &""
		else:
			var lane_info: Dictionary = _rejection_hint(&"invalid_lane")
			_show_hint_override(str(lane_info["title"]), str(lane_info["body"]))
		return

	var cell: Vector2i = BattleLayout.cell_at(point)
	if cell.x < 0 or cell.x >= SimConstants.GRID_LANES or cell.y < 0 or cell.y >= SimConstants.GRID_COLUMNS:
		return

	# 3. Shovel tool.
	if shovel_active:
		if sim.get_flora_at(cell.x, cell.y) != null:
			sim.enqueue_command({"type": &"shovel", "lane": cell.x, "column": cell.y})
			shovel_active = false
		else:
			_show_hint_override("Nothing to shovel", "That plot is empty. Click a planted flora, or right-click to put the shovel away.")
		return

	# 4. Selected flora card.
	if selected_card >= 0 and selected_card < sim.loadout.size():
		var kind: StringName = sim.loadout[selected_card]
		var rejection: StringName = sim.get_plant_rejection(kind, cell.x, cell.y)
		if rejection == &"":
			sim.enqueue_command({"type": &"plant_flora", "flora": kind, "lane": cell.x, "column": cell.y})
			selected_card = -1
		else:
			var info: Dictionary = _rejection_hint(rejection)
			_show_hint_override(str(info["title"]), str(info["body"]))
			Audio.ui(self, &"ui_deny", -4.0)


func _cancel_tool() -> void:
	selected_card = -1
	shovel_active = false
	targeting_ability = &""


# ---------------------------------------------------------------------------
# HUD actions
# ---------------------------------------------------------------------------

func _on_card_pressed(index: int) -> void:
	if paused or _result_shown or sim.is_finished():
		return
	if index < 0 or index >= sim.loadout.size():
		return
	var kind: StringName = sim.loadout[index]
	var def: FloraDef = sim.get_flora_def(kind)
	if def == null:
		return
	# Refuse to arm a card that cannot be used right now, and say why.
	if sim.get_card_cooldown_remaining(kind) > 0:
		var cd_info: Dictionary = _rejection_hint(&"card_recharging")
		_show_hint_override(str(cd_info["title"]), str(cd_info["body"]))
		Audio.ui(self, &"ui_deny", -4.0)
		return
	if sim.lumen < def.cost:
		var lumen_info: Dictionary = _rejection_hint(&"not_enough_lumen")
		_show_hint_override(str(lumen_info["title"]), str(lumen_info["body"]))
		Audio.ui(self, &"ui_deny", -4.0)
		return
	shovel_active = false
	targeting_ability = &""
	selected_card = -1 if selected_card == index else index
	if selected_card >= 0:
		Audio.ui(self, &"ui_click", -6.0)


func _on_shovel_pressed() -> void:
	if paused or _result_shown or sim.is_finished():
		return
	shovel_active = not shovel_active
	if shovel_active:
		selected_card = -1
		targeting_ability = &""
		Audio.ui(self, &"ui_click", -6.0)


func _on_speed_pressed() -> void:
	_speed_index = (_speed_index + 1) % SPEEDS.size()
	hud.set_speed_text(SPEED_LABELS[_speed_index])
	Audio.ui(self, &"ui_click", -6.0)


func _on_pause_pressed() -> void:
	if _result_shown:
		return
	_set_paused(not paused)


func _on_resume_pressed() -> void:
	_set_paused(false)


func _set_paused(value: bool) -> void:
	paused = value
	_accumulator = 0.0
	if paused:
		_cancel_tool()
	hovered_cell = Vector2i(-1, -1)
	hovered_drop_id = -1
	hud.set_paused(paused)
	Audio.ui(self, &"ui_click", -6.0)


func _on_retry_pressed() -> void:
	Audio.ui(self, &"ui_click", -4.0)
	_start_level(level_id)


func _on_next_level_pressed() -> void:
	var next_id: StringName = M2Catalog.next_level_id(level_id)
	Audio.ui(self, &"ui_start", -3.0)
	if next_id == &"":
		return
	# The next garden opens on its briefing: its own enemy preview and a fresh
	# six-slot loadout (the recommended six until the player picks).
	BattleLaunch.launch(next_id)
	get_tree().change_scene_to_file(BRIEFING_SCENE)


func _on_title_pressed() -> void:
	Audio.ui(self, &"ui_back", -3.0)
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_level_select_pressed() -> void:
	Audio.ui(self, &"ui_back", -3.0)
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


# ---------------------------------------------------------------------------
# Performance overlay
# ---------------------------------------------------------------------------

func _toggle_perf() -> void:
	_perf_enabled = hud.toggle_perf()
	_perf_window_time = 0.0
	_perf_window_frames = 0
	_perf_window_ticks = 0
	_perf_window_tick_usec = 0


func _update_perf(frame_delta: float) -> void:
	if not _perf_enabled:
		return
	_perf_window_time += frame_delta
	_perf_window_frames += 1
	if _perf_window_time < 0.25:
		return
	var fps: float = float(_perf_window_frames) / maxf(_perf_window_time, 0.0001)
	var avg_frame_ms: float = 1000.0 / maxf(fps, 0.001)
	var ticks: int = maxi(_perf_window_ticks, 1)
	var sim_us_per_tick: float = float(_perf_window_tick_usec) / float(ticks)
	hud.set_perf_text("FPS %d  \u00b7  frame %.1f ms  \u00b7  sim %.0f \u00b5s/tick  \u00b7  speed %s  \u00b7  flora %d  enemies %d  shots %d  motes %d" % [
		int(round(fps)), avg_frame_ms, sim_us_per_tick, SPEED_LABELS[_speed_index].trim_prefix("Speed "),
		sim.flora.size(), sim.enemies.size(), sim.projectiles.size(), sim.lumen_drops.size(),
	])
	_perf_window_time = 0.0
	_perf_window_frames = 0
	_perf_window_ticks = 0
	_perf_window_tick_usec = 0
