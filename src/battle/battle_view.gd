class_name BattleView
extends Node2D
## Greybox battle world renderer.
##
## Reads the simulation state every frame and draws the whole garden with
## CanvasItem primitives (PlaceholderArt). Presentation-only: it never mutates
## simulation state. Simulation events are translated into short-lived visual
## effects (floating numbers, bursts, rings, Wardstone sweeps, banners).

const COLOR_SKY_INK: Color = Color(0.055, 0.070, 0.160, 1.0)
const COLOR_SOIL_BASE: Color = Color(0.150, 0.245, 0.215, 1.0)
const COLOR_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)
const COLOR_GOLD: Color = Color(1.0, 0.80, 0.48, 1.0)
const COLOR_AMBER: Color = Color(1.0, 0.62, 0.32, 1.0)
const COLOR_DANGER: Color = Color(1.0, 0.42, 0.36, 1.0)
const COLOR_BONE: Color = Color(0.96, 0.93, 0.86, 1.0)
const COLOR_GLOAM: Color = Color(0.62, 0.48, 0.86, 1.0)

var controller = null  # BattleController (untyped to avoid cyclic class references)
var anim_time: float = 0.0

var _frame_style: StyleBoxFlat
var _tile_styles: Dictionary = {}  # SimGrid.Terrain -> [StyleBoxFlat, StyleBoxFlat]
var _fx_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Effects (presentation only)
var _floats: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _sweeps: Array[Dictionary] = []
var _flashes: Dictionary = {}         # "f{id}" / "e{id}" -> seconds left
var _flora_pop: Dictionary = {}       # flora id -> age (s)
var _enemy_spawn: Dictionary = {}     # enemy id -> age (s)
var _wardstone_flash: Dictionary = {} # lane -> seconds left (starts at 1.0)
var _banner: Dictionary = {}
var _screen_flash: float = 0.0
var _screen_flash_color: Color = Color(1.0, 0.4, 0.32, 1.0)
var _lumen_pulse: float = 0.0


func _ready() -> void:
	_fx_rng.seed = 0xC0FFEE

	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color(0.055, 0.095, 0.085, 0.96)
	_frame_style.border_color = Color(0.20, 0.36, 0.30, 0.95)
	_frame_style.set_border_width_all(3)
	_frame_style.set_corner_radius_all(20)
	_frame_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	_frame_style.shadow_size = 18
	_frame_style.shadow_offset = Vector2(0.0, 6.0)

	_add_tile_styles(SimGrid.Terrain.LOAM, Color(0.150, 0.245, 0.215), Color(0.136, 0.225, 0.198))
	_add_tile_styles(SimGrid.Terrain.STONE, Color(0.250, 0.270, 0.310), Color(0.230, 0.250, 0.290))
	_add_tile_styles(SimGrid.Terrain.POND, Color(0.085, 0.210, 0.320), Color(0.075, 0.190, 0.300))
	_add_tile_styles(SimGrid.Terrain.SHADE, Color(0.185, 0.145, 0.290), Color(0.165, 0.130, 0.265))
	_add_tile_styles(SimGrid.Terrain.HIGH_GROUND, Color(0.245, 0.265, 0.150), Color(0.225, 0.245, 0.138))


func _add_tile_styles(terrain: int, color_a: Color, color_b: Color) -> void:
	var pair: Array[StyleBoxFlat] = []
	for color in [color_a, color_b]:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = Color(color.r * 1.45, color.g * 1.45, color.b * 1.45, 0.9)
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		pair.append(style)
	_tile_styles[terrain] = pair


func reset() -> void:
	_floats.clear()
	_rings.clear()
	_particles.clear()
	_sweeps.clear()
	_flashes.clear()
	_flora_pop.clear()
	_enemy_spawn.clear()
	_wardstone_flash.clear()
	_banner = {}
	_screen_flash = 0.0
	_lumen_pulse = 0.0


# ---------------------------------------------------------------------------
# Presentation animation + event translation
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	anim_time += delta

	var i: int = 0
	while i < _floats.size():
		_floats[i]["age"] = float(_floats[i]["age"]) + delta
		if float(_floats[i]["age"]) >= float(_floats[i]["life"]):
			_floats.remove_at(i)
		else:
			i += 1

	i = 0
	while i < _rings.size():
		_rings[i]["age"] = float(_rings[i]["age"]) + delta
		if float(_rings[i]["age"]) >= float(_rings[i]["life"]):
			_rings.remove_at(i)
		else:
			i += 1

	i = 0
	while i < _particles.size():
		var particle: Dictionary = _particles[i]
		particle["age"] = float(particle["age"]) + delta
		if float(particle["age"]) >= float(particle["life"]):
			_particles.remove_at(i)
			continue
		var vel: Vector2 = particle["vel"]
		vel.y += float(particle["gravity"]) * delta
		vel *= maxf(0.0, 1.0 - float(particle["drag"]) * delta)
		particle["vel"] = vel
		particle["pos"] = (particle["pos"] as Vector2) + vel * delta
		i += 1

	i = 0
	while i < _sweeps.size():
		_sweeps[i]["age"] = float(_sweeps[i]["age"]) + delta
		if float(_sweeps[i]["age"]) >= float(_sweeps[i]["life"]):
			_sweeps.remove_at(i)
		else:
			i += 1

	_decay_timers(_flashes, delta)
	_decay_timers(_flora_pop, delta)
	_decay_timers(_enemy_spawn, delta)
	_decay_timers(_wardstone_flash, delta)

	if not _banner.is_empty():
		_banner["age"] = float(_banner["age"]) + delta
		if float(_banner["age"]) >= float(_banner["life"]):
			_banner = {}

	_screen_flash = maxf(0.0, _screen_flash - delta * 1.6)
	_lumen_pulse = maxf(0.0, _lumen_pulse - delta * 3.5)


