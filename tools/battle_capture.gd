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
##   briefing        - pre-battle briefing with six empty loadout slots and
##                     the possible-Gloam preview (default 1-3).
##   briefing_partial- briefing after picking four flora (slots partly filled).
##   briefing_filled - briefing after pressing "Recommended" (ready to start).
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
##   cairn           - fast-forwards 1-5 to the first Cairnback (Fortified)
##                     walking onto the lawn, to see the stone wall of armor.
##   sporecap        - fast-forwards 1-5 to a Sporecap (Spitter) standing out of
##                     reach mid-lawn (2.2 columns from its target) and lobbing
##                     a spore glob at a flora.
##   motes           - scripted opening on 1-1: plants one Lanternbud and lets the
##                     clock run with nothing collected, so Lumen stars are seen:
##                     sky stars falling from the top of the playfield, the
##                     Lanternbud's own star fading/growing in beside the plant,
##                     and all resting in their ground nooks (run ~330 frames).
##   result          - fast-forwards a SliceBot win and shows the result overlay.
## Presentation-only; the simulation still runs deterministically on its own.

const BRIEFING_SCENE: String = "res://src/ui/briefing.tscn"
const BRIEFING_PARTIAL_PICKS: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"heartroot",
]

const DEFAULT_LEVELS: Dictionary = {
	"briefing": &"hearthgarden_1_3",
	"briefing_partial": &"hearthgarden_1_3",
	"briefing_filled": &"hearthgarden_1_3",
	"play": &"hearthgarden_1_2",
	"pause": &"hearthgarden_1_1",
	"target": &"hearthgarden_1_2",
	"dusk": &"hearthgarden_1_1",
	"night": &"hearthgarden_1_1",
	"boss": &"hearthgarden_1_3",
	"stagger": &"hearthgarden_1_3",
	"flyer": &"hearthgarden_1_2",
	"cairn": &"hearthgarden_1_5",
	"sporecap": &"hearthgarden_1_5",
	"motes": &"hearthgarden_1_1",
	"result": &"hearthgarden_1_1",
}

var _motes_planted: bool = false

var controller: Node = null
var frame: int = 0
var total_frames: int = 300
var mode: String = "play"
var level_id: StringName = &"hearthgarden_1_2"
var _prepared: bool = false
var _target_lane: int = -1
var _ui_mode: bool = false
var _ui_node: Node = null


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
	elif mode == "briefing" or mode == "briefing_partial" or mode == "briefing_filled":
		_ui_mode = true
		BattleLaunch.launch(level_id)
		_ui_node = (load(BRIEFING_SCENE) as PackedScene).instantiate()
		root.add_child(_ui_node)
	else:
		BattleLaunch.launch(level_id)
		var scene: PackedScene = load("res://src/battle/battle.tscn")
		controller = scene.instantiate()
		root.add_child(controller)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	frame += 1
	if _ui_mode:
		if frame == 3 and _ui_node != null:
			if mode == "briefing_partial":
				for kind in BRIEFING_PARTIAL_PICKS:
					_ui_node.call("pick", kind)
			elif mode == "briefing_filled":
				_ui_node.call("autofill")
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
		"motes":
			_motes_frame(sim)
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
		"cairn":
			_fast_forward(sim, _is_cairn_on_screen.bind(sim))
		"sporecap":
			_fast_forward(sim, _is_sporecap_spitting.bind(sim), true)


func _is_sporecap_spitting(sim: BattleSim) -> bool:
	# Stop the tick a Sporecap spits from its stand-off spot, so the captured
	# frames show the glob leaving the cap and splatting on the flora. Spitters
	# that stopped at the lawn's edge (x >= 8800) are skipped: the first one
	# that stands a proper 2+ columns back makes the clearer picture.
	if sim.is_finished():
		return true
	for enemy in sim.enemies:
		if enemy.alive and enemy.kind == M2Catalog.SPORECAP and enemy.pos_x <= 8800:
			if enemy.attack_cooldown >= enemy.attack_interval_ticks - 8:
				return true
	return false


func _is_cairn_on_screen(sim: BattleSim) -> bool:
	# Stop once a Cairnback has walked a little way onto the lawn so the
	# captured frames show the Fortified stone walker and its armor hits.
	if sim.is_finished():
		return true
	for enemy in sim.enemies:
		if enemy.alive and enemy.kind == M2Catalog.CAIRNBACK and enemy.pos_x <= 8400:
			return true
	return false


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


## Runs the SliceBot until `done` is true. With `keep_last_events` the events
## of the final tick stay queued, so the view can play the very thing the fast
## forward stopped on (e.g. the Sporecap's spit) instead of missing it.
func _fast_forward(sim: BattleSim, done: Callable, keep_last_events: bool = false) -> void:
	var guard: int = 0
	while not sim.is_finished() and guard < SliceBot.MAX_TICKS and not bool(done.call()):
		SliceBot.step(sim, level_id)
		sim.tick()
		guard += 1
		if keep_last_events and not sim.is_finished() and bool(done.call()):
			return
		sim.drain_events()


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


func _motes_frame(sim: BattleSim) -> void:
	if not _motes_planted:
		_motes_planted = true
		sim.enqueue_command({"type": "plant_flora", "flora": "lanternbud", "lane": 2, "column": 1})
	# Nothing is collected in this mode: sky stars fall at ticks ~120 and ~540,
	# and the Lanternbud's first star fades in at its nook from tick ~481 — all
	# within ~330 frames.
	# In the last frames the cursor hovers the newest star to show the hover state.
	if sim.current_tick >= 610 and sim.lumen_drops.size() > 0:
		var hovered: SimLumenDrop = sim.lumen_drops[sim.lumen_drops.size() - 1]
		controller.debug_hover_pos = BattleLayout.drop_rest_pos(hovered.lane, hovered.pos_x)


func _quit_when_done() -> void:
	if frame >= total_frames:
		quit(0)
