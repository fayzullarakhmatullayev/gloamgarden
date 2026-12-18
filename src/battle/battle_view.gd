class_name BattleView
extends Node2D
## Battle world renderer.
##
## Reads the simulation state every frame and draws the whole garden.
## Characters use the hand-illustrated SVG sprites from ArtLibrary (with
## PlaceholderArt as an automatic fallback), while terrain, lighting, Dusk
## tinting, weather and effects are drawn with CanvasItem primitives.
## Presentation-only: it never mutates simulation state. Simulation events are
## translated into short-lived visual effects (floating numbers, bursts, rings,
## beams, Wardstone sweeps, Dusk weather, banners).

const COLOR_SKY_INK: Color = Color(0.055, 0.070, 0.160, 1.0)
const COLOR_SOIL_BASE: Color = Color(0.150, 0.245, 0.215, 1.0)
const COLOR_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)
const COLOR_GOLD: Color = Color(1.0, 0.80, 0.48, 1.0)
const COLOR_AMBER: Color = Color(1.0, 0.62, 0.32, 1.0)
const COLOR_DANGER: Color = Color(1.0, 0.42, 0.36, 1.0)
const COLOR_BONE: Color = Color(0.96, 0.93, 0.86, 1.0)
const COLOR_GLOAM: Color = Color(0.62, 0.48, 0.86, 1.0)
const COLOR_FROST: Color = Color(0.62, 0.90, 1.0, 1.0)
const COLOR_DAWN: Color = Color(1.0, 0.90, 0.62, 1.0)
const COLOR_HEAL: Color = Color(0.62, 1.0, 0.72, 1.0)
const COLOR_PETAL: Color = Color(0.95, 0.74, 1.0, 1.0)

## Dusk lighting stops (0 Golden Hour, 1 Dusk, 2 Deep Night). Kept light and
## luminous so the garden stays readable and cheerful even at Deep Night.
const DUSK_OVERLAY_DUSK: Color = Color(0.86, 0.42, 0.42, 0.13)
const DUSK_OVERLAY_NIGHT: Color = Color(0.16, 0.16, 0.46, 0.30)

const DEFAULT_THEME: StringName = &"meadow_morning"

## Per-garden backdrops. Each slice level names a "theme" in its config; the
## theme sets the sky, sun/moon and every terrain colour so each spot reads as
## a distinct place and time of day. Palettes are light and saturated
## (storybook daylight), including the moonlit final garden.
const THEMES: Dictionary = {
	&"meadow_morning": {
		"sky_top": Color(0.56, 0.80, 0.98), "sky_bottom": Color(1.0, 0.94, 0.78),
		"sun": Color(1.0, 0.86, 0.42), "sun_x": 0.20,
		"grass_a": Color(0.58, 0.82, 0.44), "grass_b": Color(0.53, 0.77, 0.41),
		"stone_a": Color(0.79, 0.75, 0.67), "stone_b": Color(0.74, 0.70, 0.62),
		"pond_a": Color(0.38, 0.78, 0.95), "pond_b": Color(0.34, 0.72, 0.91),
		"shade_a": Color(0.70, 0.60, 0.92), "shade_b": Color(0.65, 0.55, 0.88),
		"high_a": Color(0.80, 0.84, 0.45), "high_b": Color(0.75, 0.79, 0.41),
		"road": Color(0.52, 0.46, 0.72), "mist": Color(0.90, 0.82, 1.0),
	},
	&"terrace_noon": {
		"sky_top": Color(0.48, 0.78, 0.98), "sky_bottom": Color(0.90, 0.97, 0.92),
		"sun": Color(1.0, 0.93, 0.58), "sun_x": 0.52,
		"grass_a": Color(0.48, 0.78, 0.46), "grass_b": Color(0.44, 0.73, 0.43),
		"stone_a": Color(0.86, 0.82, 0.72), "stone_b": Color(0.81, 0.77, 0.67),
		"pond_a": Color(0.30, 0.78, 0.94), "pond_b": Color(0.27, 0.73, 0.90),
		"shade_a": Color(0.72, 0.64, 0.94), "shade_b": Color(0.67, 0.59, 0.90),
		"high_a": Color(0.82, 0.86, 0.46), "high_b": Color(0.77, 0.81, 0.42),
		"road": Color(0.48, 0.48, 0.70), "mist": Color(0.86, 0.90, 1.0),
	},
	# Ladder 3/6 — bright afternoon: crisp blue sky, high sun, cool dappled grove.
	&"grove_afternoon": {
		"sky_top": Color(0.42, 0.82, 0.97), "sky_bottom": Color(0.84, 0.98, 0.96),
		"sun": Color(1.0, 0.95, 0.62), "sun_x": 0.62,
		"grass_a": Color(0.42, 0.78, 0.56), "grass_b": Color(0.38, 0.73, 0.52),
		"stone_a": Color(0.76, 0.82, 0.78), "stone_b": Color(0.71, 0.77, 0.73),
		"pond_a": Color(0.28, 0.76, 0.94), "pond_b": Color(0.25, 0.70, 0.90),
		"shade_a": Color(0.62, 0.58, 0.92), "shade_b": Color(0.57, 0.53, 0.88),
		"high_a": Color(0.76, 0.86, 0.46), "high_b": Color(0.71, 0.81, 0.43),
		"road": Color(0.44, 0.52, 0.70), "mist": Color(0.80, 0.90, 1.0),
	},
	# Ladder 4/6 — golden hour: amber sky, low warm sun over the lilyponds.
	&"pond_golden": {
		"sky_top": Color(0.97, 0.70, 0.50), "sky_bottom": Color(1.0, 0.92, 0.68),
		"sun": Color(1.0, 0.76, 0.36), "sun_x": 0.78,
		"grass_a": Color(0.68, 0.76, 0.40), "grass_b": Color(0.63, 0.72, 0.37),
		"stone_a": Color(0.84, 0.76, 0.62), "stone_b": Color(0.78, 0.70, 0.57),
		"pond_a": Color(0.44, 0.76, 0.86), "pond_b": Color(0.40, 0.70, 0.82),
		"shade_a": Color(0.72, 0.56, 0.82), "shade_b": Color(0.66, 0.51, 0.78),
		"high_a": Color(0.84, 0.82, 0.42), "high_b": Color(0.79, 0.77, 0.38),
		"road": Color(0.56, 0.44, 0.62), "mist": Color(0.98, 0.80, 0.82),
	},
	&"orchard_evening": {
		"sky_top": Color(0.84, 0.62, 0.84), "sky_bottom": Color(1.0, 0.84, 0.62),
		"sun": Color(1.0, 0.78, 0.46), "sun_x": 0.30,
		"grass_a": Color(0.54, 0.74, 0.42), "grass_b": Color(0.50, 0.70, 0.39),
		"stone_a": Color(0.84, 0.76, 0.66), "stone_b": Color(0.78, 0.71, 0.61),
		"pond_a": Color(0.46, 0.72, 0.90), "pond_b": Color(0.42, 0.67, 0.86),
		"shade_a": Color(0.68, 0.54, 0.86), "shade_b": Color(0.63, 0.49, 0.82),
		"high_a": Color(0.80, 0.80, 0.42), "high_b": Color(0.75, 0.75, 0.39),
		"road": Color(0.56, 0.44, 0.68), "mist": Color(0.98, 0.82, 0.90),
	},
	&"heartwood_night": {
		"sky_top": Color(0.30, 0.36, 0.72), "sky_bottom": Color(0.64, 0.60, 0.92),
		"sun": Color(0.92, 0.95, 1.0), "sun_x": 0.78,
		"grass_a": Color(0.38, 0.64, 0.56), "grass_b": Color(0.34, 0.59, 0.52),
		"stone_a": Color(0.60, 0.62, 0.78), "stone_b": Color(0.55, 0.57, 0.74),
		"pond_a": Color(0.32, 0.60, 0.90), "pond_b": Color(0.28, 0.55, 0.86),
		"shade_a": Color(0.52, 0.46, 0.82), "shade_b": Color(0.47, 0.41, 0.78),
		"high_a": Color(0.54, 0.68, 0.46), "high_b": Color(0.50, 0.63, 0.43),
		"road": Color(0.32, 0.32, 0.60), "mist": Color(0.66, 0.62, 0.96),
	},
}

var controller = null  # BattleController (untyped to avoid cyclic class references)
var anim_time: float = 0.0

var _frame_style: StyleBoxFlat
var _float_style: StyleBoxFlat
var _tile_styles: Dictionary = {}  # SimGrid.Terrain -> [StyleBoxFlat, StyleBoxFlat]
var _theme: Dictionary = {}
var _theme_id: StringName = &""
var _fx_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Effects (presentation only)
var _floats: Array[Dictionary] = []
var _float_seq: int = 0              # staggers overlapping floating numbers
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
# M2 presentation state
var _beams: Array[Dictionary] = []        # Heartroot piercing beams
var _dawnlances: Array[Dictionary] = []   # Dawnlance lane rays
var _rain_time: float = 0.0               # Raincall downpour remaining (s)
var _dusk_level: float = 0.0              # smooth 0..2 following the sim dusk phase
var _shake: float = 0.0                   # screen-shake energy (decays to 0)
var _heal_sparkle: float = 0.0            # brief green shimmer after Raincall
var _frost_pulses: Array[Dictionary] = [] # Frostfern 3x3 cell tints
var _droplets: Array[Dictionary] = []     # Raincall splashes on healed flora
var _spits: Array[Dictionary] = []        # Sporecap globs arcing from cap to flora
var _world_offset: Vector2 = Vector2.ZERO # camera-shake translation for the current draw pass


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

	# Shared pill used behind every floating number (colours are set per draw).
	_float_style = StyleBoxFlat.new()
	_float_style.bg_color = Color(0.045, 0.055, 0.125, 0.88)
	_float_style.border_color = Color(1.0, 0.9, 0.6, 0.9)
	_float_style.set_border_width_all(2)
	_float_style.set_corner_radius_all(12)

	_apply_theme(DEFAULT_THEME)


func _add_tile_styles(terrain: int, color_a: Color, color_b: Color) -> void:
	var pair: Array[StyleBoxFlat] = []
	for color in [color_a, color_b]:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = color.lightened(0.30)
		style.set_border_width_all(2)
		style.set_corner_radius_all(10)
		pair.append(style)
	_tile_styles[terrain] = pair


## Applies a garden theme (sky, sun, lawn and terrain colours). Cheap and only
## runs when the level's theme changes.
func _apply_theme(theme_id: StringName) -> void:
	if theme_id == _theme_id and not _theme.is_empty():
		return
	_theme_id = theme_id
	_theme = THEMES.get(theme_id, THEMES[DEFAULT_THEME]) as Dictionary
	var grass_a: Color = _theme["grass_a"] as Color
	_frame_style.bg_color = grass_a.darkened(0.34)
	_frame_style.border_color = grass_a.lightened(0.32)
	_add_tile_styles(SimGrid.Terrain.LOAM, grass_a, _theme["grass_b"] as Color)
	_add_tile_styles(SimGrid.Terrain.STONE, _theme["stone_a"] as Color, _theme["stone_b"] as Color)
	_add_tile_styles(SimGrid.Terrain.POND, _theme["pond_a"] as Color, _theme["pond_b"] as Color)
	_add_tile_styles(SimGrid.Terrain.SHADE, _theme["shade_a"] as Color, _theme["shade_b"] as Color)
	_add_tile_styles(SimGrid.Terrain.HIGH_GROUND, _theme["high_a"] as Color, _theme["high_b"] as Color)