func _decay_timers(timers: Dictionary, delta: float) -> void:
	var expired: Array = []
	for key in timers:
		var remaining: float = float(timers[key]) - delta
		if remaining <= 0.0:
			expired.append(key)
		else:
			timers[key] = remaining
	for key in expired:
		timers.erase(key)


func on_sim_event(event: SimEvent) -> void:
	var data: Dictionary = event.data
	var sim: BattleSim = controller.sim if controller != null else null
	match event.type:
		BattleSim.EVENT_FLORA_PLANTED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			var color: Color = _flora_color(sim, StringName(str(data["kind"])))
			_flora_pop[int(data["flora_id"])] = 0.0
			_add_ring(pos, color, 18.0, 62.0, 4.0, 0.36)
			_spawn_particles(pos + Vector2(0.0, 26.0), color.lightened(0.15), 8, 40.0, 110.0, 0.45, 160.0, 4.0, 2, PI, 1.9)
		BattleSim.EVENT_FLORA_HIT:
			_flashes["f%d" % int(data["flora_id"])] = 0.18
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"])) + Vector2(0.0, -30.0)
			_add_float(pos, "-%d" % int(data["damage"]), Color(1.0, 0.66, 0.48), 22, 0.75, 34.0)
			_spawn_particles(pos + Vector2(0.0, 24.0), Color(0.42, 0.74, 0.52), 4, 40.0, 100.0, 0.4, 220.0, 4.0, 2, 1.6, -PI * 0.5)
		BattleSim.EVENT_FLORA_DIED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			var color: Color = _flora_color(sim, StringName(str(data["kind"])))
			_flora_pop.erase(int(data["flora_id"]))
			_add_float(pos + Vector2(0.0, -34.0), "Overrun!", Color(1.0, 0.62, 0.48), 24, 0.95, 36.0)
			_add_ring(pos, Color(1.0, 0.62, 0.42), 14.0, 58.0, 4.0, 0.34)
			_spawn_particles(pos, color.darkened(0.1), 12, 60.0, 190.0, 0.6, 380.0, 5.5, 2, TAU, -PI * 0.5)
		BattleSim.EVENT_FLORA_REMOVED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_flora_pop.erase(int(data["flora_id"]))
			_add_float(pos + Vector2(0.0, -30.0), "Shoveled", COLOR_BONE, 21, 0.8, 32.0)
			_spawn_particles(pos + Vector2(0.0, 28.0), Color(0.50, 0.38, 0.26), 9, 50.0, 140.0, 0.45, 300.0, 5.0, 0, PI, -PI * 0.5)
		BattleSim.EVENT_ENEMY_SPAWNED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_enemy_spawn[int(data["enemy_id"])] = 0.0
			_spawn_particles(pos, COLOR_GLOAM, 6, 20.0, 70.0, 0.5, -30.0, 5.0, 0, TAU, -PI * 0.5)
		BattleSim.EVENT_ENEMY_HIT:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_enemy_spawn.erase(int(data["enemy_id"]))
			_flashes["e%d" % int(data["enemy_id"])] = 0.16
			var is_ember: bool = StringName(str(data["source"])) == &"ember"
			var amount: int = int(data["amount"])
			var text_color: Color = Color(1.0, 0.72, 0.38) if is_ember else COLOR_BONE
			_add_float(pos + Vector2(0.0, -34.0), "-%d" % amount, text_color, 27 if is_ember else 22, 0.8, 40.0)
			_spawn_particles(pos, Color(1.0, 0.80, 0.50) if is_ember else Color(0.80, 0.94, 0.82), 4, 50.0, 130.0, 0.35, 200.0, 4.0, 1, 1.8, -PI * 0.5)
		BattleSim.EVENT_ENEMY_DIED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_enemy_spawn.erase(int(data["enemy_id"]))
			_flashes.erase("e%d" % int(data["enemy_id"]))
			var color: Color = _enemy_color(sim, StringName(str(data["kind"])))
			_add_ring(pos, Color(0.80, 0.92, 0.70), 16.0, 66.0, 4.0, 0.4)
			_spawn_particles(pos, color, 12, 40.0, 170.0, 0.7, 240.0, 6.0, 0, TAU, -PI * 0.5)
			_spawn_particles(pos, Color(1.0, 0.86, 0.5), 6, 50.0, 140.0, 0.6, 120.0, 3.5, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_ENEMY_REMOVED:
			var enemy_id: int = int(data["enemy_id"])
			_flashes.erase("e%d" % enemy_id)
			_enemy_spawn.erase(enemy_id)
			var lane: int = int(data["lane"])
			if StringName(str(data["reason"])) == &"wardstone":
				# Position is no longer reported on sweep removals; use the lane's middle.
				_spawn_particles(Vector2(BattleLayout.ORIGIN.x + 260.0, BattleLayout.lane_center_y(lane)), COLOR_TEAL, 5, 30.0, 90.0, 0.45, -40.0, 4.0, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_WARDSTONE_TRIGGERED:
			var lane: int = int(data["lane"])
			_wardstone_flash[lane] = 1.0
			_sweeps.append({"lane": lane, "age": 0.0, "life": 0.85})
			var pos: Vector2 = BattleLayout.wardstone_center(lane)
			_add_float(pos + Vector2(0.0, -54.0), "Wardstone Awakens!", COLOR_TEAL, 24, 1.2, 34.0)
			_add_ring(pos, COLOR_TEAL, 20.0, 120.0, 5.0, 0.55)
		BattleSim.EVENT_LANE_BREACHED:
			var lane: int = int(data["lane"])
			_screen_flash = 1.0
			_screen_flash_color = COLOR_DANGER
			_banner = {
				"text": "The Ward Is Broken",
				"sub": "Lane %d has been breached." % (lane + 1),
				"color": COLOR_DANGER,
				"age": 0.0,
				"life": 4.0,
			}
			var pos: Vector2 = Vector2(BattleLayout.ORIGIN.x - 10.0, BattleLayout.lane_center_y(lane))
			_spawn_particles(pos, COLOR_DANGER, 16, 80.0, 240.0, 0.7, 260.0, 6.0, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_LUMEN_SPAWNED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"])) + Vector2(0.0, -10.0)
			_add_ring(pos, COLOR_GOLD, 8.0, 40.0, 3.0, 0.4)
			_spawn_particles(pos, COLOR_GOLD, 4, 20.0, 70.0, 0.45, -30.0, 3.0, 0, TAU, -PI * 0.5)
		BattleSim.EVENT_LUMEN_COLLECTED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"])) + Vector2(0.0, -10.0)
			_lumen_pulse = 1.0
			_add_float(pos + Vector2(0.0, -16.0), "+%d Lumen" % int(data["value"]), COLOR_GOLD, 28, 1.05, 58.0)
			_add_ring(pos, COLOR_GOLD, 12.0, 70.0, 4.0, 0.42)
			_spawn_particles(pos, COLOR_GOLD, 10, 60.0, 190.0, 0.55, -70.0, 4.5, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_LUMEN_EXPIRED:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"])) + Vector2(0.0, -10.0)
			_add_float(pos, "Faded", Color(0.66, 0.68, 0.80), 20, 0.7, 26.0)
			_spawn_particles(pos, Color(0.50, 0.52, 0.66), 5, 15.0, 50.0, 0.5, -20.0, 3.5, 0, TAU, -PI * 0.5)
		BattleSim.EVENT_PROJECTILE_FIRED:
			if bool(data.get("is_lobbed", false)):
				var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
				_spawn_particles(pos + Vector2(0.0, -20.0), Color(1.0, 0.62, 0.32), 3, 20.0, 60.0, 0.3, -30.0, 4.0, 0, TAU, -PI * 0.5)
		BattleSim.EVENT_PROJECTILE_IMPACT:
			var pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			if bool(data.get("is_lobbed", false)):
				var radius_px: float = 132.0
				_add_ring(pos, Color(1.0, 0.66, 0.34), 18.0, radius_px, 7.0, 0.42)
				_add_ring(pos, Color(1.0, 0.88, 0.56), 8.0, radius_px * 0.62, 4.0, 0.3)
				_spawn_particles(pos, Color(1.0, 0.56, 0.26), 16, 80.0, 280.0, 0.55, 160.0, 6.0, 0, TAU, -PI * 0.5)
				_spawn_particles(pos, Color(1.0, 0.86, 0.48), 10, 60.0, 200.0, 0.5, 140.0, 4.0, 1, TAU, -PI * 0.5)
			else:
				_add_ring(pos, Color(0.62, 0.96, 0.76), 6.0, 34.0, 3.0, 0.22)
				_spawn_particles(pos, Color(0.62, 0.94, 0.72), 4, 40.0, 110.0, 0.28, 120.0, 3.5, 1, 1.8, -PI * 0.5)
		BattleSim.EVENT_WAVE_STARTED:
			_banner = {
				"text": "Wave %d of %d" % [int(data["wave_index"]), int(data["total_waves"])],
				"sub": "%d Gloam creatures stir beyond the mist" % int(data["enemy_count"]),
				"color": COLOR_AMBER,
				"age": 0.0,
				"life": 2.3,
			}
		BattleSim.EVENT_WAVE_CLEARED:
			var wave_index: int = int(data["wave_index"])
			var total_waves: int = int(data["total_waves"])
			_banner = {
				"text": "Wave %d Cleared" % wave_index,
				"sub": "The garden holds its breath\u2026" if wave_index < total_waves else "One last push, Lamplighter.",
				"color": COLOR_TEAL,
				"age": 0.0,
				"life": 1.8,
			}
		BattleSim.EVENT_BATTLE_WON:
			_banner = {
				"text": "The Garden Holds",
				"sub": "Dawn breaks over Hearthgarden.",
				"color": COLOR_GOLD,
				"age": 0.0,
				"life": 999.0,
			}
			_spawn_celebration()


func _spawn_celebration() -> void:
	var board: Rect2 = BattleLayout.board_rect()
	for i in 46:
		var pos: Vector2 = Vector2(
			board.position.x + _fx_rng.randf() * board.size.x,
			board.position.y + _fx_rng.randf() * board.size.y * 0.7
		)
		var color: Color = [COLOR_GOLD, COLOR_TEAL, Color(0.66, 0.61, 0.96), Color(0.96, 0.93, 0.86)][i % 4]
		_particles.append({
			"pos": pos,
			"vel": Vector2(_fx_rng.randf_range(-60.0, 60.0), _fx_rng.randf_range(-190.0, -70.0)),
			"color": color,
			"age": 0.0,
			"life": _fx_rng.randf_range(1.3, 2.4),
			"size": _fx_rng.randf_range(4.0, 7.5),
			"gravity": 150.0,
			"drag": 0.9,
			"shape": 2,
		})


func _flora_color(sim: BattleSim, kind: StringName) -> Color:
	if sim != null:
		var def: FloraDef = sim.get_flora_def(kind)
		if def != null:
			return def.placeholder_color
	return COLOR_TEAL


func _enemy_color(sim: BattleSim, kind: StringName) -> Color:
	if sim != null:
		var def: EnemyDef = sim.get_enemy_def(kind)
		if def != null:
			return def.placeholder_color
	return Color(0.13, 0.11, 0.20)


# ---------------------------------------------------------------------------
# Effect builders
# ---------------------------------------------------------------------------

func _add_float(pos: Vector2, text: String, color: Color, font_size: int = 22, life: float = 0.85, rise: float = 38.0) -> void:
	_floats.append({"pos": pos, "text": text, "color": color, "age": 0.0, "life": life, "size": font_size, "rise": rise})


func _add_ring(pos: Vector2, color: Color, r0: float, r1: float, width: float, life: float) -> void:
	_rings.append({"pos": pos, "color": color, "r0": r0, "r1": r1, "width": width, "age": 0.0, "life": life})


func _spawn_particles(pos: Vector2, color: Color, count: int, speed_min: float, speed_max: float, life: float, gravity: float, size: float, shape: int, spread: float, direction: float) -> void:
	for i in count:
		var angle: float = direction + _fx_rng.randf_range(-spread * 0.5, spread * 0.5)
		var speed: float = _fx_rng.randf_range(speed_min, speed_max)
		_particles.append({
			"pos": pos + Vector2(_fx_rng.randf_range(-6.0, 6.0), _fx_rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"color": color,
			"age": 0.0,
			"life": life * _fx_rng.randf_range(0.75, 1.15),
			"size": size * _fx_rng.randf_range(0.7, 1.2),
			"gravity": gravity,
			"drag": 0.8,
			"shape": shape,
		})


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if controller == null:
		return
	var sim: BattleSim = controller.sim
	if sim == null:
		return
	var view_size: Vector2 = get_viewport_rect().size
	_draw_backdrop(view_size, sim)
	_draw_board(sim)
	_draw_wardstones(sim)
	_draw_ghost_pre(sim)
	_draw_flora(sim)
	_draw_lumen_drops(sim)
	_draw_enemies(sim)
	_draw_projectiles(sim)
	_draw_sweeps()
	_draw_effects()
	_draw_tool_marker(sim)
	_draw_screen_flash(view_size)
	_draw_banner()


func _draw_backdrop(view_size: Vector2, sim: BattleSim) -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), COLOR_SKY_INK)

	# Broad ambient light pools: warm lantern light from the left (garden),
	# cool Gloam-violet fill from the right (forest).
	for i in 3:
		draw_circle(Vector2(150.0, 470.0), 430.0 - float(i) * 110.0, Color(1.0, 0.62, 0.32, 0.030 + float(i) * 0.012))
		draw_circle(Vector2(1540.0, 460.0), 540.0 - float(i) * 140.0, Color(0.42, 0.30, 0.66, 0.032 + float(i) * 0.012))

	var board: Rect2 = BattleLayout.board_rect()
	var frame_margin: float = 22.0

	# Right side: the mist road beyond the last column.
	var road_x: float = board.end.x + frame_margin
	draw_rect(Rect2(road_x, 0.0, maxf(view_size.x - road_x, 0.0), view_size.y), Color(0.070, 0.062, 0.155, 1.0))
	for lane in SimConstants.GRID_LANES:
		var drift: float = sin(anim_time * 0.55 + float(lane) * 1.3) * 16.0
		var mist_center: Vector2 = Vector2(road_x + 46.0 + drift, BattleLayout.lane_center_y(lane) + 12.0)
		draw_colored_polygon(PlaceholderArt.ellipse_points(mist_center, 54.0, 34.0, 16), Color(0.50, 0.40, 0.78, 0.10))
		draw_colored_polygon(PlaceholderArt.ellipse_points(mist_center + Vector2(0.0, -20.0), 38.0, 20.0, 14), Color(0.60, 0.52, 0.86, 0.07))

	# Left side: warm flagstone terrace that leads to the Wardstones.
	var terrace: Rect2 = Rect2(0.0, board.position.y - frame_margin, BattleLayout.ORIGIN.x - 96.0, board.size.y + frame_margin * 2.0)
	draw_rect(terrace, Color(0.085, 0.095, 0.150, 1.0))
	for lane in SimConstants.GRID_LANES:
		var lane_top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		var lane_center: float = BattleLayout.lane_center_y(lane)
		var band: Rect2 = Rect2(12.0, lane_top + 9.0, terrace.size.x - 24.0, BattleLayout.TILE_H - 18.0)
		draw_rect(band, Color(0.115, 0.120, 0.180, 1.0) if lane % 2 == 0 else Color(0.100, 0.108, 0.165, 1.0))
		draw_rect(band, Color(0.22, 0.24, 0.34, 0.55), false, 2.0)
		# Flagstone seams.
		for seam in 3:
			var seam_x: float = band.position.x + band.size.x * float(seam + 1) / 4.0
			draw_line(Vector2(seam_x, band.position.y + 6.0), Vector2(seam_x, band.end.y - 6.0), Color(0.20, 0.21, 0.30, 0.40), 2.0, true)
		# A small garden lamp at the terrace edge.
		var lamp: Vector2 = Vector2(46.0, lane_center)
		PlaceholderArt.draw_glow(self, lamp, 44.0, COLOR_GOLD, 0.55 + 0.10 * sin(anim_time * 2.0 + float(lane)))
		draw_rect(Rect2(lamp.x - 3.0, lamp.y - 4.0, 6.0, 22.0), Color(0.30, 0.24, 0.20, 1.0))
		draw_circle(lamp, 8.5, Color(1.0, 0.82, 0.52, 1.0))
		draw_circle(lamp + Vector2(-2.0, -2.0), 3.5, Color(1.0, 0.97, 0.86, 1.0))

	# Wardstone alcove strip between terrace and board.
	var alcove_x: float = BattleLayout.ORIGIN.x - 98.0
	var alcove_w: float = 80.0
	var alcove: Rect2 = Rect2(alcove_x, board.position.y - frame_margin, alcove_w, board.size.y + frame_margin * 2.0)
	draw_rect(alcove, Color(0.070, 0.085, 0.125, 1.0))
	draw_line(Vector2(alcove.position.x, alcove.position.y), Vector2(alcove.position.x, alcove.end.y), Color(0.26, 0.34, 0.36, 0.55), 2.0, true)

	# Left threshold energy lines per lane (teal while armed, dull red when spent).
	for lane in SimConstants.GRID_LANES:
		var stone: SimWardstone = sim.get_wardstone(lane)
		var armed: bool = stone == null or stone.armed
		var lane_top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H + 10.0
		var lane_bottom: float = lane_top + BattleLayout.TILE_H - 20.0
		if armed:
			var pulse: float = 0.55 + 0.25 * sin(anim_time * 2.4 + float(lane) * 0.9)
			draw_line(Vector2(BattleLayout.ORIGIN.x - 3.0, lane_top), Vector2(BattleLayout.ORIGIN.x - 3.0, lane_bottom), Color(0.56, 0.94, 0.78, 0.30 + 0.25 * pulse), 4.0, true)
		else:
			draw_line(Vector2(BattleLayout.ORIGIN.x - 3.0, lane_top), Vector2(BattleLayout.ORIGIN.x - 3.0, lane_bottom), Color(0.70, 0.30, 0.30, 0.28), 3.0, true)

	# Drifting fireflies in the dark margin areas.
	var t: float = anim_time
	for i in 18:
		var bx: float = 24.0 + float((i * 97) % 330)
		var by: float = BattleLayout.ORIGIN.y - 10.0 + float((i * 53) % 670)
		var dot: Vector2 = Vector2(
			bx + sin(t * (0.35 + float(i % 5) * 0.07) + float(i) * 1.7) * 22.0,
			by + cos(t * (0.28 + float(i % 4) * 0.06) + float(i) * 0.9) * 18.0
		)
		var twinkle: float = 0.35 + 0.35 * sin(t * 2.1 + float(i) * 2.3)
		draw_circle(dot, 3.2, Color(1.0, 0.86, 0.52, twinkle * 0.8))
		draw_circle(dot, 1.5, Color(1.0, 0.97, 0.86, twinkle))


func _draw_board(sim: BattleSim) -> void:
	var board: Rect2 = BattleLayout.board_rect()
	draw_style_box(_frame_style, board.grow(22.0))

	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var terrain: int = sim.grid.get_terrain(lane, column)
			var pair: Array = _tile_styles.get(terrain, _tile_styles[SimGrid.Terrain.LOAM])
			var style: StyleBoxFlat = pair[(lane + column) % 2]
			draw_style_box(style, BattleLayout.cell_rect(lane, column).grow(-3.0))


func _draw_wardstones(sim: BattleSim) -> void:
	for lane in SimConstants.GRID_LANES:
		var stone: SimWardstone = sim.get_wardstone(lane)
		var armed: bool = stone.armed if stone != null else true
		var flash: float = float(_wardstone_flash.get(lane, 0.0))
		PlaceholderArt.draw_wardstone(self, BattleLayout.wardstone_center(lane), 38.0, armed, anim_time, flash)


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < SimConstants.GRID_LANES and cell.y >= 0 and cell.y < SimConstants.GRID_COLUMNS


func _draw_ghost_pre(sim: BattleSim) -> void:
	if controller.paused or sim.is_finished():
		return
	var cell: Vector2i = controller.hovered_cell
	if not _in_grid(cell):
		return
	var rect: Rect2 = BattleLayout.cell_rect(cell.x, cell.y).grow(-5.0)

	if controller.shovel_active:
		var plant: SimFlora = sim.get_flora_at(cell.x, cell.y)
		if plant != null:
			draw_rect(rect, Color(1.0, 0.48, 0.40, 0.20))
			draw_rect(rect, Color(1.0, 0.56, 0.46, 0.95), false, 3.0)
		else:
			draw_rect(rect, Color(1.0, 1.0, 1.0, 0.06))
			draw_rect(rect, Color(1.0, 1.0, 1.0, 0.22), false, 2.0)
		return

	var card_index: int = controller.selected_card
	if card_index >= 0 and card_index < sim.loadout.size():
		var kind: StringName = sim.loadout[card_index]
		var def: FloraDef = sim.get_flora_def(kind)
		var accent: Color = def.placeholder_color if def != null else COLOR_TEAL
		var rejection: StringName = sim.get_plant_rejection(kind, cell.x, cell.y)
		if rejection == &"":
			draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.16))
			draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.90), false, 3.0)
			PlaceholderArt.draw_flora(self, kind, BattleLayout.cell_center(cell.x, cell.y) + Vector2(0.0, 6.0), 52.0, accent, anim_time, 0.55)
		else:
			draw_rect(rect, Color(1.0, 0.36, 0.32, 0.15))
			draw_rect(rect, Color(1.0, 0.44, 0.38, 0.90), false, 3.0)
		return

	draw_rect(rect, Color(1.0, 1.0, 1.0, 0.06), false, 2.0)


