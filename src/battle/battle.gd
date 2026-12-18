extends Node2D
## Greybox battle controller for "Hearthgarden — First Bloom".
##
## Owns the deterministic BattleSim and bridges it to the presentation layer:
##   - fixed-timestep stepping at 60 Hz with a speed multiplier and accumulator
##   - mouse/keyboard/tool input translated into simulation commands
##   - simulation events forwarded to the world view and the HUD
##   - pause / win / lose flow and battle restart
## The simulation never reads anything from this script; all player actions
## are queued commands and the view only reacts to drained events.

const SEED: int = 424242
const SPEEDS: Array[float] = [1.0, 1.5, 2.0]
const SPEED_LABELS: Array[String] = ["Speed 1x", "Speed 1.5x", "Speed 2x"]
const TICK_DELTA: float = 1.0 / float(SimConstants.TICK_RATE)
const MAX_FRAME_DELTA: float = 0.1
const MAX_TICKS_PER_FRAME: int = 30
const HINT_OVERRIDE_SECONDS: float = 2.2
const TITLE_SCENE: String = "res://src/ui/main_menu.tscn"

var sim: BattleSim = null
var view: BattleView = null
var hud: BattleHud = null

# Presentation-facing input state (read by the view each frame).
var hovered_cell: Vector2i = Vector2i(-1, -1)
var hovered_drop_id: int = -1
var selected_card: int = -1
var shovel_active: bool = false
var paused: bool = false

## Dev/capture hook: when set to a non-negative position, hover logic uses
## this point instead of the OS mouse cursor. Leave at (-1, -1) in normal play.
var debug_hover_pos: Vector2 = Vector2(-1.0, -1.0)

var _speed_index: int = 0
var _accumulator: float = 0.0
var _result_shown: bool = false
var _hint_override: Dictionary = {}

# Performance overlay sampling.
var _perf_enabled: bool = false
var _perf_window_time: float = 0.0
var _perf_window_frames: int = 0
var _perf_window_ticks: int = 0
var _perf_window_tick_usec: int = 0