func reset() -> void:
	var cfg: Dictionary = {}
	if controller != null:
		cfg = controller.level_cfg
	_apply_theme(StringName(str(cfg.get("theme", DEFAULT_THEME))))
	_floats.clear()
	_float_seq = 0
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
	_beams.clear()
	_dawnlances.clear()
	_rain_time = 0.0
	_dusk_level = 0.0
	_shake = 0.0
	_heal_sparkle = 0.0
	_frost_pulses.clear()
	_droplets.clear()
	_spits.clear()


# ---------------------------------------------------------------------------
# Presentation animation + event translation
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	anim_time += delta

	# Dusk lighting eases toward the simulation's current phase.
	var target_dusk: float = 0.0
	if controller != null and controller.sim != null:
		target_dusk = float(controller.sim.get_dusk_phase())
	_dusk_level = move_toward(_dusk_level, target_dusk, delta * 0.55)
	_shake = maxf(0.0, _shake - delta * 2.6)
	_rain_time = maxf(0.0, _rain_time - delta)
	_heal_sparkle = maxf(0.0, _heal_sparkle - delta * 1.2)

	var b: int = 0
	while b < _beams.size():
		_beams[b]["age"] = float(_beams[b]["age"]) + delta
		if float(_beams[b]["age"]) >= float(_beams[b]["life"]):
			_beams.remove_at(b)
		else:
			b += 1

	b = 0
	while b < _dawnlances.size():
		_dawnlances[b]["age"] = float(_dawnlances[b]["age"]) + delta
		if float(_dawnlances[b]["age"]) >= float(_dawnlances[b]["life"]):
			_dawnlances.remove_at(b)
		else:
			b += 1

	b = 0
	while b < _frost_pulses.size():
		_frost_pulses[b]["age"] = float(_frost_pulses[b]["age"]) + delta
		if float(_frost_pulses[b]["age"]) >= float(_frost_pulses[b]["life"]):
			_frost_pulses.remove_at(b)
		else:
			b += 1

	b = 0
	while b < _droplets.size():
		_droplets[b]["age"] = float(_droplets[b]["age"]) + delta
		if float(_droplets[b]["age"]) >= float(_droplets[b]["life"]):
			_droplets.remove_at(b)
		else:
			b += 1

	b = 0
	while b < _spits.size():
		_spits[b]["age"] = float(_spits[b]["age"]) + delta
		if float(_spits[b]["age"]) >= float(_spits[b]["life"]):
			_spits.remove_at(b)
		else:
			b += 1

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
			var death_reason: String = str(data.get("reason", "eaten"))
			var stampede: bool = death_reason == "stampede"
			var spat_on: bool = death_reason == "spat"
			_flora_pop.erase(int(data["flora_id"]))
			var death_text: String = "Trampled!" if stampede else ("Slimed!" if spat_on else "Overrun!")
			var death_color: Color = Color(0.76, 1.0, 0.46) if spat_on else Color(1.0, 0.62, 0.48)
			_add_float(pos + Vector2(0.0, -34.0), death_text, death_color, 26 if stampede else 24, 0.95, 36.0)
			_add_ring(pos, Color(1.0, 0.62, 0.42), 14.0, 74.0 if stampede else 58.0, 4.0, 0.34)
			_spawn_particles(pos, color.darkened(0.1), 16 if stampede else 12, 60.0, 190.0 if not stampede else 250.0, 0.6, 380.0, 5.5, 2, TAU, -PI * 0.5)
			if stampede:
				_shake = maxf(_shake, 0.45)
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
			var source_kind: StringName = StringName(str(data["source"]))
			var is_ember: bool = source_kind == &"ember"
			var is_weak: bool = bool(data.get("weak_point", false))
			var amount: int = int(data["amount"])
			var text_color: Color = Color(1.0, 0.72, 0.38) if is_ember else COLOR_BONE
			if source_kind == &"beam":
				text_color = COLOR_HEAL.lerp(COLOR_GOLD, 0.35)
			elif source_kind == &"dawnlance":
				text_color = COLOR_DAWN
			elif source_kind == &"petal":
				text_color = COLOR_PETAL
			var font_size: int = 22
			if is_ember or source_kind == &"beam" or source_kind == &"dawnlance":
				font_size = 27
			if is_weak:
				text_color = Color(1.0, 0.86, 0.40)
				font_size = 34
				_add_float(pos + Vector2(0.0, -66.0), "WEAK POINT!", Color(1.0, 0.92, 0.56), 20, 0.7, 30.0)
				_add_ring(pos + Vector2(0.0, -12.0), Color(1.0, 0.86, 0.44), 14.0, 70.0, 5.0, 0.3)
				_spawn_particles(pos, Color(1.0, 0.88, 0.50), 10, 70.0, 220.0, 0.5, 160.0, 5.0, 1, TAU, -PI * 0.5)
			var hit_text: String = "-%d" % amount if amount > 0 else "Blocked"
			_add_float(pos + Vector2(0.0, -34.0), hit_text, text_color, font_size, 0.8, 40.0)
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
			# The star falls from the top of the playfield and lands in its ground
			# nook; the landing burst is drawn in _draw_lumen_drops from the tick clock.
			pass
		BattleSim.EVENT_LUMEN_COLLECTED:
			var pos: Vector2 = BattleLayout.drop_rest_pos(int(data["lane"]), int(data["x"]))
			_lumen_pulse = 1.0
			_add_float(pos + Vector2(0.0, -22.0), "+%d Lumen" % int(data["value"]), COLOR_GOLD, 28, 1.05, 58.0)
			_add_ring(pos, COLOR_GOLD, 14.0, 76.0, 4.0, 0.42)
			_spawn_particles(pos, COLOR_GOLD, 12, 60.0, 190.0, 0.55, -70.0, 4.5, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_LUMEN_EXPIRED:
			var pos: Vector2 = BattleLayout.drop_rest_pos(int(data["lane"]), int(data["x"]))
			_add_float(pos + Vector2(0.0, -14.0), "Faded", Color(0.66, 0.68, 0.80), 20, 0.7, 26.0)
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
				var shot_kind: StringName = StringName(str(data.get("kind", &"thistle")))
				var direct_color: Color = Color(0.80, 0.70, 1.0) if shot_kind == &"petal" else Color(0.62, 0.96, 0.76)
				_add_ring(pos, direct_color, 6.0, 34.0, 3.0, 0.22)
				_spawn_particles(pos, direct_color, 4, 40.0, 110.0, 0.28, 120.0, 3.5, 1, 1.8, -PI * 0.5)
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
		# ------------------------------------------------------------------
		# M2 events
		# ------------------------------------------------------------------
		BattleSim.EVENT_DUSK_CHANGED:
			var phase_name: String = str(data.get("name", "dusk"))
			if phase_name == "deep_night":
				_banner = {
					"text": "Deep Night",
					"sub": "The Gloam quickens — every creature moves faster",
					"color": Color(0.62, 0.58, 1.0),
					"age": 0.0,
					"life": 3.4,
				}
				_screen_flash = 0.5
				_screen_flash_color = Color(0.30, 0.32, 0.85)
			else:
				_banner = {
					"text": "Dusk Falls",
					"sub": "Moonlight sharpens Frostfern and Heartroot · Lumen falls slower",
					"color": Color(1.0, 0.56, 0.52),
					"age": 0.0,
					"life": 3.2,
				}
				_screen_flash = 0.35
				_screen_flash_color = Color(0.9, 0.42, 0.5)
		BattleSim.EVENT_FLORA_PULSED:
			var behavior: StringName = StringName(str(data.get("behavior", &"pulser")))
			var p_lane: int = int(data["lane"])
			var p_col: int = int(data["column"])
			var p_hits: Array = data.get("hit_enemy_ids", [])
			if behavior == &"hazard":
				var hazard_pos: Vector2 = BattleLayout.cell_center(p_lane, p_col) + Vector2(0.0, 14.0)
				_add_ring(hazard_pos, Color(0.86, 1.0, 0.46), 10.0, 56.0, 3.5, 0.26)
				_spawn_particles(hazard_pos, Color(0.84, 1.0, 0.42), 7, 50.0, 150.0, 0.32, 180.0, 4.0, 1, TAU, -PI * 0.5)
				_add_float(hazard_pos + Vector2(0.0, -40.0), "Caltrops! -%d" % int(sim.get_flora_def(StringName(str(data["kind"]))).damage) if sim != null and sim.get_flora_def(StringName(str(data["kind"]))) != null else "Caltrops!", Color(0.86, 1.0, 0.50), 22, 0.7, 32.0)
				for enemy_id in p_hits:
					var hit_enemy: SimEnemy = sim.find_enemy(int(enemy_id)) if sim != null else null
					if hit_enemy != null and hit_enemy.alive:
						_flashes["e%d" % hit_enemy.id] = 0.16
			else:
				# Frostfern: 3x3 chill pulse centred on the plant.
				var rl: int = int(data.get("radius_lanes", 1))
				var rc: int = int(data.get("radius_columns", 1))
				_frost_pulses.append({"lane": p_lane, "column": p_col, "rl": rl, "rc": rc, "age": 0.0, "life": 0.5})
				var frost_center: Vector2 = BattleLayout.cell_center(p_lane, p_col)
				_add_ring(frost_center, COLOR_FROST, 24.0, 210.0, 7.0, 0.5)
				_add_ring(frost_center, Color(0.92, 0.98, 1.0), 12.0, 130.0, 3.5, 0.38)
				for k in 14:
					var fa: float = TAU * float(k) / 14.0 + 0.2
					var fp: Vector2 = frost_center + Vector2(cos(fa), sin(fa)) * 118.0
					_spawn_particles(fp, Color(0.86, 0.96, 1.0), 1, 10.0, 40.0, 0.6, 40.0, 4.5, 2, TAU, -PI * 0.5)
				for enemy_id in p_hits:
					var chilled: SimEnemy = sim.find_enemy(int(enemy_id)) if sim != null else null
					if chilled != null and chilled.alive:
						_add_float(BattleLayout.world_pos(chilled.pos_x, chilled.lane) + Vector2(0.0, -44.0), "Chilled", COLOR_FROST, 19, 0.65, 26.0)
		BattleSim.EVENT_BEAM_FIRED:
			var b_lane: int = int(data["lane"])
			var b_from: float = BattleLayout.world_x(float(int(data["x"]))) + 24.0
			_beams.append({"lane": b_lane, "from_x": b_from, "to_x": BattleLayout.board_rect().end.x - 6.0, "age": 0.0, "life": 0.42})
			var b_origin: Vector2 = Vector2(b_from, BattleLayout.lane_center_y(b_lane) - 8.0)
			_add_ring(b_origin, COLOR_HEAL.lerp(COLOR_GOLD, 0.4), 14.0, 96.0, 6.0, 0.38)
			_spawn_particles(b_origin, Color(1.0, 0.92, 0.62), 12, 90.0, 260.0, 0.45, 60.0, 5.0, 1, PI * 0.7, 0.0)
			_spawn_particles(b_origin, COLOR_PETAL, 6, 40.0, 120.0, 0.5, 80.0, 4.0, 2, TAU, -PI * 0.5)
			_shake = maxf(_shake, 0.22)
		BattleSim.EVENT_FLORA_HEALED:
			var h_pos: Vector2 = BattleLayout.cell_center(int(data["lane"]), int(data["column"])) + Vector2(0.0, -8.0)
			_add_float(h_pos + Vector2(0.0, -40.0), "+%d" % int(data["amount"]), COLOR_HEAL, 26, 0.9, 44.0)
			_add_ring(h_pos + Vector2(0.0, 14.0), COLOR_HEAL, 16.0, 84.0, 4.0, 0.45)
			_droplets.append({"pos": h_pos + Vector2(0.0, -30.0), "age": 0.0, "life": 0.6})
			_spawn_particles(h_pos, COLOR_HEAL, 8, 30.0, 90.0, 0.55, -120.0, 4.0, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_ABILITY_USED:
			var ability: StringName = StringName(str(data.get("ability", &"")))
			if ability == &"dawnlance":
				var d_lane: int = int(data.get("lane", 0))
				_dawnlances.append({"lane": d_lane, "age": 0.0, "life": 0.6})
				_screen_flash = 0.55
				_screen_flash_color = COLOR_DAWN
				_shake = maxf(_shake, 0.35)
				var d_origin: Vector2 = Vector2(BattleLayout.ORIGIN.x - 30.0, BattleLayout.lane_center_y(d_lane))
				_add_float(d_origin + Vector2(170.0, -30.0), "DAWNLANCE!", COLOR_DAWN, 34, 1.0, 26.0)
			else:
				_rain_time = 2.0
				_heal_sparkle = 1.0
				_screen_flash = 0.32
				_screen_flash_color = Color(0.50, 0.78, 1.0)
				var board: Rect2 = BattleLayout.board_rect()
				_add_float(Vector2(board.position.x + board.size.x * 0.5, board.position.y + 60.0), "RAINCALL!", Color(0.72, 0.92, 1.0), 36, 1.1, 22.0)
		BattleSim.EVENT_ENEMY_BURROWED:
			var u_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			var u_col_pos: Vector2 = BattleLayout.cell_center(int(data["lane"]), int(data["column"])) + Vector2(0.0, 30.0)
			_add_float(u_pos + Vector2(0.0, -44.0), "Tunneled!", Color(0.92, 0.80, 0.58), 23, 0.85, 34.0)
			_add_ring(u_pos + Vector2(0.0, 16.0), Color(0.70, 0.56, 0.38), 12.0, 66.0, 5.0, 0.4)
			_add_ring(u_col_pos, Color(0.70, 0.56, 0.38), 10.0, 76.0, 4.0, 0.45)
			_spawn_particles(u_col_pos, Color(0.52, 0.40, 0.28), 14, 60.0, 200.0, 0.55, 420.0, 6.0, 0, PI, -PI * 0.5)
			_spawn_particles(u_pos, Color(0.52, 0.40, 0.28), 10, 50.0, 160.0, 0.5, 380.0, 5.5, 0, PI, -PI * 0.5)
			_shake = maxf(_shake, 0.22)
		BattleSim.EVENT_ENEMY_SPLIT:
			var s_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_add_float(s_pos + Vector2(0.0, -52.0), "It's splitting!", Color(0.80, 1.0, 0.46), 24, 0.95, 34.0)
			_add_ring(s_pos, Color(0.80, 1.0, 0.46), 14.0, 86.0, 5.0, 0.45)
			_spawn_particles(s_pos, Color(0.70, 0.92, 0.40), 12, 40.0, 150.0, 0.6, 260.0, 6.0, 0, TAU, -PI * 0.5)
		BattleSim.EVENT_ENEMY_SPAT:
			var sp_lane: int = int(data["lane"])
			var sp_from: Vector2 = BattleLayout.world_pos(int(data["x"]), sp_lane) + Vector2(-18.0, -44.0)
			var sp_to: Vector2 = BattleLayout.world_pos(int(data["target_x"]), sp_lane) + Vector2(0.0, -14.0)
			_spits.append({"from": sp_from, "to": sp_to, "age": 0.0, "life": 0.3})
			_add_ring(sp_from + Vector2(0.0, 6.0), Color(0.78, 1.0, 0.46), 6.0, 30.0, 3.0, 0.22)
		BattleSim.EVENT_BOSS_TELEGRAPH:
			var t_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_add_float(t_pos + Vector2(-40.0, -96.0), "CHARGE INCOMING!", Color(1.0, 0.52, 0.40), 26, 1.0, 24.0)
			_add_ring(t_pos + Vector2(0.0, 24.0), Color(1.0, 0.46, 0.36), 20.0, 120.0, 6.0, 0.5)
			_spawn_particles(t_pos + Vector2(0.0, 40.0), Color(0.92, 0.74, 0.52), 12, 50.0, 170.0, 0.5, 220.0, 5.5, 0, PI, -PI * 0.5)
			_shake = maxf(_shake, 0.3)
		BattleSim.EVENT_BOSS_CHARGE_STARTED:
			var c_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_add_float(c_pos + Vector2(-40.0, -96.0), "STAMPEDE!", Color(1.0, 0.56, 0.40), 32, 0.9, 26.0)
			_spawn_particles(c_pos + Vector2(0.0, 40.0), Color(0.92, 0.78, 0.58), 18, 80.0, 260.0, 0.55, 260.0, 6.0, 0, PI, -PI * 0.5)
			_shake = maxf(_shake, 0.6)
		BattleSim.EVENT_BOSS_IMPACT:
			var i_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_shake = maxf(_shake, 1.0)
			_screen_flash = maxf(_screen_flash, 0.6)
			_screen_flash_color = Color(1.0, 0.5, 0.36)
			_add_ring(i_pos, Color(1.0, 0.54, 0.40), 20.0, 170.0, 9.0, 0.5)
			_add_ring(i_pos, Color(1.0, 0.84, 0.58), 10.0, 96.0, 5.0, 0.36)
			_spawn_particles(i_pos, Color(0.48, 0.80, 0.56), 18, 80.0, 300.0, 0.7, 420.0, 6.5, 2, TAU, -PI * 0.5)
			_spawn_particles(i_pos, Color(0.90, 0.72, 0.48), 14, 90.0, 320.0, 0.6, 440.0, 6.0, 0, TAU, -PI * 0.5)
			if not bool(data.get("destroyed", false)):
				_add_float(i_pos + Vector2(-30.0, -90.0), "Staggered — strike now!", Color(1.0, 0.88, 0.46), 26, 1.3, 28.0)
		BattleSim.EVENT_BOSS_STAGGERED:
			var st_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_add_ring(st_pos + Vector2(0.0, 10.0), Color(1.0, 0.86, 0.44), 24.0, 130.0, 6.0, 0.55)
			_add_float(st_pos + Vector2(-30.0, -112.0), "WEAK POINT EXPOSED!", Color(1.0, 0.90, 0.50), 25, 1.2, 22.0)
			_spawn_particles(st_pos, Color(1.0, 0.86, 0.46), 12, 40.0, 150.0, 0.6, -40.0, 5.0, 1, TAU, -PI * 0.5)
		BattleSim.EVENT_BOSS_PHASE_CHANGED:
			var ph_pos: Vector2 = BattleLayout.world_pos(int(data["x"]), int(data["lane"]))
			_banner = {
				"text": "The Stag Is Enraged",
				"sub": "Phase 2 — faster charges, and the roots call Skitters to its side",
				"color": COLOR_DANGER,
				"age": 0.0,
				"life": 3.0,
			}
			_screen_flash = 0.75
			_screen_flash_color = COLOR_DANGER
			_shake = maxf(_shake, 0.85)
			_add_ring(ph_pos, COLOR_DANGER, 24.0, 190.0, 9.0, 0.6)
			_spawn_particles(ph_pos, Color(1.0, 0.56, 0.40), 22, 90.0, 320.0, 0.75, 300.0, 6.5, 1, TAU, -PI * 0.5)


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

## Floating numbers ("-20", "+25 Lumen", "WEAK POINT!") are enlarged, brightened,
## staggered so simultaneous hits do not stack, and rendered in their own
## top-most pass (see _draw_floats) so they stay readable over bright sprites,
## the Dusk tint, rain and screen flashes.
func _add_float(pos: Vector2, text: String, color: Color, font_size: int = 22, life: float = 0.85, rise: float = 38.0) -> void:
	var slot: int = _float_seq
	_float_seq += 1
	var stagger := Vector2(float(slot % 3) * 30.0 - 30.0, float((slot / 3) % 3) * -20.0)
	_floats.append({
		"pos": pos + stagger,
		"text": text,
		"color": color.lightened(0.16),
		"age": 0.0,
		"life": maxf(life, 0.8) * 1.2,
		"size": int(round(float(font_size) * 1.22)),
		"rise": rise * 1.1 + 8.0,
	})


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
	_world_offset = Vector2.ZERO
	if _shake > 0.001:
		_world_offset = Vector2(sin(anim_time * 71.0) * 11.0, cos(anim_time * 57.0) * 8.0) * _shake * _shake
	if _world_offset != Vector2.ZERO:
		draw_set_transform(_world_offset, 0.0, Vector2.ONE)
	_draw_backdrop(view_size, sim)
	_draw_board(sim)
	_draw_wardstones(sim)
	_draw_targeting_lanes(sim)
	_draw_ghost_pre(sim)
	_draw_boss_warnings(sim)
	_draw_flora(sim)
	_draw_enemies(sim)
	_draw_spits()
	_draw_projectiles(sim)
	_draw_sweeps()
	_draw_beams()
	_draw_dawnlances()
	_draw_effects()
	_draw_tool_marker(sim)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_dusk_overlay(view_size)
	_draw_rain(view_size)
	_draw_screen_flash(view_size)
	# Lumen stars draw above every plant, enemy and tint: while one is still
	# falling it must never be hidden behind a plant, and at rest it sits in its
	# ground nook — and the Dusk/Deep Night wash never dims it.
	_draw_lumen_drops(sim)
	_draw_banner()
	_draw_floats()


## Draws a 256px sprite centred at `center`, offset by the current camera shake.
func _draw_tex(tex: Texture2D, center: Vector2, size: float, modulate: Color, rotation: float = 0.0) -> void:
	draw_set_transform(center + _world_offset, rotation, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size * 0.5, -size * 0.5, size, size), false, modulate)
	draw_set_transform(_world_offset, 0.0, Vector2.ONE)


func _draw_backdrop(view_size: Vector2, sim: BattleSim) -> void:
	var sky_top: Color = _theme["sky_top"] as Color
	var sky_bottom: Color = _theme["sky_bottom"] as Color
	# Soft vertical sky gradient (top = deeper sky, horizon = pale and warm).
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(view_size.x, 0.0), Vector2(view_size.x, view_size.y), Vector2(0.0, view_size.y)]),
		PackedColorArray([sky_top, sky_top, sky_bottom, sky_bottom])
	)

	# Sun or moon: a luminous disc with a soft halo, low in the sky.
	var sun: Color = _theme["sun"] as Color
	var sun_pos: Vector2 = Vector2(view_size.x * float(_theme["sun_x"]), 92.0)
	for i in 4:
		draw_circle(sun_pos, 230.0 - float(i) * 48.0, Color(sun.r, sun.g, sun.b, 0.045 + float(i) * 0.035))
	draw_circle(sun_pos, 46.0, Color(sun.r, sun.g, sun.b, 0.96))
	draw_circle(sun_pos + Vector2(-12.0, -12.0), 20.0, Color(1.0, 1.0, 0.92, 0.55))

	# Slow storybook clouds drifting across the sky strip.
	for i in 5:
		var cx: float = fposmod(float(i) * 431.0 + anim_time * (6.0 + float(i) * 1.6), view_size.x + 360.0) - 180.0
		var cy: float = 38.0 + float((i * 37) % 74)
		var cw: float = 56.0 + float((i * 29) % 34)
		for k in 3:
			var off: Vector2 = Vector2(float(k - 1) * cw * 0.58, 6.0 if k != 1 else -5.0)
			draw_circle(Vector2(cx, cy) + off, cw * (0.56 if k != 1 else 0.74), Color(1.0, 1.0, 1.0, 0.44))

	var board: Rect2 = BattleLayout.board_rect()
	var frame_margin: float = 22.0

	# Right side: the mist road beyond the last column (the Gloam's side).
	var road_x: float = board.end.x + frame_margin
	var road: Color = _theme["road"] as Color
	var mist: Color = _theme["mist"] as Color
	draw_rect(Rect2(road_x, 0.0, maxf(view_size.x - road_x, 0.0), view_size.y), road)
	draw_rect(Rect2(road_x, 0.0, 6.0, view_size.y), Color(mist.r, mist.g, mist.b, 0.35))
	for lane in SimConstants.GRID_LANES:
		var drift: float = sin(anim_time * 0.55 + float(lane) * 1.3) * 16.0
		var mist_center: Vector2 = Vector2(road_x + 46.0 + drift, BattleLayout.lane_center_y(lane) + 12.0)
		draw_colored_polygon(PlaceholderArt.ellipse_points(mist_center, 54.0, 34.0, 16), Color(mist.r, mist.g, mist.b, 0.30))
		draw_colored_polygon(PlaceholderArt.ellipse_points(mist_center + Vector2(0.0, -20.0), 38.0, 20.0, 14), Color(mist.r, mist.g, mist.b, 0.20))

	# Left side: a sunlit sandstone terrace that leads to the Wardstones.
	var sand: Color = Color(0.90, 0.83, 0.70).lerp(sky_bottom, 0.22)
	var terrace: Rect2 = Rect2(0.0, board.position.y - frame_margin, BattleLayout.ORIGIN.x - 96.0, board.size.y + frame_margin * 2.0)
	draw_rect(terrace, sand.darkened(0.10))
	for lane in SimConstants.GRID_LANES:
		var lane_top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		var lane_center: float = BattleLayout.lane_center_y(lane)
		var band: Rect2 = Rect2(12.0, lane_top + 9.0, terrace.size.x - 24.0, BattleLayout.TILE_H - 18.0)
		draw_rect(band, sand.lightened(0.06) if lane % 2 == 0 else sand)
		draw_rect(band, Color(1.0, 1.0, 0.94, 0.55), false, 2.0)
		# Flagstone seams.
		for seam in 3:
			var seam_x: float = band.position.x + band.size.x * float(seam + 1) / 4.0
			draw_line(Vector2(seam_x, band.position.y + 6.0), Vector2(seam_x, band.end.y - 6.0), Color(sand.r * 0.60, sand.g * 0.56, sand.b * 0.50, 0.55), 2.0, true)
		# A small garden lamp at the terrace edge.
		var lamp: Vector2 = Vector2(46.0, lane_center)
		PlaceholderArt.draw_glow(self, lamp, 48.0, Color(1.0, 0.82, 0.42), 0.60 + 0.10 * sin(anim_time * 2.0 + float(lane)))
		draw_rect(Rect2(lamp.x - 3.5, lamp.y - 4.0, 7.0, 24.0), Color(0.46, 0.34, 0.26, 1.0))
		draw_circle(lamp, 10.0, Color(0.48, 0.34, 0.24, 1.0))
		draw_circle(lamp, 8.0, Color(1.0, 0.86, 0.46, 1.0))
		draw_circle(lamp + Vector2(-2.5, -2.5), 3.6, Color(1.0, 0.98, 0.88, 0.95))

	# Wardstone alcove strip between terrace and board (pale flagstone).
	var alcove_x: float = BattleLayout.ORIGIN.x - 98.0
	var alcove_w: float = 80.0
	var alcove: Rect2 = Rect2(alcove_x, board.position.y - frame_margin, alcove_w, board.size.y + frame_margin * 2.0)
	draw_rect(alcove, sand.darkened(0.16))
	draw_line(Vector2(alcove.position.x, alcove.position.y), Vector2(alcove.position.x, alcove.end.y), Color(1.0, 1.0, 0.94, 0.45), 2.0, true)
	draw_line(Vector2(alcove.end.x, alcove.position.y), Vector2(alcove.end.x, alcove.end.y), Color(1.0, 1.0, 0.94, 0.45), 2.0, true)

	# Left threshold energy lines per lane (teal while armed, dull red when spent).
	for lane in SimConstants.GRID_LANES:
		var stone: SimWardstone = sim.get_wardstone(lane)
		var armed: bool = stone == null or stone.armed
		var lane_top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H + 10.0
		var lane_bottom: float = lane_top + BattleLayout.TILE_H - 20.0
		if armed:
			var pulse: float = 0.55 + 0.25 * sin(anim_time * 2.4 + float(lane) * 0.9)
			draw_line(Vector2(BattleLayout.ORIGIN.x - 3.0, lane_top), Vector2(BattleLayout.ORIGIN.x - 3.0, lane_bottom), Color(0.20, 0.80, 0.66, 0.35 + 0.30 * pulse), 5.0, true)
		else:
			draw_line(Vector2(BattleLayout.ORIGIN.x - 3.0, lane_top), Vector2(BattleLayout.ORIGIN.x - 3.0, lane_bottom), Color(0.80, 0.36, 0.34, 0.40), 4.0, true)

	# Drifting pollen motes / fireflies over the terrace and road margins.
	var t: float = anim_time
	for i in 18:
		var bx: float = 24.0 + float((i * 97) % 330)
		var by: float = BattleLayout.ORIGIN.y - 10.0 + float((i * 53) % 670)
		var dot: Vector2 = Vector2(
			bx + sin(t * (0.35 + float(i % 5) * 0.07) + float(i) * 1.7) * 22.0,
			by + cos(t * (0.28 + float(i % 4) * 0.06) + float(i) * 0.9) * 18.0
		)
		var twinkle: float = 0.45 + 0.35 * sin(t * 2.1 + float(i) * 2.3)
		draw_circle(dot, 4.2, Color(1.0, 0.94, 0.66, twinkle * 0.45))
		draw_circle(dot, 2.0, Color(1.0, 0.99, 0.90, twinkle * 0.95))