func _draw_tool_marker(sim: BattleSim) -> void:
	if controller.paused or sim.is_finished():
		return
	var cell: Vector2i = controller.hovered_cell
	if not _in_grid(cell):
		return
	var invalid: bool = false
	if controller.shovel_active:
		invalid = sim.get_flora_at(cell.x, cell.y) == null
	elif controller.selected_card >= 0 and controller.selected_card < sim.loadout.size():
		var kind: StringName = sim.loadout[controller.selected_card]
		invalid = sim.get_plant_rejection(kind, cell.x, cell.y) != &""
	else:
		return
	if not invalid:
		return
	var rect: Rect2 = BattleLayout.cell_rect(cell.x, cell.y)
	var badge: Vector2 = rect.position + Vector2(rect.size.x - 26.0, 26.0)
	draw_circle(badge, 14.0, Color(0.10, 0.04, 0.05, 0.92))
	draw_arc(badge, 14.0, 0.0, TAU, 20, Color(1.0, 0.5, 0.42, 0.9), 2.0, true)
	draw_line(badge + Vector2(-5.0, -5.0), badge + Vector2(5.0, 5.0), Color(1.0, 0.56, 0.48, 1.0), 3.0, true)
	draw_line(badge + Vector2(-5.0, 5.0), badge + Vector2(5.0, -5.0), Color(1.0, 0.56, 0.48, 1.0), 3.0, true)