func _ready() -> void:
	sim = BattleSim.new(SEED, M1Catalog.greybox_level())

	view = BattleView.new()
	view.name = "BattleView"
	view.controller = self
	add_child(view)

	hud = BattleHud.new()
	hud.name = "BattleHud"
	add_child(hud)
	hud.build(sim)
	hud.card_pressed.connect(_on_card_pressed)
	hud.shovel_pressed.connect(_on_shovel_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.resume_pressed.connect(_on_resume_pressed)
	hud.retry_pressed.connect(_on_retry_pressed)
	hud.title_pressed.connect(_on_title_pressed)
	hud.set_speed_text(SPEED_LABELS[_speed_index])


func _process(delta: float) -> void:
	var frame_delta: float = minf(delta, MAX_FRAME_DELTA)

	_step_simulation(frame_delta)
	_update_hover()
	_update_hint()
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
		hud.show_result(sim)


func _handle_events() -> void:
	if sim.pending_event_count() <= 0:
		return
	var events: Array[SimEvent] = sim.drain_events()
	for event in events:
		if view != null:
			view.on_sim_event(event)
		if event.type == BattleSim.EVENT_COMMAND_REJECTED:
			var reason: StringName = StringName(str(event.data.get("reason", "")))
			if reason != &"unknown_command":
				var info: Dictionary = _rejection_hint(reason)
				_show_hint_override(str(info["title"]), str(info["body"]))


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
		var center: Vector2 = BattleLayout.world_pos(drop.pos_x, drop.lane) + Vector2(0.0, -12.0)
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


func _update_hint() -> void:
	if not _hint_override.is_empty():
		_hint_override["time"] = float(_hint_override["time"]) - get_process_delta_time()
		if float(_hint_override["time"]) > 0.0:
			hud.update_state(sim, selected_card, shovel_active, str(_hint_override["title"]), str(_hint_override["body"]))
			return
		_hint_override = {}

	var title: String = ""
	var body: String = ""
	if shovel_active:
		title = "Shovel"
		body = "Click a planted flora to uproot it. No Lumen is refunded, and its card keeps recharging.\nRight-click or Esc to put the shovel away."
	elif selected_card >= 0 and selected_card < sim.loadout.size():
		var kind: StringName = sim.loadout[selected_card]
		var def: FloraDef = sim.get_flora_def(kind)
		if def != null:
			title = "Planting: %s" % def.display_name
			body = "%s\n%s  Right-click or Esc to cancel." % [def.description, _flora_stat_line(def)]
	else:
		if sim.is_finished():
			title = "Battle Over"
			body = "The garden's fate is decided."
		elif not _any_wave_started():
			title = "Prepare the Garden"
			body = "Pick a card (1\u20134 or click) and plant it on a plot. Lanternbud makes Lumen; Thistle Slingers defend their lane.\nClick glowing Lumen motes before they fade.\nRight-click cancels a tool  \u00b7  Tab changes speed  \u00b7  Esc pauses."
		else:
			title = "Hold the Line"
			body = "Click Lumen motes to gather them before they fade. Cinderbloom lobs across lanes and ignores armor; Bramble Bulwarks stall a lane.\nWardstones fire once per lane \u2014 a last resort, not a plan.\nRight-click cancels a tool  \u00b7  Tab changes speed  \u00b7  Esc pauses."
	hud.update_state(sim, selected_card, shovel_active, title, body)


func _any_wave_started() -> bool:
	for wave in sim.waves:
		if bool(wave.get("started", false)):
			return true
	return false


func _flora_stat_line(def: FloraDef) -> String:
	match def.behavior:
		M1Catalog.PRODUCER:
			return "Yields %d Lumen every %.1f s (first at %.1f s)." % [def.produce_value, SimConstants.ticks_to_seconds(def.produce_interval_ticks), SimConstants.ticks_to_seconds(def.first_produce_ticks)]
		M1Catalog.SHOOTER:
			return "%d damage every %.1f s along its lane." % [def.damage, SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M1Catalog.LOBBER:
			return "%d damage every %.1f s in a splash, ignoring armor." % [def.damage, SimConstants.ticks_to_seconds(def.attack_interval_ticks)]
		M1Catalog.BLOCKER:
			return "%d HP wall that soaks up bites." % def.max_hp
	return ""


func _show_hint_override(title: String, body: String) -> void:
	_hint_override = {"title": title, "body": body, "time": HINT_OVERRIDE_SECONDS}


func _lower_hints_clear() -> void:
	_hint_override = {}


func _rejection_hint(reason: StringName) -> Dictionary:
	match reason:
		&"not_in_loadout":
			return {"title": "Not in your loadout", "body": "That flora is not part of this garden's palette."}
		&"out_of_bounds":
			return {"title": "Outside the garden", "body": "Plant on one of the tilled plots."}
		&"not_plantable":
			return {"title": "Cannot plant there", "body": "That terrain refuses roots. Choose a loam plot."}
		&"cell_occupied":
			return {"title": "Plot already taken", "body": "Something is already growing here. Shovel it first to replant."}
		&"card_recharging":
			return {"title": "Card recharging", "body": "This seed card is still recovering. Watch the veil rising on its card."}
		&"not_enough_lumen":
			return {"title": "Not enough Lumen", "body": "Gather more glowing Lumen motes, or plant a Lanternbud to make your own."}
		&"no_flora":
			return {"title": "Nothing to shovel", "body": "That plot is empty. Click a planted flora, or right-click to put the shovel away."}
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
		if selected_card >= 0 or shovel_active:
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


func _handle_left_click(point: Vector2) -> void:
	if paused or _result_shown or sim.is_finished():
		return
	if not _mouse_in_playfield(point):
		return

	# 1. Lumen motes take priority over planting/tool use.
	var drop_id: int = _nearest_drop_at(point)
	if drop_id >= 0:
		sim.enqueue_command({"type": &"collect_lumen", "drop_id": drop_id})
		return

	var cell: Vector2i = BattleLayout.cell_at(point)
	if cell.x < 0 or cell.x >= SimConstants.GRID_LANES or cell.y < 0 or cell.y >= SimConstants.GRID_COLUMNS:
		return

	# 2. Shovel tool.
	if shovel_active:
		if sim.get_flora_at(cell.x, cell.y) != null:
			sim.enqueue_command({"type": &"shovel", "lane": cell.x, "column": cell.y})
			shovel_active = false
		else:
			_show_hint_override("Nothing to shovel", "That plot is empty. Click a planted flora, or right-click to put the shovel away.")
		return

	# 3. Selected flora card.
	if selected_card >= 0 and selected_card < sim.loadout.size():
		var kind: StringName = sim.loadout[selected_card]
		var rejection: StringName = sim.get_plant_rejection(kind, cell.x, cell.y)
		if rejection == &"":
			sim.enqueue_command({"type": &"plant_flora", "flora": kind, "lane": cell.x, "column": cell.y})
			selected_card = -1
		else:
			var info: Dictionary = _rejection_hint(rejection)
			_show_hint_override(str(info["title"]), str(info["body"]))


func _cancel_tool() -> void:
	selected_card = -1
	shovel_active = false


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
		return
	if sim.lumen < def.cost:
		var lumen_info: Dictionary = _rejection_hint(&"not_enough_lumen")
		_show_hint_override(str(lumen_info["title"]), str(lumen_info["body"]))
		return
	shovel_active = false
	selected_card = -1 if selected_card == index else index


func _on_shovel_pressed() -> void:
	if paused or _result_shown or sim.is_finished():
		return
	shovel_active = not shovel_active
	if shovel_active:
		selected_card = -1


func _on_speed_pressed() -> void:
	_speed_index = (_speed_index + 1) % SPEEDS.size()
	hud.set_speed_text(SPEED_LABELS[_speed_index])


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


func _on_retry_pressed() -> void:
	_restart()


func _restart() -> void:
	sim = BattleSim.new(SEED, M1Catalog.greybox_level())
	_accumulator = 0.0
	paused = false
	_result_shown = false
	_speed_index = 0
	_cancel_tool()
	_hint_override = {}
	hovered_cell = Vector2i(-1, -1)
	hovered_drop_id = -1
	_perf_window_time = 0.0
	_perf_window_frames = 0
	_perf_window_ticks = 0
	_perf_window_tick_usec = 0
	view.reset()
	hud.hide_result()
	hud.set_speed_text(SPEED_LABELS[_speed_index])
	view.queue_redraw()


func _on_title_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)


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