func _draw_board(sim: BattleSim) -> void:
	var board: Rect2 = BattleLayout.board_rect()
	draw_style_box(_frame_style, board.grow(22.0))

	for lane in SimConstants.GRID_LANES:
		for column in SimConstants.GRID_COLUMNS:
			var terrain: int = sim.grid.get_terrain(lane, column)
			var pair: Array = _tile_styles.get(terrain, _tile_styles[SimGrid.Terrain.LOAM])
			var style: StyleBoxFlat = pair[(lane + column) % 2]
			var rect: Rect2 = BattleLayout.cell_rect(lane, column).grow(-3.0)
			draw_style_box(style, rect)
			_draw_tile_detail(terrain, rect, lane, column)


## Small deterministic detail pass so each terrain type reads at a glance.
func _draw_tile_detail(terrain: int, rect: Rect2, lane: int, column: int) -> void:
	var h: int = (lane * 73856093) ^ (column * 19349663) ^ 0x5BD1E995
	var fx: float = float(abs(h >> 4) % 1000) / 1000.0
	var fy: float = float(abs(h >> 11) % 1000) / 1000.0
	match terrain:
		SimGrid.Terrain.LOAM:
			# Soil speckles and a couple of tiny sprouts.
			for i in 3:
				var sx: float = rect.position.x + 16.0 + fposmod(fx * 997.0 + float(i) * 271.0, rect.size.x - 32.0)
				var sy: float = rect.position.y + 16.0 + fposmod(fy * 613.0 + float(i) * 173.0, rect.size.y - 32.0)
				draw_circle(Vector2(sx, sy), 2.4, Color(0.24, 0.44, 0.24, 0.55))
			var sprout: Vector2 = Vector2(rect.position.x + 20.0 + fx * (rect.size.x - 40.0), rect.end.y - 14.0)
			draw_line(sprout, sprout + Vector2(-4.0, -8.0), Color(0.20, 0.50, 0.28, 0.70), 2.2, true)
			draw_line(sprout, sprout + Vector2(4.0, -9.0), Color(0.20, 0.50, 0.28, 0.70), 2.2, true)
			draw_circle(sprout + Vector2(0.0, -1.0), 2.4, Color(0.86, 0.92, 0.42, 0.85))
		SimGrid.Terrain.STONE:
			# Cracked flagstone: a zigzag crack plus a pebble.
			var c0: Vector2 = Vector2(rect.position.x + 18.0 + fx * 30.0, rect.position.y + 16.0 + fy * 18.0)
			draw_polyline(PackedVector2Array([
				c0, c0 + Vector2(16.0, 10.0), c0 + Vector2(26.0, 7.0), c0 + Vector2(40.0, 22.0),
			]), Color(0.42, 0.38, 0.34, 0.60), 2.2, true)
			draw_circle(Vector2(rect.end.x - 22.0 - fx * 14.0, rect.position.y + 22.0 + fy * 10.0), 4.5, Color(0.62, 0.58, 0.52, 0.85))
			draw_circle(Vector2(rect.end.x - 23.5 - fx * 14.0, rect.position.y + 20.5 + fy * 10.0), 1.6, Color(1.0, 0.98, 0.92, 0.75))
			draw_arc(Vector2(rect.position.x + 26.0, rect.end.y - 26.0), 7.0, PI * 1.05, PI * 1.6, 8, Color(1.0, 0.98, 0.92, 0.60), 2.0, true)
		SimGrid.Terrain.POND:
			# Lily pad (with a pink blossom), drifting white ripples and a sun glint.
			var pond_deep: Color = _theme.get("pond_b", Color(0.34, 0.72, 0.91)) as Color
			var pad: Vector2 = Vector2(rect.position.x + 30.0 + fx * 18.0, rect.position.y + 32.0 + fy * 16.0)
			draw_circle(pad + Vector2(1.5, 3.0), 11.5, Color(0.10, 0.30, 0.42, 0.25))
			draw_circle(pad, 11.0, Color(0.34, 0.74, 0.46, 0.98))
			draw_colored_polygon(PackedVector2Array([
				pad, pad + Vector2(10.5, -3.5), pad + Vector2(11.0, 3.5),
			]), pond_deep)
			draw_circle(pad + Vector2(-3.0, -3.0), 2.6, Color(1.0, 0.82, 0.92, 0.95))
			draw_circle(pad + Vector2(2.5, 2.0), 1.6, Color(1.0, 0.96, 0.78, 0.95))
			for i in 3:
				var phase: float = anim_time * 1.4 + float(i) * 2.1 + float(lane) * 0.7 + float(column) * 1.3
				var amp: float = sin(phase) * 7.0
				var wy: float = rect.position.y + rect.size.y * (0.30 + 0.22 * float(i))
				var wx0: float = rect.position.x + 44.0 + fposmod(fx * 80.0 + float(i) * 23.0, 34.0) + amp * 0.3
				var wl: float = 22.0 + 6.0 * sin(phase * 0.7)
				draw_line(Vector2(wx0, wy), Vector2(wx0 + wl, wy), Color(1.0, 1.0, 1.0, 0.42 + 0.20 * sin(phase)), 2.4, true)
				draw_arc(Vector2(wx0 + wl * 0.5, wy), wl * 0.62, PI * 0.08, PI * 0.92, 8, Color(1.0, 1.0, 1.0, 0.22), 1.8, true)
			draw_line(rect.position + Vector2(16.0, 12.0), rect.position + Vector2(34.0, 12.0), Color(1.0, 1.0, 1.0, 0.60), 2.2, true)
		SimGrid.Terrain.SHADE:
			# Hanging Gloam wisps and slow glowing spores.
			for i in 3:
				var wx: float = rect.position.x + 24.0 + (rect.size.x - 48.0) * (float(i) + fx) / 3.0
				var sway: float = sin(anim_time * 1.1 + float(i) * 1.7 + float(column)) * 6.0
				draw_polyline(PackedVector2Array([
					Vector2(wx, rect.position.y + 2.0),
					Vector2(wx + sway * 0.5, rect.position.y + 16.0),
					Vector2(wx + sway, rect.position.y + 30.0 + fy * 8.0),
				]), Color(1.0, 0.94, 1.0, 0.55), 3.2, true)
				draw_circle(Vector2(wx + sway, rect.position.y + 34.0 + fy * 8.0), 2.8, Color(1.0, 0.96, 0.82, 0.65 + 0.30 * sin(anim_time * 2.0 + float(i))))
			draw_arc(rect.get_center() + Vector2(0.0, 10.0), rect.size.x * 0.36, PI * 0.1, PI * 0.9, 12, Color(0.30, 0.20, 0.52, 0.30), 6.0, true)
		SimGrid.Terrain.HIGH_GROUND:
			# Raised sunlit ridge: bright lip on top, warm shadow at the foot.
			draw_colored_polygon(PlaceholderArt.ellipse_points(Vector2(rect.get_center().x, rect.position.y + 24.0), rect.size.x * 0.42, 14.0, 18), Color(1.0, 0.98, 0.70, 0.28))
			draw_line(rect.position + Vector2(10.0, 8.0), Vector2(rect.end.x - 10.0, rect.position.y + 8.0), Color(1.0, 0.98, 0.74, 0.70), 3.0, true)
			draw_polyline(PackedVector2Array([
				rect.position + Vector2(8.0, rect.size.y - 10.0),
				rect.position + Vector2(rect.size.x * 0.3, rect.size.y - 16.0),
				rect.position + Vector2(rect.size.x * 0.62, rect.size.y - 8.0),
				rect.position + Vector2(rect.size.x - 8.0, rect.size.y - 14.0),
			]), Color(0.30, 0.36, 0.16, 0.55), 3.0, true)
			for i in 3:
				var gx: float = rect.position.x + 16.0 + (rect.size.x - 32.0) * (float(i) + fx) / 3.0
				var gy: float = rect.position.y + 14.0 + fy * 6.0
				draw_line(Vector2(gx, gy), Vector2(gx - 4.0, gy - 9.0), Color(0.40, 0.62, 0.24, 0.75), 2.2, true)
				draw_line(Vector2(gx, gy), Vector2(gx + 4.0, gy - 10.0), Color(0.40, 0.62, 0.24, 0.75), 2.2, true)
				draw_circle(Vector2(gx, gy), 2.0, Color(1.0, 0.92, 0.50, 0.90))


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
			var ghost_tex: Texture2D = ArtLibrary.flora_texture(kind)
			var ghost_anchor: Vector2 = BattleLayout.cell_center(cell.x, cell.y) + Vector2(0.0, 6.0)
			if ghost_tex != null:
				var ghost_size: float = ArtLibrary.flora_height(kind)
				var ghost_center: Vector2 = Vector2(ghost_anchor.x, ghost_anchor.y + 50.0 - ArtLibrary.FOOT_RATIO * ghost_size)
				_draw_tex(ghost_tex, ghost_center, ghost_size, Color(1.0, 1.0, 1.0, 0.60))
			else:
				PlaceholderArt.draw_flora(self, kind, ghost_anchor, 52.0, accent, anim_time, 0.55)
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
	# Called after the view-space overlays (with the transform reset), so the
	# world offset is set here and reset to identity on the way out.
	draw_set_transform(_world_offset, 0.0, Vector2.ONE)
	for drop in sim.lumen_drops:
		var from_sky: bool = BattleLayout.drop_falls_from_top(drop)
		var rest: Vector2 = BattleLayout.drop_rest_pos(drop.lane, drop.pos_x)
		var intro_t: float = BattleLayout.drop_fall_progress(drop.spawn_tick, sim.current_tick, from_sky)
		var pos: Vector2 = BattleLayout.drop_visual_pos(drop.lane, drop.pos_x, drop.spawn_tick, sim.current_tick, from_sky)
		var landed_ticks: int = sim.current_tick - (drop.spawn_tick + BattleLayout.DROP_FALL_TICKS)
		var ttl: int = maxi(drop.expires_tick - drop.spawn_tick, 1)
		var fraction: float = clampf(float(drop.expires_tick - sim.current_tick) / float(ttl), 0.0, 1.0)
		var alpha: float = 1.0
		if fraction < 0.25:
			alpha = 0.55 + 0.45 * absf(sin(anim_time * 9.0))
		var hovered: bool = controller.hovered_drop_id == drop.id and not controller.paused and not sim.is_finished()

		if not from_sky and intro_t < 1.0:
			# Lanternbud star: it buds out beside the plant and fades in at its nook —
			# no fall from the top and no shadow, just a soft grow-in with a sparkle ring.
			var ease_out: float = 1.0 - pow(1.0 - intro_t, 3.0)
			var appear_alpha: float = ease_out * alpha
			var pop: float = 0.30 + 0.70 * ease_out + 0.12 * sin(intro_t * PI)
			draw_arc(rest, 14.0 + 22.0 * ease_out, 0.0, TAU, 28, Color(1.0, 0.94, 0.62, (1.0 - intro_t) * 0.85), 3.0, true)
			for i in 6:
				var ang: float = TAU * float(i) / 6.0 + 0.4
				var dist: float = 12.0 + 24.0 * ease_out
				draw_circle(rest + Vector2(cos(ang), sin(ang) * 0.7) * dist, 3.4 * (1.0 - intro_t), Color(1.0, 0.96, 0.74, (1.0 - intro_t) * 0.95 * alpha))
			draw_set_transform(rest + Vector2(0.0, -8.0 * (1.0 - ease_out)) + _world_offset, 0.0, Vector2(pop, pop))
			PlaceholderArt.draw_lumen_mote(self, Vector2.ZERO, 19.0, anim_time, hovered, appear_alpha)
			draw_set_transform(_world_offset, 0.0, Vector2.ONE)
			continue

		# Ground shadow grows and darkens as a sky star falls toward its nook.
		if from_sky and intro_t > 0.15:
			var shadow_t: float = clampf((intro_t - 0.15) / 0.85, 0.0, 1.0)
			draw_colored_polygon(PlaceholderArt.ellipse_points(rest + Vector2(0.0, 24.0), 11.0 + 12.0 * shadow_t, 3.5 + 3.5 * shadow_t, 16), Color(0.10, 0.05, 0.16, 0.32 * shadow_t * alpha))

		if from_sky and intro_t < 1.0:
			# Sky star still falling from the top: a tapered light trail streaming above it.
			var trail_len: float = 34.0 + 58.0 * intro_t
			var tail: Vector2 = pos - Vector2(0.0, trail_len)
			draw_line(tail, pos, Color(1.0, 0.86, 0.46, 0.28 * alpha), 10.0, true)
			draw_line(pos.lerp(tail, 0.35), pos, Color(1.0, 0.95, 0.72, 0.55 * alpha), 5.0, true)
			for i in 3:
				var k: float = float(i + 1) / 3.0
				var spark: Vector2 = pos.lerp(tail, k) + Vector2(sin(anim_time * 11.0 + float(i) * 2.4 + float(drop.id)) * 7.0, 0.0)
				draw_circle(spark, 3.2 - 1.6 * k, Color(1.0, 0.94, 0.64, (0.85 - 0.55 * k) * alpha))
			PlaceholderArt.draw_lumen_mote(self, pos, 20.5, anim_time, hovered, alpha)
			continue

		# At rest: sky stars settle with a bounce and a landing burst ring; Lanternbud
		# stars are already fully grown-in and just bob gently.
		var settle: float = 1.0 if not from_sky else clampf(float(landed_ticks) / 12.0, 0.0, 1.0)
		var squash_y: float = 1.0 - (0.22 * sin(settle * PI) if from_sky else 0.0)
		var bob: float = sin(anim_time * 2.2 + float(drop.id) * 1.1) * 3.0 * settle
		var draw_pos: Vector2 = rest + Vector2(0.0, bob)
		if from_sky and landed_ticks >= 0 and landed_ticks < 14:
			var land_t: float = float(landed_ticks) / 14.0
			draw_arc(rest + Vector2(0.0, 6.0), 20.0 + 22.0 * land_t, 0.0, TAU, 28, Color(1.0, 0.92, 0.62, (1.0 - land_t) * 0.85), 3.5 * (1.0 - land_t * 0.5), true)
			for i in 6:
				var ang: float = TAU * float(i) / 6.0 + 0.4
				var dist: float = 18.0 + 26.0 * land_t
				draw_circle(rest + Vector2(cos(ang), sin(ang) * 0.6) * dist, 3.0 * (1.0 - land_t), Color(1.0, 0.96, 0.74, (1.0 - land_t) * alpha))
		# Squash is a tiny vertical scale on the star body.
		draw_set_transform(draw_pos + _world_offset, 0.0, Vector2(1.0 + (1.0 - squash_y) * 0.5, squash_y))
		PlaceholderArt.draw_lumen_mote(self, Vector2.ZERO, 21.5 if hovered else 19.0, anim_time, hovered, alpha)
		draw_set_transform(_world_offset, 0.0, Vector2.ONE)
		# TTL ring: dark backing arc + bright gold arc, large enough to read at a glance.
		var ring_r: float = 34.0 if hovered else 31.0
		draw_arc(draw_pos, ring_r, 0.0, TAU, 40, Color(0.14, 0.08, 0.22, 0.45 * alpha), 6.5, true)
		draw_arc(draw_pos, ring_r, -PI * 0.5, -PI * 0.5 + TAU * fraction, 40, Color(1.0, 0.88, 0.46, 0.95 * alpha), 4.5, true)
		if hovered:
			draw_arc(draw_pos, 43.0 + sin(anim_time * 5.0) * 1.5, 0.0, TAU, 44, Color(1.0, 0.97, 0.78, 0.95), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flora(sim: BattleSim) -> void:
	for plant in sim.flora:
		if not plant.alive:
			continue
		var def: FloraDef = sim.get_flora_def(plant.kind)
		var color: Color = def.placeholder_color if def != null else COLOR_TEAL
		var anchor: Vector2 = BattleLayout.cell_center(plant.lane, plant.column) + Vector2(0.0, 6.0)
		var scale: float = 1.0
		var pop_age: float = float(_flora_pop.get(plant.id, 99.0))
		if pop_age < 0.32:
			var pop_t: float = clampf(pop_age / 0.32, 0.0, 1.0)
			var ease_t: float = 1.0 - pow(1.0 - pop_t, 3.0)
			scale = 0.45 + 0.55 * ease_t + 0.10 * sin(pop_t * PI)
		var flash: float = float(_flashes.get("f%d" % plant.id, 0.0))
		var flash_f: float = clampf(flash / 0.18, 0.0, 1.0)
		var shake := Vector2.ZERO
		if flash > 0.0:
			shake.x = sin(anim_time * 70.0 + float(plant.id)) * 4.5 * flash_f
			shake.y = cos(anim_time * 55.0 + float(plant.id)) * 1.5 * flash_f
		var behavior: StringName = def.behavior if def != null else &""

		# Ground-level tells drawn under the sprite.
		if behavior == &"hazard":
			# Caltrop Creeper: armed ring hugging the cell.
			var armed_pulse: float = 0.5 + 0.5 * sin(anim_time * 3.2 + float(plant.id))
			draw_arc(anchor + Vector2(0.0, 24.0), 48.0, 0.0, TAU, 28, Color(0.80, 1.0, 0.42, 0.14 + 0.16 * armed_pulse), 2.5, true)
		elif behavior == &"pulser":
			var frost_pulse: float = 0.5 + 0.5 * sin(anim_time * 2.2 + float(plant.id))
			PlaceholderArt.draw_glow(self, anchor + Vector2(0.0, -6.0), 74.0, COLOR_FROST, 0.20 + 0.14 * frost_pulse)
		elif behavior == &"beam":
			# Heartroot: show charge progress, or a ready halo when fully charged.
			var charge_frac: float = sim.get_flora_charge_fraction(plant)
			var charge_center: Vector2 = anchor + Vector2(0.0, -2.0)
			if charge_frac > 0.0:
				draw_arc(charge_center, 52.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - charge_frac), 32, Color(1.0, 0.86, 0.52, 0.75), 4.0, true)
				draw_arc(charge_center, 52.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.52, 0.18), 2.0, true)
				PlaceholderArt.draw_glow(self, charge_center, 46.0 + 26.0 * (1.0 - charge_frac), COLOR_PETAL, 0.4 + 0.4 * (1.0 - charge_frac))
			else:
				var ready_pulse: float = 0.5 + 0.5 * sin(anim_time * 5.0 + float(plant.id))
				draw_arc(charge_center, 50.0 + ready_pulse * 4.0, 0.0, TAU, 32, Color(1.0, 0.88, 0.56, 0.30 + 0.35 * ready_pulse), 3.0, true)
				PlaceholderArt.draw_glow(self, charge_center, 58.0, COLOR_GOLD, 0.25 + 0.2 * ready_pulse)
		elif behavior == &"producer":
			var glow_pulse: float = 0.5 + 0.5 * sin(anim_time * 2.6 + float(plant.id))
			PlaceholderArt.draw_glow(self, anchor + Vector2(0.0, -8.0), 62.0, COLOR_GOLD, 0.22 + 0.12 * glow_pulse)
		elif behavior == &"shooter":
			PlaceholderArt.draw_glow(self, anchor + Vector2(0.0, -8.0), 52.0, COLOR_TEAL, 0.10)
		elif behavior == &"twin_shooter":
			PlaceholderArt.draw_glow(self, anchor + Vector2(0.0, -8.0), 58.0, COLOR_PETAL, 0.14)

		var tex: Texture2D = ArtLibrary.flora_texture(plant.kind)
		# Small breathing sway per plant, frozen while paused because anim_time only advances on frames.
		var sway: float = sin(anim_time * 1.5 + float(plant.id) * 0.9) * 0.028
		if tex != null:
			var size: float = ArtLibrary.flora_height(plant.kind) * scale
			var foot_y: float = anchor.y + 52.0
			var center: Vector2 = Vector2(anchor.x + shake.x, foot_y - ArtLibrary.FOOT_RATIO * size)
			var mod: Color = Color(1.0, 1.0, 1.0, 1.0)
			if flash > 0.0:
				mod = Color(1.0 + flash_f * 1.8, 1.0 + flash_f * 1.4, 1.0 + flash_f * 1.1, 1.0)
			if _heal_sparkle > 0.0:
				var hs: float = clampf(_heal_sparkle, 0.0, 1.0)
				mod = Color(mod.r + 0.25 * hs, mod.g + 0.6 * hs, mod.b + 0.3 * hs, 1.0)
			if behavior == &"hazard":
				var reload_fade: float = 1.0 - 0.25 * clampf(float(plant.attack_cooldown) / 30.0, 0.0, 1.0)
				mod = Color(mod.r * 0.92, mod.g * 1.02, mod.b * 0.90, reload_fade)
			elif behavior == &"shooter" or behavior == &"twin_shooter":
				# Tiny recoil dip right after firing.
				if plant.attack_cooldown > 0 and def != null and plant.attack_cooldown > def.attack_interval_ticks - 5:
					center.x -= 3.0
			_draw_tex(tex, center + Vector2(0.0, shake.y), size, mod, sway)
		else:
			PlaceholderArt.draw_flora(self, plant.kind, anchor + shake, 52.0 * scale, color, anim_time + float(plant.id) * 0.73, 1.0)

		if flash > 0.0:
			var ring_t: float = 1.0 - flash_f
			draw_arc(anchor, 34.0 + 20.0 * ring_t, 0.0, TAU, 24, Color(1.0, 0.72, 0.5, 0.7 * (1.0 - ring_t)), 3.0, true)
		if behavior == &"producer" and plant.produce_timer > 0 and plant.produce_timer <= 30:
			var pulse: float = 0.5 + 0.5 * sin(anim_time * 8.0)
			draw_arc(anchor + Vector2(0.0, -4.0), 44.0, 0.0, TAU, 30, Color(1.0, 0.85, 0.5, 0.25 + 0.40 * pulse), 2.5, true)
		if _heal_sparkle > 0.0:
			var hs2: float = clampf(_heal_sparkle, 0.0, 1.0)
			draw_arc(anchor + Vector2(0.0, 6.0), 50.0 + (1.0 - hs2) * 22.0, 0.0, TAU, 28, Color(0.62, 1.0, 0.74, 0.55 * hs2), 3.0, true)
		if plant.hp < plant.max_hp:
			_draw_health_bar(anchor + Vector2(0.0, 56.0), 46.0, float(plant.hp) / float(maxi(plant.max_hp, 1)), Color(0.50, 0.92, 0.68))