func _draw_lumen_drops(sim: BattleSim) -> void:
	for drop in sim.lumen_drops:
		var bob: float = sin(anim_time * 2.2 + float(drop.id) * 1.1) * 3.5
		var pos: Vector2 = BattleLayout.world_pos(drop.pos_x, drop.lane) + Vector2(0.0, -12.0 + bob)
		var ttl: int = maxi(drop.expires_tick - drop.spawn_tick, 1)
		var fraction: float = clampf(float(drop.expires_tick - sim.current_tick) / float(ttl), 0.0, 1.0)
		var alpha: float = 1.0
		if fraction < 0.25:
			alpha = 0.55 + 0.45 * absf(sin(anim_time * 9.0))
		var hovered: bool = controller.hovered_drop_id == drop.id and not controller.paused and not sim.is_finished()
		var radius: float = 15.5 if hovered else 13.0
		PlaceholderArt.draw_lumen_mote(self, pos, radius, anim_time, hovered, alpha)
		draw_arc(pos, 27.0, -PI * 0.5, -PI * 0.5 + TAU * fraction, 36, Color(1.0, 0.85, 0.50, 0.62 * alpha), 3.0, true)
		if hovered:
			draw_arc(pos, 34.0 + sin(anim_time * 5.0) * 1.5, 0.0, TAU, 40, Color(1.0, 0.93, 0.68, 0.88), 2.5, true)
			draw_colored_polygon(PlaceholderArt.ellipse_points(pos + Vector2(0.0, 44.0), 20.0, 6.0, 14), Color(1.0, 0.82, 0.48, 0.30))


