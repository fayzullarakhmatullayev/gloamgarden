extends SceneTree
## Dev tool: drives the greybox battle scene with scripted input while Godot's
## movie writer records frames. Used as a visual smoke test of the M1 greybox:
##
##   godot --path . -s tools/battle_capture.gd --write-movie <dir>/frame.png \
##         --fixed-fps 30 -- [play|pause|result] [frames]
##
## Modes:
##   play   - scripted opening (select cards, plant, gather Lumen), then the
##            GreyboxBot build order through the real controller input path.
##   pause  - opens the pause overlay after a few frames.
##   result - fast-forwards a bot playthrough and shows the win overlay.
## Presentation-only; the simulation still runs deterministically on its own.

const VIEW_W: float = 1920.0
const VIEW_H: float = 1080.0

var controller: Node = null
var frame: int = 0
var total_frames: int = 780
var mode: String = "play"
var hover_drop_id: int = -1
var hover_drop_frames: int = 0
var drop_cycle_done: int = 0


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

	var scene: PackedScene = load("res://src/battle/battle.tscn")
	controller = scene.instantiate()
	root.add_child(controller)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	frame += 1
	if controller == null or controller.sim == null:
		return
	var sim: BattleSim = controller.sim

	if mode == "pause":
		if frame == 6:
			controller._on_card_pressed(1)
			controller.debug_hover_pos = BattleLayout.cell_center(2, 2)
		elif frame == 12:
			controller._handle_left_click(BattleLayout.cell_center(2, 2))
		elif frame == 20:
			controller._on_pause_pressed()
		_quit_when_done()
		return

	if mode == "result":
		if frame == 2:
			var guard: int = 0
			while not sim.is_finished() and guard < GreyboxBot.MAX_TICKS:
				GreyboxBot.step(sim)
				sim.tick()
				sim.drain_events()
				guard += 1
		_quit_when_done()
		return

	# --- play mode ---------------------------------------------------------
	if frame == 3:
		# Arm the Lanternbud card and hover a plot: ghost preview + selected rim.
		controller.debug_hover_pos = BattleLayout.cell_center(2, 1)
		controller._on_card_pressed(0)
	elif frame == 10:
		controller._handle_left_click(BattleLayout.cell_center(2, 1))
		controller.debug_hover_pos = BattleLayout.cell_center(2, 2)
	elif frame == 14:
		controller._on_card_pressed(1)
	elif frame == 22:
		controller._handle_left_click(BattleLayout.cell_center(2, 2))
	elif frame >= 24 and not sim.is_finished():
		_bot_frame(sim)
	_quit_when_done()


func _bot_frame(sim: BattleSim) -> void:
	# Hover an uncollected Lumen mote for a moment (shows the hover ring), then
	# gather it through the normal click path.
	var drop: SimLumenDrop = null
	for candidate in sim.lumen_drops:
		if candidate.id == hover_drop_id:
			drop = candidate
			break
	if drop == null:
		for candidate in sim.lumen_drops:
			drop = candidate
			break
		if drop != null:
			hover_drop_id = drop.id
			hover_drop_frames = 0
	if drop != null:
		var drop_pos: Vector2 = BattleLayout.world_pos(drop.pos_x, drop.lane) + Vector2(0.0, -12.0)
		controller.debug_hover_pos = drop_pos
		hover_drop_frames += 1
		if hover_drop_frames >= 16:
			controller._handle_left_click(drop_pos)
			hover_drop_id = -1
			hover_drop_frames = 0
			drop_cycle_done += 1
			controller.debug_hover_pos = BattleLayout.cell_center(2, 4)
		return
	hover_drop_id = -1

	if frame % 4 != 0:
		return
	for action in GreyboxBot.PLAN:
		var kind: StringName = action[0]
		var lane: int = int(action[1])
		var column: int = int(action[2])
		if sim.get_plant_rejection(kind, lane, column) != &"":
			continue
		var index: int = sim.loadout.find(kind)
		if index < 0:
			break
		var cell_pos: Vector2 = BattleLayout.cell_center(lane, column)
		controller.debug_hover_pos = cell_pos
		controller._on_card_pressed(index)
		if controller.selected_card == index:
			controller._handle_left_click(cell_pos)
		break


func _quit_when_done() -> void:
	if frame >= total_frames:
		quit(0)