func _draw_enemies(sim: BattleSim) -> void:
	for enemy in sim.enemies:
		if not enemy.alive:
			continue
		var def: EnemyDef = sim.get_enemy_def(enemy.kind)
		var color: Color = def.placeholder_color if def != null else Color(0.13, 0.11, 0.20)
		var is_boss: bool = enemy.behavior == &"charger"
		var lane_center: float = BattleLayout.lane_center_y(enemy.lane)
		var base: Vector2 = BattleLayout.world_pos(enemy.pos_x, enemy.lane) + Vector2(0.0, 8.0)
		var hover: float = 0.0
		if enemy.flying:
			hover = 40.0 + sin(anim_time * 3.1 + float(enemy.id) * 1.4) * 6.0
		var radius: float = 46.0
		match enemy.kind:
			&"skitter":
				radius = 36.0
			&"barkback":
				radius = 56.0
			&"gloam_moth":
				radius = 50.0
			&"burrower":
				radius = 50.0
			&"bloater":
				radius = 50.0
			&"rootbound_stag":
				radius = 86.0
		var scale: float = 1.0
		var alpha: float = 1.0
		var spawn_age: float = float(_enemy_spawn.get(enemy.id, 99.0))
		if spawn_age < 0.35:
			var spawn_t: float = clampf(spawn_age / 0.35, 0.0, 1.0)
			scale = 0.72 + 0.28 * spawn_t
			alpha = 0.35 + 0.65 * spawn_t
		var lunge: float = 0.0
		if enemy.attack_cooldown > 0 and enemy.attack_interval_ticks > 0 and enemy.attack_cooldown > enemy.attack_interval_ticks - 7:
			lunge = clampf(1.0 - float(enemy.attack_interval_ticks - enemy.attack_cooldown) / 7.0, 0.0, 1.0)
		var phase: float = float(sim.current_tick) * 0.16 + float(enemy.id) * 1.9
		var bob: float = sin(phase) * 2.0
		var extra := Vector2.ZERO
		var rot: float = 0.0
		var flash: float = float(_flashes.get("e%d" % enemy.id, 0.0))
		var flash_f: float = clampf(flash / 0.16, 0.0, 1.0)
		var tint := Color(1.0, 1.0, 1.0, alpha)
		if enemy.chill_ticks_left > 0:
			tint = Color(tint.r * 0.66, tint.g * 0.90, tint.b * 1.26, alpha)
		if flash > 0.0:
			tint = Color(tint.r + flash_f * 1.5, tint.g + flash_f * 1.3, tint.b + flash_f * 1.0, alpha)
		if is_boss:
			if enemy.boss_phase == 2:
				tint = Color(tint.r * 1.06, tint.g * 0.90, tint.b * 0.92, alpha)
			match enemy.boss_state:
				SimEnemy.BOSS_TELEGRAPH:
					extra.x = sin(anim_time * 48.0) * 3.0
					rot = sin(anim_time * 8.0) * 0.03
					bob = 0.0
				SimEnemy.BOSS_CHARGE:
					rot = -0.045
					bob = sin(anim_time * 30.0) * 3.0
				SimEnemy.BOSS_STAGGERED:
					rot = 0.16 + sin(anim_time * 5.0) * 0.03
					bob = 0.0
					extra.y = 10.0
					var weak_pulse: float = 0.6 + 0.4 * sin(anim_time * 10.0)
					tint = Color(tint.r + 0.22 * weak_pulse, tint.g + 0.18 * weak_pulse, tint.b + 0.02 * weak_pulse, alpha)

		var draw_base: Vector2 = base + Vector2(0.0, bob + extra.y - hover) + Vector2(extra.x, 0.0)
		# Biters lunge toward the flora; a spitter recoils (rears back) instead.
		var is_spitter: bool = enemy.behavior == &"spitter"
		var lunge_px: float = lunge * 9.0 if is_spitter else -lunge * 12.0
		var lunge_shadow_px: float = lunge * 8.0 if is_spitter else -lunge * 10.0
		var tex: Texture2D = ArtLibrary.enemy_texture(enemy.kind)
		var placed_center: Vector2 = draw_base + Vector2(0.0, -8.0)
		var placed_radius: float = radius * scale
		if tex != null:
			var size: float = ArtLibrary.enemy_height(enemy.kind) * scale
			var foot_y: float = base.y + 44.0 + (bob + extra.y) + (-hover if not enemy.flying else -hover)
			# Ground shadow stays on the lane floor even when a moth hovers.
			PlaceholderArt.draw_shadow(self, Vector2(base.x + extra.x, base.y + 46.0) + Vector2(lunge_shadow_px, 0.0), radius * 0.74 * scale, radius * 0.20 * scale, (0.18 if enemy.flying else 0.32) * alpha)
			var center: Vector2 = Vector2(draw_base.x + lunge_px, foot_y - ArtLibrary.FOOT_RATIO * size)
			_draw_tex(tex, center, size, tint, rot)
			placed_center = center
			placed_radius = size * 0.42
		else:
			PlaceholderArt.draw_enemy(self, enemy.kind, draw_base + Vector2(lunge_px * 0.67, 0.0), radius * scale, color, phase, alpha, lunge)
			placed_center = draw_base + Vector2(lunge_px * 0.67, -radius * 0.3)

		# Charge speed streaks trailing a charging stag.
		if is_boss and enemy.boss_state == SimEnemy.BOSS_CHARGE:
			for k in 5:
				var sy: float = lane_center - 44.0 + float(k) * 20.0
				var sx: float = placed_center.x + 40.0 + float((k * 37) % 60)
				var sl: float = 46.0 + float((k * 23) % 40)
				draw_line(Vector2(sx, sy), Vector2(sx + sl, sy), Color(1.0, 0.62, 0.42, 0.35 + 0.20 * sin(anim_time * 30.0 + float(k))), 3.5, true)
		if flash > 0.0:
			var flash_t: float = 1.0 - flash_f
			draw_arc(placed_center, placed_radius * 0.62 + 22.0 * flash_t, 0.0, TAU, 22, Color(1.0, 0.95, 0.78, 0.75 * (1.0 - flash_t)), 3.0, true)
		if is_boss and enemy.boss_state == SimEnemy.BOSS_STAGGERED:
			var wp: float = 0.5 + 0.5 * sin(anim_time * 9.0)
			var wp_center: Vector2 = placed_center + Vector2(-placed_radius * 0.06, placed_radius * 0.10)
			PlaceholderArt.draw_glow(self, wp_center, 62.0 + 10.0 * wp, Color(1.0, 0.86, 0.46), 0.55 + 0.35 * wp)
			draw_arc(wp_center, 34.0 + 6.0 * wp, 0.0, TAU, 26, Color(1.0, 0.92, 0.56, 0.65 + 0.30 * wp), 3.5, true)
			draw_colored_polygon(PackedVector2Array([
				wp_center + Vector2(0.0, -20.0), wp_center + Vector2(7.0, -8.0), wp_center + Vector2(20.0, 0.0), wp_center + Vector2(7.0, 8.0),
				wp_center + Vector2(0.0, 20.0), wp_center + Vector2(-7.0, 8.0), wp_center + Vector2(-20.0, 0.0), wp_center + Vector2(-7.0, -8.0),
			]), Color(1.0, 0.96, 0.76, 0.82 + 0.18 * wp))
		if enemy.chill_ticks_left > 0:
			# Frost crystal mark floating over chilled enemies.
			var mark: Vector2 = placed_center + Vector2(placed_radius * 0.52, -placed_radius * 0.62)
			var tw: float = 0.7 + 0.3 * sin(anim_time * 6.0 + float(enemy.id))
			draw_line(mark + Vector2(-7.0, 0.0), mark + Vector2(7.0, 0.0), Color(0.82, 0.96, 1.0, tw), 2.5, true)
			draw_line(mark + Vector2(0.0, -7.0), mark + Vector2(0.0, 7.0), Color(0.82, 0.96, 1.0, tw), 2.5, true)
			draw_line(mark + Vector2(-4.5, -4.5), mark + Vector2(4.5, 4.5), Color(0.82, 0.96, 1.0, tw * 0.8), 2.0, true)
			draw_line(mark + Vector2(-4.5, 4.5), mark + Vector2(4.5, -4.5), Color(0.82, 0.96, 1.0, tw * 0.8), 2.0, true)
		if enemy.flying:
			# Altitude cue: a pulsing ground ring under the hovering moth plus the
			# same golden wing badge used on flyer-capable cards, so the counter
			# is recognised by shape and colour alone.
			var shadow_c: Vector2 = Vector2(base.x + extra.x, base.y + 46.0) + Vector2(-lunge * 10.0, 0.0)
			var ring_pulse: float = 0.5 + 0.5 * sin(anim_time * 4.0 + float(enemy.id))
			draw_arc(shadow_c, radius * 0.86 * scale + 4.0 * ring_pulse, 0.0, TAU, 22, Color(1.0, 0.84, 0.38, 0.45 + 0.30 * ring_pulse), 2.5, true)
			var badge_c: Vector2 = Vector2(placed_center.x, placed_center.y - placed_radius * 0.92 - 16.0)
			PlaceholderArt.draw_wing_badge(self, badge_c, 15.0, 0.55 + 0.45 * absf(sin(anim_time * 4.2 + float(enemy.id))), 1.0)
			# Soft hover glow so the moth reads as airborne even over bright lawn.
			PlaceholderArt.draw_glow(self, placed_center, placed_radius * 1.15, Color(0.86, 0.76, 1.0), 0.35 * alpha)
		if enemy.hp < enemy.max_hp or is_boss:
			var bar_width: float = 58.0
			match enemy.kind:
				&"barkback":
					bar_width = 66.0
				&"rootbound_stag":
					bar_width = 120.0
			var bar_center: Vector2 = Vector2(base.x, placed_center.y - placed_radius * 0.80 - 18.0)
			if enemy.flying:
				bar_center.y -= 28.0
			_draw_health_bar(bar_center, bar_width, float(enemy.hp) / float(maxi(enemy.max_hp, 1)), Color(0.82, 1.0, 0.42) if not is_boss else Color(1.0, 0.62, 0.44), 9.0 if is_boss else 7.0)
			if enemy.armor > 0:
				for i in mini(enemy.armor, 6):
					var pip: Vector2 = bar_center + Vector2(bar_width * 0.5 + 10.0 + float(i) * 11.0, 0.0)
					draw_colored_polygon(PackedVector2Array([
						pip + Vector2(0.0, -5.0), pip + Vector2(5.0, 0.0), pip + Vector2(0.0, 5.0), pip + Vector2(-5.0, 0.0),
					]), Color(0.76, 0.68, 0.56, 0.95))
			if is_boss:
				# Phase pips and a staggered label above the bar.
				for p in 2:
					var ph: Vector2 = bar_center + Vector2(-bar_width * 0.5 - 10.0 - float(p) * 12.0, 0.0)
					var lit: bool = enemy.boss_phase > p
					draw_colored_polygon(PackedVector2Array([
						ph + Vector2(0.0, -5.0), ph + Vector2(5.0, 0.0), ph + Vector2(0.0, 5.0), ph + Vector2(-5.0, 0.0),
					]), Color(1.0, 0.56, 0.40, 0.95) if lit else Color(0.32, 0.26, 0.36, 0.8))
				if enemy.boss_state == SimEnemy.BOSS_TELEGRAPH:
					_draw_centered_text("WINDING UP A CHARGE", bar_center + Vector2(0.0, -18.0), 15, Color(1.0, 0.66, 0.50, 0.75 + 0.25 * sin(anim_time * 16.0)), 4, Color(0.06, 0.02, 0.04, 0.85))
				elif enemy.boss_state == SimEnemy.BOSS_STAGGERED:
					_draw_centered_text("STAGGERED — WEAK POINT OPEN", bar_center + Vector2(0.0, -18.0), 15, Color(1.0, 0.90, 0.52), 4, Color(0.08, 0.04, 0.02, 0.85))