func _draw_flora(sim: BattleSim) -> void:
	for plant in sim.flora:
		if not plant.alive:
			continue
		var def: FloraDef = sim.get_flora_def(plant.kind)
		var color: Color = def.placeholder_color if def != null else COLOR_TEAL
		var center: Vector2 = BattleLayout.cell_center(plant.lane, plant.column) + Vector2(0.0, 6.0)
		var radius: float = 52.0
		var pop_age: float = float(_flora_pop.get(plant.id, 99.0))
		if pop_age < 0.32:
			var pop_t: float = clampf(pop_age / 0.32, 0.0, 1.0)
			var ease_t: float = 1.0 - pow(1.0 - pop_t, 3.0)
			radius *= 0.45 + 0.55 * ease_t + 0.10 * sin(pop_t * PI)
		var flash: float = float(_flashes.get("f%d" % plant.id, 0.0))
		var shake := Vector2.ZERO
		if flash > 0.0:
			shake.x = sin(anim_time * 70.0 + float(plant.id)) * 4.5 * clampf(flash / 0.18, 0.0, 1.0)
			shake.y = cos(anim_time * 55.0 + float(plant.id)) * 1.5 * clampf(flash / 0.18, 0.0, 1.0)
		PlaceholderArt.draw_flora(self, plant.kind, center + shake, radius, color, anim_time + float(plant.id) * 0.73, 1.0)
		if flash > 0.0:
			var ring_t: float = 1.0 - clampf(flash / 0.18, 0.0, 1.0)
			draw_arc(center, 34.0 + 20.0 * ring_t, 0.0, TAU, 24, Color(1.0, 0.72, 0.5, 0.7 * (1.0 - ring_t)), 3.0, true)
		if def != null and def.behavior == M1Catalog.PRODUCER and plant.produce_timer > 0 and plant.produce_timer <= 30:
			var pulse: float = 0.5 + 0.5 * sin(anim_time * 8.0)
			draw_arc(center + Vector2(0.0, -4.0), 42.0, 0.0, TAU, 30, Color(1.0, 0.85, 0.5, 0.25 + 0.40 * pulse), 2.5, true)
		if plant.hp < plant.max_hp:
			_draw_health_bar(center + Vector2(0.0, 50.0), 46.0, float(plant.hp) / float(maxi(plant.max_hp, 1)), Color(0.50, 0.92, 0.68))


