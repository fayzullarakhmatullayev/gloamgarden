extends SceneTree
## Dev tool: drives the M2 scenes with scripted input / the deterministic
## SliceBot while Godot's movie writer records frames. Used as a visual smoke
## test of the vertical slice:
##
##   godot --path . --fixed-fps 30 -s tools/battle_capture.gd \
##         --write-movie <dir>/frame.png -- <mode> [frames] [level_id]
##
## Modes:
##   menu            - title screen (cast line of illustrated sprites).
##   levels          - garden select cards.
##   play            - live SliceBot playthrough of a level (default 1-2).
##   pause           - scripted opening on 1-1, then the pause overlay.
##   target          - fast-forwards to the first Dawnlance window, shows lane
##                     targeting, then fires the lance through the real click path.
##   dusk            - fast-forwards 1-1 to just before Dusk falls.
##   night           - fast-forwards 1-1 to just before Deep Night.
##   boss            - fast-forwards 1-3 to the Stag's first wind-up telegraph.
##   stagger         - fast-forwards 1-3 to the Stag's staggered weak point.
##   flyer           - fast-forwards 1-2 to the first Gloam Moth on screen
##                     (wing-mark alert, gold badge on cards, hover ring).
##   result          - fast-forwards a SliceBot win and shows the result overlay.
## Presentation-only; the simulation still runs deterministically on its own.

const DEFAULT_LEVELS: Dictionary = {
	"play": &"hearthgarden_1_2",
	"pause": &"hearthgarden_1_1",
	"target": &"hearthgarden_1_2",
	"dusk": &"hearthgarden_1_1",
	"night": &"hearthgarden_1_1",
	"boss": &"hearthgarden_1_3",
	"stagger": &"hearthgarden_1_3",
	"flyer": &"hearthgarden_1_2",
	"result": &"hearthgarden_1_1",
}

var controller: Node = null
var frame: int = 0
var total_frames: int = 300
var mode: String = "play"
var level_id: StringName = &"hearthgarden_1_2"
var _prepared: bool = false
var _target_lane: int = -1
var _ui_mode: bool = false


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	# Strip the engine's own "--" separator if it was passed through.
	var clean: Array[String] = []
	for arg in args:
		if arg != "--":
			clean.append(arg)
	if clean.size() >= 1:
		mode = clean[0]
	if clean.size() >= 2:
		total_frames = int(clean[1])
	level_id = DEFAULT_LEVELS.get(mode, &"hearthgarden_1_2")
	if clean.size() >= 3:
		level_id = StringName(clean[2])

	if mode == "menu":
		_ui_mode = true
		root.add_child((load("res://src/ui/main_menu.tscn") as PackedScene).instantiate())
	elif mode == "levels":
		_ui_mode = true
		root.add_child((load("res://src/ui/level_select.tscn") as PackedScene).instantiate())
	else:
		BattleLaunch.launch(level_id)
		var scene: PackedScene = load("res://src/battle/battle.tscn")
		controller = scene.instantiate()
		root.add_child(controller)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	frame += 1
	if _ui_mode:
		if frame >= total_frames:
			quit(0)
		return
	if controller == null or controller.sim == null:
		if frame >= total_frames:
			quit(0)
		return
	var sim: BattleSim = controller.sim

	if not _prepared:
		_prepared = true
		_prepare(sim)

	match mode:
		"pause":
			_pause_frame(sim)
		"target":
			_target_frame(sim)
		_:
			if not sim.is_finished():
				SliceBot.step(sim, level_id)
	_quit_when_done()


func _prepare(sim: BattleSim) -> void:
	match mode:
		"result":
			_fast_forward(sim, func() -> bool: return sim.is_finished())
		"dusk":
			var dusk_at: int = int(M2Catalog.level(level_id).get("dusk_tick", 0))
			_fast_forward(sim, func() -> bool: return sim.is_finished() or sim.current_tick >= dusk_at - 24)
		"night":
			var night_at: int = int(M2Catalog.level(level_id).get("deep_night_tick", 0))
			_fast_forward(sim, func() -> bool: return sim.is_finished() or sim.current_tick >= night_at - 24)
		"boss":
			_fast_forward(sim, _is_boss_telegraph.bind(sim))
		"stagger":
			_fast_forward(sim, _is_boss_staggered.bind(sim))
		"target":
			_fast_forward(sim, _is_target_window.bind(sim))
		"flyer":
			_fast_forward(sim, _is_flyer_on_screen.bind(sim))


func _is_flyer_on_screen(sim: BattleSim) -> bool:
	# Stop once a Gloam Moth has flown a little way into view, so the captured
	# frames show the hover ring, the wing badge and the "Winged Gloam!" hint.
	if sim.is_finished():
		return true
	for enemy in sim.enemies:
		if enemy.alive and enemy.flying and enemy.pos_x <= 8600:
			return true
	return false


func _is_boss_telegraph(sim: BattleSim) -> bool:
	# Stop the moment the Stag begins a wind-up (telegraph) so the captured
	# frames show the lane warning band followed by the charge.
	if sim.is_finished():
		return true
	var boss: SimEnemy = _find_boss(sim)
	return boss != null and boss.boss_state == SimEnemy.BOSS_TELEGRAPH


func _is_boss_staggered(sim: BattleSim) -> bool:
	if sim.is_finished():
		return true
	var boss: SimEnemy = _find_boss(sim)
	return boss != null and boss.boss_state == SimEnemy.BOSS_STAGGERED


func _is_target_window(sim: BattleSim) -> bool:
	if sim.is_finished():
		return true
	if sim.get_ability_cooldown_remaining(&"dawnlance") > 0:
		return false
	for enemy in sim.enemies:
		if enemy.alive and enemy.pos_x <= 5200:
			_target_lane = enemy.lane
			return true
	return false


func _fast_forward(sim: BattleSim, done: Callable) -> void:
	var guard: int = 0
	while not sim.is_finished() and guard < SliceBot.MAX_TICKS and not bool(done.call()):
		SliceBot.step(sim, level_id)
		sim.tick()
		sim.drain_events()
		guard += 1


func _find_boss(sim: BattleSim) -> SimEnemy:
	for enemy in sim.enemies:
		if enemy.alive and enemy.behavior == &"charger":
			return enemy
	return null


func _pause_frame(_sim: BattleSim) -> void:
	if frame == 4:
		controller.debug_hover_pos = BattleLayout.cell_center(2, 1)
		controller._on_card_pressed(0)
	elif frame == 10:
		controller._handle_left_click(BattleLayout.cell_center(2, 1))
		controller.debug_hover_pos = BattleLayout.cell_center(2, 2)
	elif frame == 14:
		controller._on_card_pressed(1)
	elif frame == 18:
		controller._handle_left_click(BattleLayout.cell_center(2, 2))
		controller.debug_hover_pos = BattleLayout.cell_center(2, 3)
	elif frame == 26:
		controller._on_pause_pressed()


func _target_frame(sim: BattleSim) -> void:
	if _target_lane < 0:
		if not sim.is_finished():
			SliceBot.step(sim, level_id)
		return
	# Hold the bot while we show the targeting overlay, then fire through the
	# normal left-click path and hand control back to the bot.
	var lane_pos: Vector2 = BattleLayout.cell_center(_target_lane, 3)
	if frame == 3:
		controller.debug_hover_pos = lane_pos
		controller._on_ability_pressed(0)
	elif frame == 16:
		controller._handle_left_click(lane_pos)
	elif frame >= 18 and not sim.is_finished():
		SliceBot.step(sim, level_id)


func _quit_when_done() -> void:
	if frame >= total_frames:
		quit(0)