## Lane-wide danger telegraphs for the Rootbound Stag.
func _draw_boss_warnings(sim: BattleSim) -> void:
	for enemy in sim.enemies:
		if not enemy.alive or enemy.behavior != &"charger":
			continue
		if enemy.boss_state != SimEnemy.BOSS_TELEGRAPH and enemy.boss_state != SimEnemy.BOSS_CHARGE:
			continue
		var def: EnemyDef = sim.get_enemy_def(enemy.kind)
		var lane: int = enemy.lane
		var top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		var left_x: float = BattleLayout.ORIGIN.x - 6.0
		var right_x: float = BattleLayout.world_x(float(enemy.pos_x))
		if enemy.boss_state == SimEnemy.BOSS_TELEGRAPH:
			var throb: float = 0.5 + 0.5 * sin(anim_time * 14.0)
			var telegraph_ticks: int = 90
			if def != null:
				telegraph_ticks = def.telegraph_ticks_p2 if enemy.boss_phase == 2 else def.telegraph_ticks
			var fraction: float = 1.0 - clampf(float(enemy.boss_timer) / float(maxi(telegraph_ticks, 1)), 0.0, 1.0)
			var band: Rect2 = Rect2(left_x, top + 6.0, maxf(right_x - left_x, 0.0), BattleLayout.TILE_H - 12.0)
			draw_rect(band, Color(1.0, 0.34, 0.28, 0.07 + 0.08 * throb))
			# Growing charge bar along the lane floor.
			draw_rect(Rect2(left_x, top + BattleLayout.TILE_H - 12.0, band.size.x * fraction, 5.0), Color(1.0, 0.46, 0.34, 0.75))
			var chevrons: int = int(band.size.x / 56.0)
			for c in chevrons:
				var cx: float = right_x - 26.0 - float(c) * 56.0 - fposmod(anim_time * 70.0, 56.0)
				if cx < left_x + 14.0:
					continue
				var cy: float = top + BattleLayout.TILE_H * 0.5
				var a: float = 0.22 + 0.30 * throb
				draw_polyline(PackedVector2Array([
					Vector2(cx + 10.0, cy - 14.0), Vector2(cx - 4.0, cy), Vector2(cx + 10.0, cy + 14.0),
				]), Color(1.0, 0.48, 0.36, a), 4.0, true)
			draw_rect(Rect2(left_x, top + 6.0, maxf(right_x - left_x, 0.0), BattleLayout.TILE_H - 12.0), Color(1.0, 0.46, 0.36, 0.30 + 0.25 * throb), false, 3.0)
		else:
			# Charging: a hot streak across the threatened stretch of lane.
			var charge_left: float = maxf(left_x, right_x - 520.0)
			draw_rect(Rect2(charge_left, top + 8.0, right_x - charge_left, BattleLayout.TILE_H - 16.0), Color(1.0, 0.40, 0.28, 0.12))
			PlaceholderArt.draw_glow(self, Vector2(right_x, top + BattleLayout.TILE_H * 0.5), 120.0, Color(1.0, 0.50, 0.32, 1.0), 0.45)