func _draw_enemies(sim: BattleSim) -> void:
	for enemy in sim.enemies:
		if not enemy.alive:
			continue
		var def: EnemyDef = sim.get_enemy_def(enemy.kind)
		var color: Color = def.placeholder_color if def != null else Color(0.13, 0.11, 0.20)
		var base: Vector2 = BattleLayout.world_pos(enemy.pos_x, enemy.lane) + Vector2(0.0, 8.0)
		var radius: float = 46.0
		match enemy.kind:
			&"skitter":
				radius = 36.0
			&"barkback":
				radius = 56.0
		var alpha: float = 1.0
		var spawn_age: float = float(_enemy_spawn.get(enemy.id, 99.0))
		if spawn_age < 0.35:
			var spawn_t: float = clampf(spawn_age / 0.35, 0.0, 1.0)
			radius *= 0.72 + 0.28 * spawn_t
			alpha = 0.35 + 0.65 * spawn_t
		var lunge: float = 0.0
		if enemy.attack_cooldown > 0 and enemy.attack_interval_ticks > 0 and enemy.attack_cooldown > enemy.attack_interval_ticks - 7:
			lunge = clampf(1.0 - float(enemy.attack_interval_ticks - enemy.attack_cooldown) / 7.0, 0.0, 1.0)
		var phase: float = float(sim.current_tick) * 0.16 + float(enemy.id) * 1.9
		var bob: float = sin(phase) * 2.0
		PlaceholderArt.draw_enemy(self, enemy.kind, base + Vector2(0.0, bob), radius, color, phase, alpha, lunge)
		var flash: float = float(_flashes.get("e%d" % enemy.id, 0.0))
		if flash > 0.0:
			var flash_t: float = 1.0 - clampf(flash / 0.16, 0.0, 1.0)
			draw_arc(base + Vector2(0.0, -6.0), 26.0 + 18.0 * flash_t, 0.0, TAU, 20, Color(1.0, 0.95, 0.78, 0.75 * (1.0 - flash_t)), 3.0, true)
		if enemy.hp < enemy.max_hp:
			var bar_center: Vector2 = base + Vector2(0.0, -radius * 1.16 - 14.0)
			var bar_width: float = 62.0 if enemy.kind == &"barkback" else 50.0
			_draw_health_bar(bar_center, bar_width, float(enemy.hp) / float(maxi(enemy.max_hp, 1)), Color(0.82, 1.0, 0.42))
			if enemy.armor > 0:
				for i in mini(enemy.armor, 6):
					var pip: Vector2 = bar_center + Vector2(bar_width * 0.5 + 10.0 + float(i) * 11.0, 0.0)
					draw_colored_polygon(PackedVector2Array([
						pip + Vector2(0.0, -5.0), pip + Vector2(5.0, 0.0), pip + Vector2(0.0, 5.0), pip + Vector2(-5.0, 0.0),
					]), Color(0.76, 0.68, 0.56, 0.95))


func _draw_health_bar(center: Vector2, width: float, ratio: float, base_color: Color) -> void:
	var height: float = 7.0
	var clamped: float = clampf(ratio, 0.0, 1.0)
	var color: Color = base_color
	if clamped <= 0.25:
		color = Color(1.0, 0.46, 0.40)
	elif clamped <= 0.5:
		color = Color(1.0, 0.76, 0.48)
	var rect: Rect2 = Rect2(center.x - width * 0.5, center.y - height * 0.5, width, height)
	draw_rect(rect.grow(2.5), Color(0.03, 0.04, 0.08, 0.78))
	draw_rect(rect, Color(0.15, 0.17, 0.24, 0.95))
	if clamped > 0.0:
		draw_rect(Rect2(rect.position, Vector2(width * clamped, height)), color)
		draw_rect(Rect2(rect.position, Vector2(width * clamped, 2.0)), Color(1.0, 1.0, 1.0, 0.28))


func _draw_projectiles(sim: BattleSim) -> void:
	for shot in sim.projectiles:
		if not shot.alive:
			continue
		if shot.is_lobbed:
			var total: int = maxi(shot.total_flight_ticks, 1)
			var progress: float = clampf(1.0 - float(shot.flight_ticks_left) / float(total), 0.0, 1.0)
			var sx: float = BattleLayout.world_x(float(shot.start_x))
			var ix: float = BattleLayout.world_x(float(shot.impact_x))
			var x: float = lerpf(sx, ix, progress)
			var ground_y: float = BattleLayout.lane_center_y(shot.lane) + 12.0
			var arc: float = sin(progress * PI)
			var pos: Vector2 = Vector2(x, ground_y - 30.0 - arc * 108.0)
			var shadow_scale: float = 1.0 - arc * 0.55
			draw_colored_polygon(PlaceholderArt.ellipse_points(Vector2(x, ground_y), 18.0 * shadow_scale, 6.0 * shadow_scale, 14), Color(0.02, 0.03, 0.06, 0.30))
			draw_line(pos + Vector2(-20.0, 6.0 - 10.0 * (1.0 - progress)), pos, Color(1.0, 0.58, 0.28, 0.32), 6.0, true)
			PlaceholderArt.draw_projectile(self, shot.kind, pos, 11.0)
		else:
			var pos: Vector2 = Vector2(BattleLayout.world_x(float(shot.pos_x)), BattleLayout.lane_center_y(shot.lane) - 8.0)
			PlaceholderArt.draw_projectile(self, shot.kind, pos, 9.0)