## Highlights every lane while Dawnlance targeting is active (hovered lane brighter).
func _draw_targeting_lanes(sim: BattleSim) -> void:
	if controller == null:
		return
	var targeting = controller.get("targeting_ability")
	if targeting == null or StringName(targeting) != &"dawnlance":
		return
	if controller.paused or sim.is_finished():
		return
	var hovered: Vector2i = controller.hovered_cell
	for lane in SimConstants.GRID_LANES:
		var top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		var rect: Rect2 = Rect2(BattleLayout.ORIGIN.x - 6.0, top + 4.0, BattleLayout.board_rect().size.x + 12.0, BattleLayout.TILE_H - 8.0)
		var is_hover: bool = _in_grid(hovered) and hovered.x == lane
		var pulse: float = 0.5 + 0.5 * sin(anim_time * 5.0 + float(lane) * 0.6)
		if is_hover:
			draw_rect(rect, Color(1.0, 0.86, 0.52, 0.16 + 0.06 * pulse))
			draw_rect(rect, Color(1.0, 0.90, 0.60, 0.92), false, 3.5)
		else:
			draw_rect(rect, Color(1.0, 0.82, 0.50, 0.045))
			draw_rect(rect, Color(1.0, 0.82, 0.50, 0.28), false, 1.5)
		# Little diamond reticle at the lane's left edge.
		var ret: Vector2 = Vector2(BattleLayout.ORIGIN.x - 24.0, top + BattleLayout.TILE_H * 0.5)
		var rs: float = 11.0 if is_hover else 7.0
		draw_colored_polygon(PackedVector2Array([
			ret + Vector2(0.0, -rs), ret + Vector2(rs, 0.0), ret + Vector2(0.0, rs), ret + Vector2(-rs, 0.0),
		]), Color(1.0, 0.90, 0.58, 0.95 if is_hover else 0.5))