func _draw_sweeps() -> void:
	var board: Rect2 = BattleLayout.board_rect()
	for sweep in _sweeps:
		var lane: int = int(sweep["lane"])
		var t: float = clampf(float(sweep["age"]) / float(sweep["life"]), 0.0, 1.0)
		var lane_top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		var head_x: float = board.position.x - 26.0 + (board.size.x + 52.0) * t
		var fade: float = 1.0 - t
		# Brightened trail behind the sweep head.
		var trail_end: float = clampf(head_x, board.position.x, board.end.x)
		if trail_end > board.position.x:
			draw_rect(Rect2(board.position.x, lane_top + 4.0, trail_end - board.position.x, BattleLayout.TILE_H - 8.0), Color(0.56, 0.94, 0.78, 0.22 * fade))
		PlaceholderArt.draw_glow(self, Vector2(head_x, BattleLayout.lane_center_y(lane)), 96.0 * (1.0 - 0.35 * t), Color(0.74, 1.0, 0.90, 1.0), 0.9 * fade)
		draw_line(Vector2(head_x, lane_top + 10.0), Vector2(head_x, lane_top + BattleLayout.TILE_H - 10.0), Color(0.82, 1.0, 0.93, 0.9 * fade), 7.0, true)


func _draw_effects() -> void:
	for ring in _rings:
		var t: float = clampf(float(ring["age"]) / float(ring["life"]), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var radius: float = lerpf(float(ring["r0"]), float(ring["r1"]), eased)
		var color: Color = ring["color"]
		draw_arc(ring["pos"], radius, 0.0, TAU, 36, Color(color.r, color.g, color.b, 0.8 * (1.0 - t)), float(ring["width"]) * (1.0 - 0.45 * t), true)

	for particle in _particles:
		var t: float = clampf(float(particle["age"]) / float(particle["life"]), 0.0, 1.0)
		var color: Color = particle["color"]
		var alpha: float = (1.0 - t * t)
		var pos: Vector2 = particle["pos"]
		var psize: float = float(particle["size"]) * (1.0 - 0.35 * t)
		match int(particle["shape"]):
			1:  # spark: short streak along velocity
				var vel: Vector2 = particle["vel"]
				var dir: Vector2 = vel.normalized() if vel.length_squared() > 0.01 else Vector2.RIGHT
				draw_line(pos, pos - dir * psize * 2.4, Color(color.r, color.g, color.b, alpha), maxf(2.0, psize * 0.6), true)
			2:  # confetti / leaf fleck: small diamond
				draw_colored_polygon(PackedVector2Array([
					pos + Vector2(0.0, -psize), pos + Vector2(psize * 0.8, 0.0), pos + Vector2(0.0, psize), pos + Vector2(-psize * 0.8, 0.0),
				]), Color(color.r, color.g, color.b, alpha))
			_:  # mote
				draw_circle(pos, psize, Color(color.r, color.g, color.b, alpha))

	for entry in _floats:
		var t: float = clampf(float(entry["age"]) / float(entry["life"]), 0.0, 1.0)
		var fade: float = 1.0 - pow(t, 3.0)
		var pos: Vector2 = entry["pos"] + Vector2(0.0, -float(entry["rise"]) * (1.0 - pow(1.0 - t, 2.2)))
		var color: Color = entry["color"]
		_draw_centered_text(str(entry["text"]), pos, int(entry["size"]), Color(color.r, color.g, color.b, fade), 6, Color(0.03, 0.04, 0.09, 0.85 * fade))


func _draw_screen_flash(view_size: Vector2) -> void:
	if _screen_flash <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(_screen_flash_color.r, _screen_flash_color.g, _screen_flash_color.b, 0.26 * _screen_flash))


func _draw_banner() -> void:
	if _banner.is_empty():
		return
	var age: float = float(_banner["age"])
	var life: float = float(_banner["life"])
	if age >= life:
		return
	var fade_in: float = clampf(age / 0.22, 0.0, 1.0)
	var fade_out: float = clampf((life - age) / 0.4, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	var slide: float = (1.0 - (1.0 - pow(1.0 - fade_in, 3.0))) * -18.0
	var board: Rect2 = BattleLayout.board_rect()
	var center: Vector2 = Vector2(board.position.x + board.size.x * 0.5, board.position.y + board.size.y * 0.34 + slide)
	var color: Color = _banner["color"]
	var box: Rect2 = Rect2(center.x - 390.0, center.y - 64.0, 780.0, 128.0)
	draw_rect(box, Color(0.040, 0.050, 0.110, 0.88 * alpha))
	draw_rect(box, Color(color.r, color.g, color.b, 0.80 * alpha), false, 3.0)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 4.0)), Color(color.r, color.g, color.b, 0.90 * alpha))
	_draw_centered_text(str(_banner["text"]), Vector2(center.x, box.position.y + 62.0), 46, Color(COLOR_BONE.r, COLOR_BONE.g, COLOR_BONE.b, alpha), 10, Color(0.02, 0.03, 0.08, 0.9 * alpha))
	_draw_centered_text(str(_banner["sub"]), Vector2(center.x, box.position.y + 101.0), 24, Color(color.r, color.g, color.b, alpha), 6, Color(0.02, 0.03, 0.08, 0.9 * alpha))


func _draw_centered_text(text: String, pos: Vector2, font_size: int, color: Color, outline_size: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var draw_pos: Vector2 = Vector2(pos.x - text_width * 0.5, pos.y)
	if outline_size > 0:
		draw_string_outline(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
	draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