func _draw_health_bar(center: Vector2, width: float, ratio: float, base_color: Color, bar_height: float = 7.0) -> void:
	var height: float = bar_height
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


## Sporecap spit: a glowing lime glob lobbed on an arc from the cap to the
## flora it hit, with a short trail of fading spores behind it. The rules apply
## the hit on the spit tick; this is the visible throw.
func _draw_spits() -> void:
	for spit in _spits:
		var t: float = clampf(float(spit["age"]) / float(spit["life"]), 0.0, 1.0)
		var from: Vector2 = spit["from"]
		var to: Vector2 = spit["to"]
		var arc_h: float = clampf(from.distance_to(to) * 0.16, 26.0, 64.0)
		# Droplet trail behind the glob.
		for k in 4:
			var tt: float = clampf(t - float(k + 1) * 0.055, 0.0, 1.0)
			var tp: Vector2 = from.lerp(to, tt) + Vector2(0.0, -sin(tt * PI) * arc_h)
			draw_circle(tp, 7.0 - float(k) * 1.25, Color(0.74, 1.0, 0.44, 0.44 - float(k) * 0.09))
		var pos: Vector2 = from.lerp(to, t) + Vector2(0.0, -sin(t * PI) * arc_h)
		var fade: float = 1.0 - 0.35 * t
		PlaceholderArt.draw_glow(self, pos, 30.0 * fade, Color(0.80, 1.0, 0.48), 0.55 * fade)
		draw_circle(pos, 12.0 * fade, Color(0.50, 0.84, 0.32, 0.96))
		draw_circle(pos + Vector2(-3.2, -3.4), 4.4 * fade, Color(0.92, 1.0, 0.74, 0.94))
		draw_arc(pos, 13.5 * fade, 0.0, TAU, 18, Color(0.30, 0.56, 0.22, 0.78), 2.5, true)
		# Splat ring where the glob lands in the last third of its flight.
		if t > 0.66:
			var st: float = (t - 0.66) / 0.34
			draw_arc(to, 8.0 + 22.0 * st, 0.0, TAU, 16, Color(0.76, 1.0, 0.46, 0.7 * (1.0 - st)), 3.0, true)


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


## Heartroot piercing beams: a wide soft lane band with a hot core, fading fast.
func _draw_beams() -> void:
	for beam in _beams:
		var t: float = clampf(float(beam["age"]) / float(beam["life"]), 0.0, 1.0)
		var fade: float = 1.0 - t
		var y: float = BattleLayout.lane_center_y(int(beam["lane"])) - 8.0
		var x0: float = float(beam["from_x"])
		var x1: float = float(beam["to_x"])
		var thickness: float = 34.0 * (1.0 - 0.55 * t)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1.0, 0.56, 0.72, 0.22 * fade), thickness, true)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1.0, 0.80, 0.90, 0.50 * fade), thickness * 0.5, true)
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1.0, 0.98, 0.84, 0.95 * fade), 3.0 + 5.0 * fade, true)
		# Sparkles riding the beam.
		for k in 7:
			var sx: float = lerpf(x0, x1, fposmod(anim_time * 2.4 + float(k) * 0.37 + float(beam["age"]) * 1.3, 1.0))
			draw_circle(Vector2(sx, y + sin(float(k) * 2.1 + anim_time * 20.0) * 9.0), 4.0 * fade + 1.0, Color(1.0, 0.92, 0.72, 0.85 * fade))


## Dawnlance: a radiant spear of dawn light that sweeps the whole lane.
func _draw_dawnlances() -> void:
	var board: Rect2 = BattleLayout.board_rect()
	for ray in _dawnlances:
		var t: float = clampf(float(ray["age"]) / float(ray["life"]), 0.0, 1.0)
		var fade: float = 1.0 - t
		var lane: int = int(ray["lane"])
		var y: float = BattleLayout.lane_center_y(lane)
		var top: float = BattleLayout.ORIGIN.y + float(lane) * BattleLayout.TILE_H
		draw_rect(Rect2(board.position.x, top + 4.0, board.size.x, BattleLayout.TILE_H - 8.0), Color(1.0, 0.88, 0.60, 0.20 * fade))
		# Spear head races left -> right then bursts at the far edge.
		var head_x: float = board.position.x - 80.0 + (board.size.x + 200.0) * (1.0 - pow(1.0 - t, 2.0))
		PlaceholderArt.draw_glow(self, Vector2(minf(head_x, board.end.x), y), 130.0 * (1.0 - 0.3 * t), COLOR_DAWN, 0.9 * fade)
		draw_line(Vector2(board.position.x - 30.0, y), Vector2(minf(head_x, board.end.x + 10.0), y), Color(1.0, 0.86, 0.54, 0.36 * fade), 26.0 * (1.0 - 0.4 * t), true)
		draw_line(Vector2(board.position.x - 30.0, y), Vector2(minf(head_x, board.end.x + 10.0), y), Color(1.0, 0.97, 0.82, 0.92 * fade), 5.0, true)
		if head_x <= board.end.x + 20.0:
			var hx: float = head_x
			# Four-point starburst around the tip.
			for k in 4:
				var dir: Vector2 = Vector2.from_angle(float(k) * PI * 0.5 + anim_time * 3.0)
				draw_line(Vector2(hx, y) + dir * 16.0, Vector2(hx, y) + dir * (46.0 + 10.0 * sin(anim_time * 24.0)), Color(1.0, 0.94, 0.70, 0.9 * fade), 4.0, true)
		# Rising motes.
		for k in 10:
			var mx: float = board.position.x + fposmod(float(k) * 173.0 + anim_time * 60.0, board.size.x)
			var my: float = top + BattleLayout.TILE_H * 0.5 + sin(anim_time * 9.0 + float(k)) * 28.0
			draw_circle(Vector2(mx, my), 3.0 * fade + 0.6, Color(1.0, 0.92, 0.64, 0.8 * fade))


## Warm-violet Dusk tint that deepens into indigo on Deep Night.
func _draw_dusk_overlay(view_size: Vector2) -> void:
	if _dusk_level <= 0.01:
		return
	var tint: Color
	if _dusk_level <= 1.0:
		tint = DUSK_OVERLAY_DUSK
		tint.a *= _dusk_level
	else:
		tint = DUSK_OVERLAY_DUSK.lerp(DUSK_OVERLAY_NIGHT, clampf(_dusk_level - 1.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, view_size), tint)
	# A faint moon-glow wash from the top-right corner during Deep Night.
	if _dusk_level > 1.0:
		var n: float = clampf(_dusk_level - 1.0, 0.0, 1.0)
		for i in 4:
			draw_circle(Vector2(view_size.x - 60.0, 20.0), 520.0 - float(i) * 110.0, Color(0.78, 0.84, 1.0, 0.035 * n))


## Raincall downpour: slanted streaks over the board plus a green healing mist.
func _draw_rain(view_size: Vector2) -> void:
	if _rain_time <= 0.0:
		return
	var intensity: float = clampf(_rain_time / 0.6, 0.0, 1.0)
	var board: Rect2 = BattleLayout.board_rect().grow(24.0)
	draw_rect(board, Color(0.42, 0.62, 0.95, 0.07 * intensity))
	# Slanted rain streaks (deterministic from index + time; no RNG so it is smooth).
	for i in 70:
		var seed_x: float = fposmod(float(i) * 137.3 + float(i * i) * 11.7, board.size.x + 160.0)
		var speed: float = 760.0 + float((i * 53) % 260)
		var fall: float = fposmod(anim_time * speed + float(i) * 83.0, board.size.y + 120.0)
		var x: float = board.position.x + seed_x - 40.0 - fall * 0.22
		var y: float = board.position.y - 60.0 + fall
		var length: float = 20.0 + float((i * 17) % 16)
		var a: float = (0.30 + 0.28 * sin(anim_time * 18.0 + float(i))) * intensity
		draw_line(Vector2(x, y), Vector2(x - length * 0.22, y + length), Color(0.72, 0.88, 1.0, clampf(a, 0.0, 0.7)), 2.2, true)
	# Soft puddle rings along the floor.
	for i in 9:
		var px: float = board.position.x + fposmod(float(i) * 211.0 + 70.0, board.size.x)
		var py: float = board.position.y + fposmod(float(i) * 131.0, board.size.y)
		var ring_t: float = fposmod(anim_time * 1.6 + float(i) * 0.37, 1.0)
		draw_arc(Vector2(px, py), 6.0 + ring_t * 18.0, 0.0, TAU, 16, Color(0.72, 0.90, 1.0, 0.35 * (1.0 - ring_t) * intensity), 2.0, true)


func _draw_effects() -> void:
	# Frostfern 3x3 cell tints.
	for pulse in _frost_pulses:
		var ft: float = clampf(float(pulse["age"]) / float(pulse["life"]), 0.0, 1.0)
		var rl: int = int(pulse["rl"])
		var rc: int = int(pulse["rc"])
		for dl in range(-rl, rl + 1):
			for dc in range(-rc, rc + 1):
				var l: int = int(pulse["lane"]) + dl
				var c: int = int(pulse["column"]) + dc
				if l < 0 or l >= SimConstants.GRID_LANES or c < 0 or c >= SimConstants.GRID_COLUMNS:
					continue
				var crect: Rect2 = BattleLayout.cell_rect(l, c).grow(-3.0)
				var edge_alpha: float = 0.32 * (1.0 - ft)
				draw_rect(crect, Color(0.62, 0.90, 1.0, 0.22 * (1.0 - ft)))
				draw_rect(crect, Color(0.80, 0.96, 1.0, edge_alpha), false, 3.0)
	# Raincall splashes on freshly healed flora.
	for drop in _droplets:
		var dt: float = clampf(float(drop["age"]) / float(drop["life"]), 0.0, 1.0)
		var dp: Vector2 = Vector2(drop["pos"])
		for k in 3:
			var ra: float = TAU * float(k) / 3.0 + dt * 2.0
			draw_arc(dp + Vector2(cos(ra), sin(ra) * 0.4) * (16.0 + 26.0 * dt), 9.0, 0.0, TAU, 12, Color(0.72, 1.0, 0.82, 0.7 * (1.0 - dt)), 2.0, true)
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


## Top-most floating-number pass: each value sits on a dark ink pill with a rim
## in its own colour, pops in with a slight overshoot, and holds at full opacity
## for most of its life before fading. Drawn after Dusk tint / rain / flash so
## nothing dims it.
func _draw_floats() -> void:
	if _floats.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var style: StyleBoxFlat = _float_style
	for entry in _floats:
		var age: float = float(entry["age"])
		var t: float = clampf(age / float(entry["life"]), 0.0, 1.0)
		var fade: float = 1.0 - pow(t, 5.0)
		var pop_t: float = clampf(age / 0.16, 0.0, 1.0)
		var pop_scale: float = 0.72 + 0.28 * (1.0 - pow(1.0 - pop_t, 3.0)) + 0.06 * sin(pop_t * PI)
		var size_px: int = int(round(float(entry["size"]) * pop_scale))
		var pos: Vector2 = entry["pos"] + Vector2(0.0, -float(entry["rise"]) * (1.0 - pow(1.0 - t, 2.2)))
		var color: Color = entry["color"]
		var text: String = str(entry["text"])
		var text_w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var ascent: float = font.get_ascent(size_px)
		var descent: float = font.get_descent(size_px)
		var pad_x: float = 10.0 + float(size_px) * 0.28
		var pad_y: float = 3.0 + float(size_px) * 0.10
		var baseline := Vector2(pos.x - text_w * 0.5, pos.y)
		var pill := Rect2(baseline.x - pad_x, baseline.y - ascent - pad_y, text_w + pad_x * 2.0, ascent + descent + pad_y * 2.0)
		# Soft drop shadow under the pill.
		style.bg_color = Color(0.0, 0.0, 0.0, 0.42 * fade)
		style.border_color = Color(0.0, 0.0, 0.0, 0.0)
		style.set_border_width_all(0)
		draw_style_box(style, Rect2(pill.position + Vector2(0.0, 4.0), pill.size))
		# Ink pill with a coloured rim.
		style.bg_color = Color(0.045, 0.055, 0.125, 0.90 * fade)
		style.border_color = Color(color.r, color.g, color.b, 0.90 * fade)
		style.set_border_width_all(2)
		draw_style_box(style, pill)
		# Text with a dark outline for extra contrast on the brightest sprites.
		draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0.02, 0.03, 0.08, 0.95 * fade))
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(color.r, color.g, color.b, fade))


func _draw_centered_text(text: String, pos: Vector2, font_size: int, color: Color, outline_size: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var draw_pos: Vector2 = Vector2(pos.x - text_width * 0.5, pos.y)
	if outline_size > 0:
		draw_string_outline(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
	draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
