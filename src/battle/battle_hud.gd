class_name BattleHud
extends CanvasLayer
## Battle HUD built entirely in code (M2 — Hearthgarden vertical slice).
##
## Anchored to the 1920x1080 logical canvas and stretching gracefully at other
## aspect ratios:
##   - top bar: Lumen, Heartwood ability buttons (with cooldown rings), level +
##     wave tracker, Dusk phase chip, speed, pause
##   - boss bar under the top bar while the Rootbound Stag is on the field
##   - bottom bar: responsive flora card row (5-8 cards always fit), shovel,
##     and the contextual hint panel
##   - pause and result overlays (with Next Garden flow)
## Presentation-only: emits intent signals that the battle controller turns
## into simulation commands or scene changes.

signal card_pressed(index: int)
signal shovel_pressed
signal speed_pressed
signal pause_pressed
signal resume_pressed
signal retry_pressed
signal title_pressed
signal next_level_pressed
signal level_select_pressed
signal ability_pressed(index: int)

const COLOR_BONE: Color = Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED: Color = Color(0.66, 0.69, 0.82, 1.0)
const COLOR_GOLD: Color = Color(1.0, 0.82, 0.46, 1.0)
const COLOR_AMBER: Color = Color(1.0, 0.76, 0.48, 1.0)
const COLOR_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)
const COLOR_DANGER: Color = Color(1.0, 0.52, 0.44, 1.0)
const COLOR_DAWN: Color = Color(1.0, 0.86, 0.54, 1.0)
const COLOR_RAIN: Color = Color(0.60, 0.82, 1.0, 1.0)

const CARD_H: float = 178.0
const CARD_START_X: float = 28.0
const CARD_MIN_W: float = 120.0
const CARD_MAX_W: float = 204.0
const BAR_CONTROL_Y: float = 30.0
const BASE_WIDTH: float = 1920.0
const BAR_MARGIN_RIGHT: float = 28.0
const HINT_MIN_W: float = 360.0
const ABILITY_X: float = 324.0
const ABILITY_W: float = 170.0
const ABILITY_H: float = 58.0
const ABILITY_GAP: float = 8.0


## A row of one pip per wave: dim = upcoming, pulsing amber = active, teal =
## cleared. Custom-drawn so it costs no textures.
class WavePips extends Control:
	var waves: Array[Dictionary] = []
	var time: float = 0.0
	var _sb_cleared: StyleBoxFlat
	var _sb_started: StyleBoxFlat
	var _sb_pending: StyleBoxFlat

	func _init() -> void:
		_sb_cleared = _make_pip(Color(0.56, 0.94, 0.78, 0.92), Color(0.82, 1.0, 0.93, 0.95))
		_sb_started = _make_pip(Color(1.0, 0.62, 0.32, 0.92), Color(1.0, 0.84, 0.52, 0.95))
		_sb_pending = _make_pip(Color(0.22, 0.28, 0.40, 0.92), Color(0.56, 0.60, 0.76, 0.75))

	func _make_pip(bg: Color, border: Color) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		return style

	func _process(delta: float) -> void:
		time += delta
		if visible:
			queue_redraw()

	func _draw() -> void:
		var count: int = waves.size()
		if count <= 0:
			return
		var cell: float = size.x / float(count)
		var pip_w: float = minf(64.0, cell - 14.0)
		var pip_h: float = 14.0
		var cy: float = size.y * 0.5
		for i in count:
			var wave: Dictionary = waves[i]
			var cx: float = cell * (float(i) + 0.5)
			var rect: Rect2 = Rect2(cx - pip_w * 0.5, cy - pip_h * 0.5, pip_w, pip_h)
			var cleared: bool = bool(wave.get("cleared", false))
			var started: bool = bool(wave.get("started", false))
			if cleared:
				draw_style_box(_sb_cleared, rect)
			elif started:
				var pulse: float = 0.5 + 0.5 * sin(time * 5.0)
				draw_style_box(_sb_started, rect)
				draw_rect(rect.grow(3.0 + pulse * 2.0), Color(1.0, 0.72, 0.42, 0.35 * (1.0 - pulse * 0.5)), false, 2.0)
			else:
				draw_style_box(_sb_pending, rect)


## Heartwood ability button: glyph, name, hotkey badge, cooldown veil + ring.
class AbilityButton extends Button:
	var ability_id: StringName = &"dawnlance"
	var display_name: String = "Dawnlance"
	var hotkey_text: String = "Q"
	var cooldown_remaining: int = 0
	var cooldown_total: int = 0
	var targeting: bool = false

	var _hovered: bool = false
	var _t: float = 0.0
	var _sb_base: StyleBoxFlat
	var _sb_hover: StyleBoxFlat
	var _sb_pressed: StyleBoxFlat
	var _sb_target: StyleBoxFlat

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		var empty := StyleBoxEmpty.new()
		for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state_name, empty)
		_sb_base = _box(Color(0.140, 0.185, 0.280, 0.96), Color(1.0, 0.82, 0.48, 0.34), 2, 14)
		_sb_hover = _box(Color(0.185, 0.240, 0.345, 0.98), Color(1.0, 0.86, 0.54, 0.85), 2, 14)
		_sb_pressed = _box(Color(0.105, 0.145, 0.225, 0.99), Color(1.0, 0.92, 0.70, 0.95), 2, 14)
		_sb_target = _box(Color(0.190, 0.200, 0.300, 0.99), Color(1.0, 0.92, 0.62, 1.0), 3, 14)
		mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		return style

	func configure(id: StringName, def: Dictionary, key_label: String) -> void:
		ability_id = id
		display_name = str(def.get("display_name", String(id).capitalize()))
		hotkey_text = key_label
		var cooldown_s: float = SimConstants.ticks_to_seconds(int(def.get("cooldown_ticks", 0)))
		var hint: String = "Click, or pick a lane in the field" if id == &"dawnlance" else "Instant"
		tooltip_text = "%s (%s) \u2014 %s\nCooldown: %.0f s.  %s." % [display_name, hotkey_text, str(def.get("description", "")), cooldown_s, hint]
		queue_redraw()

	func update_state(cooldown_now: int, cooldown_total_now: int, targeting_now: bool) -> void:
		if cooldown_remaining != cooldown_now or cooldown_total != cooldown_total_now or targeting != targeting_now:
			cooldown_remaining = cooldown_now
			cooldown_total = cooldown_total_now
			targeting = targeting_now
			queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if visible:
			queue_redraw()

	func _accent() -> Color:
		return COLOR_DAWN if ability_id == &"dawnlance" else COLOR_RAIN

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0:
			return
		var accent: Color = _accent()
		var ready: bool = cooldown_remaining <= 0
		var pulse: float = 0.5 + 0.5 * sin(_t * 4.2)

		var style: StyleBoxFlat = _sb_base
		if targeting:
			style = _sb_target
		elif button_pressed or (is_pressed() and _hovered):
			style = _sb_pressed
		elif _hovered:
			style = _sb_hover
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		if targeting:
			draw_style_box(_sb_target, Rect2(Vector2(-3.0 - pulse * 2.0, -3.0 - pulse * 2.0), size + Vector2(6.0, 6.0) + Vector2(pulse * 4.0, pulse * 4.0)))
		# Accent line along the bottom edge (top edge is busy with hotkey/cost in cards).
		draw_rect(Rect2(14.0, h - 6.0, w - 28.0, 3.0), Color(accent.r, accent.g, accent.b, 0.45 + (0.5 * pulse if ready else 0.0)))

		# Glyph on the left.
		var g := Vector2(34.0, h * 0.5 - 1.0)
		var glyph_tint: Color = Color(accent.r, accent.g, accent.b, 1.0 if ready else 0.45)
		draw_circle(g, 25.0, Color(accent.r, accent.g, accent.b, (0.14 + 0.10 * pulse) if ready else 0.07))
		if ability_id == &"dawnlance":
			# A lance of dawn: star burst + horizontal spear.
			for k in 4:
				var dir: Vector2 = Vector2.from_angle(float(k) * PI * 0.25 + 0.0)
				var length: float = 20.0 if k % 2 == 0 else 13.0
				draw_line(g + dir * 6.0, g + dir * length, Color(glyph_tint.r, glyph_tint.g, glyph_tint.b, glyph_tint.a * 0.85), 2.5, true)
			draw_colored_polygon(PackedVector2Array([
				g + Vector2(-17.0, -2.6), g + Vector2(9.0, -2.6), g + Vector2(18.0, 0.0), g + Vector2(9.0, 2.6), g + Vector2(-17.0, 2.6),
			]), glyph_tint)
			draw_circle(g + Vector2(2.0, 0.0), 4.2, Color(1.0, 0.98, 0.86, glyph_tint.a))
		else:
			# Raincall: a soft rain cloud with three drops.
			var cloud: Color = Color(0.86, 0.93, 1.0, glyph_tint.a)
			draw_circle(g + Vector2(-8.0, -3.0), 8.0, cloud)
			draw_circle(g + Vector2(1.0, -8.0), 10.0, cloud)
			draw_circle(g + Vector2(10.0, -2.0), 7.5, cloud)
			draw_rect(Rect2(g.x - 14.0, g.y - 4.0, 30.0, 8.0), cloud)
			for k in 3:
				var dx: float = -10.0 + float(k) * 9.0
				var dy: float = 8.0 + fposmod(_t * 14.0 + float(k) * 4.0, 7.0)
				draw_line(g + Vector2(dx, dy), g + Vector2(dx - 3.0, dy + 6.0), Color(0.62, 0.86, 1.0, glyph_tint.a * 0.9), 2.6, true)

		# Name (auto-fit) on the right.
		var name_left: float = 60.0
		var name_right: float = w - 38.0
		var font_size: int = _fit_font_size(display_name, name_right - name_left, 19, 12)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(name_left, h * 0.5 + 6.0), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.94, 0.80, 1.0) if ready else Color(0.70, 0.72, 0.82, 1.0))

		# Hotkey badge (right).
		var badge: Rect2 = Rect2(w - 34.0, 10.0, 24.0, 22.0)
		draw_style_box(_sb_base, badge)
		if font != null:
			var kw: float = font.get_string_size(hotkey_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, Vector2(badge.position.x + 12.0 - kw * 0.5, badge.position.y + 16.0), hotkey_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent)

		# Cooldown veil and countdown.
		if not ready and cooldown_total > 0:
			var fraction: float = clampf(float(cooldown_remaining) / float(cooldown_total), 0.0, 1.0)
			draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), Color(0.03, 0.045, 0.09, 0.62))
			var ring_center: Vector2 = g
			draw_arc(ring_center, 22.0, -PI * 0.5, -PI * 0.5 + TAU * fraction, 28, Color(1.0, 0.84, 0.52, 0.95), 3.5, true)
			draw_arc(ring_center, 22.0, 0.0, TAU, 28, Color(1.0, 0.84, 0.52, 0.16), 2.0, true)
			if font != null:
				var cd_text: String = "%.1f s" % SimConstants.ticks_to_seconds(cooldown_remaining)
				var cd_size: int = 18
				var cw: float = font.get_string_size(cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cd_size).x
				var cx: float = (name_left + name_right) * 0.5
				draw_string_outline(font, Vector2(cx - cw * 0.5, h * 0.5 + 12.0), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cd_size, 5, Color(0.03, 0.04, 0.09, 0.9))
				draw_string(font, Vector2(cx - cw * 0.5, h * 0.5 + 12.0), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cd_size, COLOR_AMBER)
		elif ready and _hovered:
			# Ready glow sweep.
			draw_rect(Rect2(4.0, 4.0, w - 8.0, 2.0), Color(accent.r, accent.g, accent.b, 0.55 * pulse))

	func _fit_font_size(text: String, max_width: float, start: int, minimum: int) -> int:
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return start
		var font_size: int = start
		while font_size > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			font_size -= 1
		return font_size


## Boss health bar shown under the top bar while the Rootbound Stag lives.
class BossBar extends Control:
	var boss_name: String = "The Rootbound Stag"
	var hp: int = 1
	var max_hp: int = 1
	var phase: int = 1
	var state: int = 0
	var time: float = 0.0
	var _sb_frame: StyleBoxFlat

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_sb_frame = StyleBoxFlat.new()
		_sb_frame.bg_color = Color(0.120, 0.120, 0.220, 0.94)
		_sb_frame.border_color = Color(1.0, 0.56, 0.40, 0.62)
		_sb_frame.set_border_width_all(2)
		_sb_frame.set_corner_radius_all(14)
		_sb_frame.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		_sb_frame.shadow_size = 10
		_sb_frame.shadow_offset = Vector2(0.0, 3.0)

	func _process(delta: float) -> void:
		time += delta
		if visible:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var font: Font = ThemeDB.fallback_font
		draw_style_box(_sb_frame, Rect2(Vector2.ZERO, size))
		var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
		var staggered: bool = state == SimEnemy.BOSS_STAGGERED
		var telegraph: bool = state == SimEnemy.BOSS_TELEGRAPH
		var charging: bool = state == SimEnemy.BOSS_CHARGE
		var bar_rect: Rect2 = Rect2(16.0, 30.0, w - 32.0, 14.0)
		draw_rect(bar_rect.grow(2.0), Color(0.02, 0.03, 0.07, 0.85))
		draw_rect(bar_rect, Color(0.16, 0.14, 0.22, 0.95))
		var fill_a: Color = Color(1.0, 0.58, 0.40) if phase == 1 else Color(1.0, 0.38, 0.34)
		var fill_b: Color = Color(1.0, 0.80, 0.50) if phase == 1 else Color(1.0, 0.62, 0.44)
		if ratio > 0.0:
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_a)
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, 4.0)), fill_b)
		# Midpoint notch: the phase-2 threshold.
		var mid_x: float = bar_rect.position.x + bar_rect.size.x * 0.5
		draw_line(Vector2(mid_x, bar_rect.position.y - 2.0), Vector2(mid_x, bar_rect.end.y + 2.0), Color(1.0, 0.94, 0.80, 0.75), 2.5, true)
		if staggered:
			var pulse: float = 0.5 + 0.5 * sin(time * 9.0)
			draw_rect(bar_rect.grow(3.0 + pulse * 2.0), Color(1.0, 0.88, 0.46, 0.55 + 0.35 * pulse), false, 3.0)
		if font == null:
			return
		var title_color: Color = Color(1.0, 0.90, 0.76, 1.0)
		draw_string(font, Vector2(18.0, 22.0), boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, title_color)
		var status: String = "PHASE %d" % phase
		var status_color: Color = Color(1.0, 0.70, 0.52, 1.0)
		if staggered:
			status = "STAGGERED \u2014 WEAK POINT OPEN"
			status_color = Color(1.0, 0.90, 0.50, 0.75 + 0.25 * sin(time * 10.0))
		elif telegraph:
			status = "WINDING UP A CHARGE!"
			status_color = Color(1.0, 0.66, 0.48, 0.70 + 0.30 * sin(time * 14.0))
		elif charging:
			status = "CHARGING!"
			status_color = Color(1.0, 0.46, 0.36, 0.75 + 0.25 * sin(time * 18.0))
		var sw: float = font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, Vector2(w - 18.0 - sw, 22.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, status_color)
		var hp_text: String = "%d / %d" % [maxi(hp, 0), max_hp]
		var hw: float = font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2(w - 18.0 - hw, h - 7.0), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.84, 0.82, 0.90, 0.9))


var _built: bool = false
var _root: Control
var _top_bar: Control
var _bottom_bar: Control
var _level_label: Label
var _lumen_label: Label
var _lumen_dot: Panel
var _wave_label: Label
var _wave_pips: WavePips
var _speed_button: Button
var _pause_button: Button
var _ability_buttons: Array[AbilityButton] = []
var _dusk_chip: Panel
var _dusk_dot: Panel
var _dusk_label: Label
var _boss_bar: BossBar
var _card_buttons: Array[BattleCardButton] = []
var _shovel_button: BattleCardButton
var _hint_panel: Panel
var _hint_title: Label
var _hint_body: Label
var _hint_fit_body: String = ""
var _hint_fit_width: float = -1.0
var _hint_fit_size: int = 20
var _hint_panel_w: float = 600.0
var _perf_label: Label
var _pause_overlay: Control
var _result_overlay: Control
var _result_title: Label
var _result_subtitle: Label
var _result_stats: Label
var _result_retry_button: Button
var _result_next_button: Button
var _result_levels_button: Button
var _lumen_shown: int = -1
var _level_cfg: Dictionary = {}
var _ability_names: Array[StringName] = []
var _result_has_next: bool = false
var _result_seconds: float = 0.0
var _result_new_best: bool = false


# ---------------------------------------------------------------------------
# Construction
# ---------------------------------------------------------------------------

func build(sim: BattleSim, level_cfg: Dictionary = {}, ability_names: Array[StringName] = []) -> void:
	if _built:
		return
	_built = true
	_level_cfg = level_cfg
	_ability_names = ability_names.duplicate()
	_root = Control.new()
	_root.name = "HudRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_build_top_bar()
	_build_boss_bar()
	_build_bottom_bar(sim)
	_build_perf_label()
	_build_pause_overlay()
	_build_result_overlay()
	_populate_dynamic(sim)


## Re-populates loadout-dependent controls (cards, abilities, labels) after a
## level change or restart. Controls shared across levels stay in place.
func rebuild(sim: BattleSim, level_cfg: Dictionary, ability_names: Array[StringName]) -> void:
	if not _built:
		build(sim, level_cfg, ability_names)
		return
	_level_cfg = level_cfg
	_ability_names = ability_names.duplicate()
	_lumen_shown = -1
	_populate_dynamic(sim)


func _populate_dynamic(sim: BattleSim) -> void:
	# Level title line.
	_level_label.text = "%s %s  \u00b7  %s" % [str(_level_cfg.get("biome", "Hearthgarden")), str(_level_cfg.get("index", "1-1")), str(_level_cfg.get("short_name", "Battle"))]

	# Ability buttons.
	for old in _ability_buttons:
		old.queue_free()
	_ability_buttons.clear()
	for i in mini(_ability_names.size(), 3):
		var ability: StringName = _ability_names[i]
		var def: Dictionary = sim.get_ability_def(ability)
		var button := AbilityButton.new()
		button.name = "Ability%d" % (i + 1)
		button.position = Vector2(ABILITY_X + float(i) * (ABILITY_W + ABILITY_GAP), 13.0)
		button.size = Vector2(ABILITY_W, ABILITY_H)
		button.configure(ability, def, _key_label_for_action("ability_%d" % (i + 1), str(i + 1)))
		button.pressed.connect(_on_ability_button_pressed.bind(i))
		_top_bar.add_child(button)
		_ability_buttons.append(button)

	# Cards + shovel + hint panel.
	for old in _card_buttons:
		old.queue_free()
	_card_buttons.clear()
	if _shovel_button != null:
		_shovel_button.queue_free()
		_shovel_button = null
	if _hint_panel != null:
		_hint_panel.queue_free()
		_hint_panel = null

	var loadout: Array[StringName] = sim.loadout
	var layout: Dictionary = _compute_bottom_layout(loadout.size())
	var card_w: float = float(layout["card_w"])
	var gap: float = float(layout["gap"])
	var shovel_w: float = float(layout["shovel_w"])
	for i in loadout.size():
		var kind: StringName = loadout[i]
		var def: FloraDef = sim.get_flora_def(kind)
		var card := BattleCardButton.new()
		card.name = "Card%d" % (i + 1)
		card.position = Vector2(CARD_START_X + float(i) * (card_w + gap), BAR_CONTROL_Y)
		card.size = Vector2(card_w, CARD_H)
		card.custom_minimum_size = Vector2(card_w, CARD_H)
		card.configure(def, str(i + 1))
		card.pressed.connect(_on_card_button_pressed.bind(i))
		_bottom_bar.add_child(card)
		_card_buttons.append(card)

	_shovel_button = BattleCardButton.new()
	_shovel_button.name = "ShovelButton"
	_shovel_button.position = Vector2(float(layout["shovel_x"]), BAR_CONTROL_Y)
	_shovel_button.size = Vector2(shovel_w, CARD_H)
	_shovel_button.custom_minimum_size = Vector2(shovel_w, CARD_H)
	_shovel_button.configure_shovel(_key_label_for_action("shovel", "X"))
	_shovel_button.pressed.connect(func() -> void: shovel_pressed.emit())
	_bottom_bar.add_child(_shovel_button)

	_hint_panel_w = BASE_WIDTH - float(layout["hint_x"]) - BAR_MARGIN_RIGHT
	# Contextual hint panel fills the remaining width to the right.
	var hint := Panel.new()
	hint.name = "HintPanel"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.0
	hint.anchor_top = 0.0
	hint.anchor_right = 1.0
	hint.anchor_bottom = 0.0
	hint.offset_left = float(layout["hint_x"])
	hint.offset_top = BAR_CONTROL_Y
	hint.offset_right = -BAR_MARGIN_RIGHT
	hint.offset_bottom = BAR_CONTROL_Y + CARD_H
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = Color(0.115, 0.165, 0.250, 0.95)
	hint_style.border_color = Color(0.56, 0.94, 0.78, 0.24)
	hint_style.set_border_width_all(2)
	hint_style.set_corner_radius_all(14)
	hint.add_theme_stylebox_override("panel", hint_style)
	_bottom_bar.add_child(hint)
	_hint_panel = hint

	var hint_accent := ColorRect.new()
	hint_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_accent.color = Color(1.0, 0.76, 0.48, 0.85)
	hint_accent.position = Vector2(0.0, 16.0)
	hint_accent.size = Vector2(4.0, CARD_H - 32.0)
	hint.add_child(hint_accent)

	_hint_title = _make_label("Plant \u00b7 Defend \u00b7 Collect", 23, COLOR_AMBER)
	_hint_title.anchor_left = 0.0
	_hint_title.anchor_right = 1.0
	_hint_title.anchor_top = 0.0
	_hint_title.anchor_bottom = 0.0
	_hint_title.offset_left = 24.0
	_hint_title.offset_right = -20.0
	_hint_title.offset_top = 10.0
	_hint_title.offset_bottom = 38.0
	_hint_title.clip_text = true
	hint.add_child(_hint_title)

	_hint_body = _make_label("", 20, Color(0.86, 0.87, 0.93, 1.0))
	_hint_body.anchor_left = 0.0
	_hint_body.anchor_right = 1.0
	_hint_body.anchor_top = 0.0
	_hint_body.anchor_bottom = 1.0
	_hint_body.offset_left = 24.0
	_hint_body.offset_right = -20.0
	_hint_body.offset_top = 40.0
	_hint_body.offset_bottom = -8.0
	_hint_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_body.add_theme_constant_override("line_spacing", 2)
	hint.add_child(_hint_body)
	_hint_fit_body = ""
	_hint_fit_width = -1.0
	_hint_fit_size = 20


## Computes a card row that always fits: 5-6 cards keep the full 204 px width,
## 7-8 cards tighten to 194/168 px so the shovel and hint panel never overlap.
func _compute_bottom_layout(count: int) -> Dictionary:
	var n: int = maxi(count, 1)
	var gap: float = 8.0 if count >= 7 else 12.0
	var shovel_w: float = 112.0 if count >= 7 else 128.0
	var fixed: float = CARD_START_X + BAR_MARGIN_RIGHT + gap * float(n - 1) + gap + shovel_w + gap + HINT_MIN_W
	var card_w: float = floor(minf(CARD_MAX_W, (BASE_WIDTH - fixed) / float(n)))
	card_w = maxf(card_w, CARD_MIN_W)
	var cards_end: float = CARD_START_X + float(n) * card_w + float(n - 1) * gap
	var shovel_x: float = cards_end + gap
	var hint_x: float = shovel_x + shovel_w + gap
	return {"card_w": card_w, "gap": gap, "shovel_w": shovel_w, "shovel_x": shovel_x, "hint_x": hint_x}


## Key name for an input action (first non-echo key event), or `fallback`.
func _key_label_for_action(action: StringName, fallback: String) -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey and not ev.echo:
				var key: InputEventKey = ev
				var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
				if code != 0:
					return OS.get_keycode_string(code)
	return fallback


func _build_top_bar() -> void:
	var bar := Control.new()
	bar.name = "TopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_top = 0.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 0.0
	bar.offset_left = 0.0
	bar.offset_top = 0.0
	bar.offset_right = 0.0
	bar.offset_bottom = BattleLayout.TOP_BAR_HEIGHT
	_root.add_child(bar)
	_top_bar = bar

	var bg := Panel.new()
	bg.name = "TopBarBackdrop"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.095, 0.140, 0.215, 0.95)
	bg_style.border_color = Color(0.56, 0.94, 0.78, 0.26)
	bg_style.border_width_bottom = 2
	bg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	bg_style.shadow_size = 10
	bg_style.shadow_offset = Vector2(0.0, 3.0)
	bg.add_theme_stylebox_override("panel", bg_style)
	bar.add_child(bg)

	# Lumen pill.
	var pill := Panel.new()
	pill.name = "LumenPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.position = Vector2(24.0, 13.0)
	pill.size = Vector2(286.0, 58.0)
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.140, 0.195, 0.295, 0.97)
	pill_style.border_color = Color(1.0, 0.82, 0.46, 0.45)
	pill_style.set_border_width_all(2)
	pill_style.set_corner_radius_all(16)
	pill.add_theme_stylebox_override("panel", pill_style)
	bar.add_child(pill)

	_lumen_dot = Panel.new()
	_lumen_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lumen_dot.position = Vector2(15.0, 14.0)
	_lumen_dot.size = Vector2(30.0, 30.0)
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color(1.0, 0.82, 0.46, 1.0)
	dot_style.border_color = Color(1.0, 0.95, 0.78, 0.95)
	dot_style.set_border_width_all(2)
	dot_style.set_corner_radius_all(15)
	dot_style.shadow_color = Color(1.0, 0.72, 0.36, 0.55)
	dot_style.shadow_size = 10
	_lumen_dot.add_theme_stylebox_override("panel", dot_style)
	pill.add_child(_lumen_dot)

	var lumen_caption := _make_label("LUMEN", 15, COLOR_GOLD)
	lumen_caption.position = Vector2(60.0, 6.0)
	lumen_caption.size = Vector2(200.0, 20.0)
	pill.add_child(lumen_caption)

	_lumen_label = _make_label("0", 32, COLOR_BONE)
	_lumen_label.position = Vector2(58.0, 20.0)
	_lumen_label.size = Vector2(210.0, 38.0)
	pill.add_child(_lumen_label)

	# Level line, wave readout and pips (top-centre).
	_level_label = _make_label("Hearthgarden", 15, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_level_label.anchor_left = 0.5
	_level_label.anchor_right = 0.5
	_level_label.anchor_top = 0.0
	_level_label.anchor_bottom = 0.0
	_level_label.offset_left = -240.0
	_level_label.offset_right = 240.0
	_level_label.offset_top = 4.0
	_level_label.offset_bottom = 22.0
	_level_label.clip_text = true
	bar.add_child(_level_label)

	_wave_label = _make_label("Wave 1 of 4", 22, COLOR_BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_wave_label.anchor_left = 0.5
	_wave_label.anchor_right = 0.5
	_wave_label.anchor_top = 0.0
	_wave_label.anchor_bottom = 0.0
	_wave_label.offset_left = -230.0
	_wave_label.offset_right = 230.0
	_wave_label.offset_top = 20.0
	_wave_label.offset_bottom = 50.0
	_wave_label.clip_text = true
	bar.add_child(_wave_label)

	_wave_pips = WavePips.new()
	_wave_pips.name = "WavePips"
	_wave_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_pips.anchor_left = 0.5
	_wave_pips.anchor_right = 0.5
	_wave_pips.anchor_top = 0.0
	_wave_pips.anchor_bottom = 0.0
	_wave_pips.offset_left = -160.0
	_wave_pips.offset_right = 160.0
	_wave_pips.offset_top = 52.0
	_wave_pips.offset_bottom = 74.0
	bar.add_child(_wave_pips)

	# Dusk phase chip.
	_dusk_chip = Panel.new()
	_dusk_chip.name = "DuskChip"
	_dusk_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dusk_chip.anchor_left = 1.0
	_dusk_chip.anchor_right = 1.0
	_dusk_chip.anchor_top = 0.0
	_dusk_chip.anchor_bottom = 0.0
	_dusk_chip.offset_left = -458.0
	_dusk_chip.offset_right = -280.0
	_dusk_chip.offset_top = 18.0
	_dusk_chip.offset_bottom = 64.0
	var chip_style := StyleBoxFlat.new()
	chip_style.bg_color = Color(0.140, 0.195, 0.295, 0.97)
	chip_style.border_color = Color(1.0, 0.72, 0.42, 0.50)
	chip_style.set_border_width_all(2)
	chip_style.set_corner_radius_all(14)
	_dusk_chip.add_theme_stylebox_override("panel", chip_style)
	bar.add_child(_dusk_chip)

	_dusk_dot = Panel.new()
	_dusk_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dusk_dot.position = Vector2(12.0, 15.0)
	_dusk_dot.size = Vector2(16.0, 16.0)
	var dusk_dot_style := StyleBoxFlat.new()
	dusk_dot_style.bg_color = Color(1.0, 0.82, 0.46, 1.0)
	dusk_dot_style.set_corner_radius_all(8)
	_dusk_dot.add_theme_stylebox_override("panel", dusk_dot_style)
	_dusk_chip.add_child(_dusk_dot)

	_dusk_label = _make_label("Golden Hour", 19, COLOR_BONE)
	_dusk_label.position = Vector2(36.0, 0.0)
	_dusk_label.size = Vector2(140.0, 46.0)
	_dusk_label.clip_text = true
	_dusk_chip.add_child(_dusk_label)
	_dusk_chip.tooltip_text = "Golden Hour: standard light.\nDusk: Frostfern chills and Heartroot charges are empowered; sky Lumen falls slower.\nDeep Night: non-boss Gloam move 1 unit/tick faster."

	# Right-side controls.
	_pause_button = _make_button("Pause", 21, false)
	_pause_button.name = "PauseButton"
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.anchor_top = 0.0
	_pause_button.anchor_bottom = 0.0
	_pause_button.offset_left = -136.0
	_pause_button.offset_right = -24.0
	_pause_button.offset_top = 18.0
	_pause_button.offset_bottom = 64.0
	_pause_button.tooltip_text = "Pause or resume the battle (Esc)"
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	bar.add_child(_pause_button)

	_speed_button = _make_button("Speed 1x", 21, false)
	_speed_button.name = "SpeedButton"
	_speed_button.anchor_left = 1.0
	_speed_button.anchor_right = 1.0
	_speed_button.anchor_top = 0.0
	_speed_button.anchor_bottom = 0.0
	_speed_button.offset_left = -268.0
	_speed_button.offset_right = -148.0
	_speed_button.offset_top = 18.0
	_speed_button.offset_bottom = 64.0
	_speed_button.tooltip_text = "Cycle simulation speed (Tab)"
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	bar.add_child(_speed_button)


func _build_boss_bar() -> void:
	_boss_bar = BossBar.new()
	_boss_bar.name = "BossBar"
	_boss_bar.anchor_left = 0.5
	_boss_bar.anchor_right = 0.5
	_boss_bar.anchor_top = 0.0
	_boss_bar.anchor_bottom = 0.0
	_boss_bar.offset_left = -300.0
	_boss_bar.offset_right = 300.0
	_boss_bar.offset_top = 88.0
	_boss_bar.offset_bottom = 144.0
	_root.add_child(_boss_bar)


func _build_bottom_bar(sim: BattleSim) -> void:
	var bar := Control.new()
	bar.name = "BottomBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 0.0
	bar.offset_top = -BattleLayout.BOTTOM_BAR_HEIGHT
	bar.offset_right = 0.0
	bar.offset_bottom = 0.0
	_root.add_child(bar)
	_bottom_bar = bar

	var bg := Panel.new()
	bg.name = "BottomBarBackdrop"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.095, 0.140, 0.215, 0.96)
	bg_style.border_color = Color(0.56, 0.94, 0.78, 0.26)
	bg_style.border_width_top = 2
	bg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	bg_style.shadow_size = 14
	bg_style.shadow_offset = Vector2(0.0, -3.0)
	bg.add_theme_stylebox_override("panel", bg_style)
	bar.add_child(bg)
	# Cards, shovel and hint panel are created in _populate_dynamic().
	if sim == null:
		pass


func _build_perf_label() -> void:
	_perf_label = _make_label("", 17, Color(0.78, 0.94, 0.86, 0.92))
	_perf_label.name = "PerfLabel"
	_perf_label.position = Vector2(18.0, BattleLayout.TOP_BAR_HEIGHT + 10.0)
	_perf_label.size = Vector2(560.0, 28.0)
	_perf_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.92))
	_perf_label.add_theme_constant_override("outline_size", 5)
	_perf_label.visible = false
	_root.add_child(_perf_label)


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	_root.add_child(_pause_overlay)

	_pause_overlay.add_child(_make_veil(Color(0.04, 0.06, 0.13, 0.58)))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.130, 0.180, 0.265, 0.98), Color(0.56, 0.94, 0.78, 0.60), 3, 22))
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := _make_label("Paused", 44, COLOR_BONE, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(title)

	var subtitle := _make_label("The garden waits. Nothing stirs while time is held.", 20, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)

	var spacer_top := Control.new()
	spacer_top.custom_minimum_size = Vector2(0.0, 4.0)
	column.add_child(spacer_top)

	var resume_button := _make_button("Resume", 24, true)
	resume_button.custom_minimum_size = Vector2(340.0, 58.0)
	resume_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume_button.pressed.connect(func() -> void: resume_pressed.emit())
	column.add_child(resume_button)

	var restart_button := _make_button("Restart Battle", 23, false)
	restart_button.custom_minimum_size = Vector2(340.0, 54.0)
	restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart_button.pressed.connect(func() -> void: retry_pressed.emit())
	column.add_child(restart_button)

	var levels_button := _make_button("Choose Another Garden", 23, false)
	levels_button.custom_minimum_size = Vector2(340.0, 54.0)
	levels_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	levels_button.pressed.connect(func() -> void: level_select_pressed.emit())
	column.add_child(levels_button)

	var title_button := _make_button("Back to Title", 23, false)
	title_button.custom_minimum_size = Vector2(340.0, 54.0)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_pressed.emit())
	column.add_child(title_button)

	var spacer_bottom := Control.new()
	spacer_bottom.custom_minimum_size = Vector2(0.0, 6.0)
	column.add_child(spacer_bottom)

	var keys := _make_label(
		"1\u20138  Plant card   \u00b7   Q / E  Abilities   \u00b7   X  Shovel   \u00b7   Right-click  Cancel\nTab  Speed   \u00b7   Esc  Pause   \u00b7   F3  Performance overlay\nClick the glowing Lumen motes to gather them.",
		18, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(keys)


func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.name = "ResultOverlay"
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_overlay.visible = false
	_root.add_child(_result_overlay)

	_result_overlay.add_child(_make_veil(Color(0.04, 0.06, 0.13, 0.60)))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.140, 0.190, 0.275, 0.98), Color(1.0, 0.80, 0.48, 0.70), 3, 24))
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 40)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_result_title = _make_label("Garden Held!", 56, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_result_title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.09, 0.9))
	_result_title.add_theme_constant_override("outline_size", 8)
	column.add_child(_result_title)

	_result_subtitle = _make_label("", 22, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_result_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_result_subtitle)

	var divider := ColorRect.new()
	divider.color = Color(1.0, 0.80, 0.48, 0.35)
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(divider)

	_result_stats = _make_label("", 23, COLOR_BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_result_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_stats.add_theme_constant_override("line_spacing", 8)
	column.add_child(_result_stats)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
	column.add_child(spacer)

	_result_next_button = _make_button("Next Garden \u2192", 25, true)
	_result_next_button.custom_minimum_size = Vector2(380.0, 60.0)
	_result_next_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_next_button.pressed.connect(func() -> void: next_level_pressed.emit())
	column.add_child(_result_next_button)

	_result_retry_button = _make_button("Play Again", 23, true)
	_result_retry_button.custom_minimum_size = Vector2(380.0, 52.0)
	_result_retry_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	column.add_child(_result_retry_button)

	_result_levels_button = _make_button("Choose Another Garden", 23, false)
	_result_levels_button.custom_minimum_size = Vector2(380.0, 52.0)
	_result_levels_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_levels_button.pressed.connect(func() -> void: level_select_pressed.emit())
	column.add_child(_result_levels_button)

	var title_button := _make_button("Back to Title", 23, false)
	title_button.custom_minimum_size = Vector2(380.0, 52.0)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_pressed.emit())
	column.add_child(title_button)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func update_state(sim: BattleSim, selected_card: int, shovel_active: bool, hint_title: String, hint_body: String, targeting_ability: StringName = &"", air_alert: bool = false) -> void:
	if not _built:
		return

	if _lumen_shown != sim.lumen:
		_lumen_shown = sim.lumen
		_lumen_label.text = str(sim.lumen)
		var afford_any: bool = false
		for i in _card_buttons.size():
			var def: FloraDef = _card_buttons[i].flora_def
			if def != null and sim.lumen >= def.cost:
				afford_any = true
				break
		_lumen_label.add_theme_color_override("font_color", COLOR_GOLD if afford_any else COLOR_BONE)

	for i in _card_buttons.size():
		var card: BattleCardButton = _card_buttons[i]
		var def: FloraDef = card.flora_def
		if i < sim.loadout.size() and def != null:
			var cooldown: int = sim.get_card_cooldown_remaining(sim.loadout[i])
			card.update_state(selected_card == i, cooldown, def.recharge_ticks, sim.lumen >= def.cost, air_alert)
		else:
			card.update_state(false, 0, 0, true, air_alert)

	if _shovel_button != null:
		_shovel_button.update_state(shovel_active, 0, 0, true)

	for i in _ability_buttons.size():
		var button: AbilityButton = _ability_buttons[i]
		if i < _ability_names.size():
			var ability: StringName = _ability_names[i]
			var def: Dictionary = sim.get_ability_def(ability)
			var cd: int = sim.get_ability_cooldown_remaining(ability)
			button.update_state(maxi(cd, 0), maxi(int(def.get("cooldown_ticks", 1)), 1), targeting_ability == ability)

	_refresh_wave(sim)
	_refresh_dusk(sim)
	_refresh_boss(sim)

	if _hint_title != null and _hint_title.text != hint_title:
		_hint_title.text = hint_title
		_fit_hint_body()
	if _hint_body != null and _hint_body.text != hint_body:
		_hint_body.text = hint_body
		_fit_hint_body()


## Auto-fits the hint body text: picks the largest font size (20 down to 13)
## whose wrapped height fits the hint panel, so 5-card and 8-card gardens both
## show their whole hint without clipping.
func _fit_hint_body() -> void:
	if _hint_body == null:
		return
	var font: Font = ThemeDB.fallback_font
	var avail_w: float = maxf(_hint_panel_w - 44.0, 120.0)
	var avail_h: float = CARD_H - 40.0 - 8.0
	_hint_fit_body = _hint_body.text
	_hint_fit_width = avail_w
	_hint_fit_size = 20
	if font == null:
		return
	var chosen: int = 13
	for font_size in range(20, 12, -1):
		if _measure_wrapped_height(font, _hint_body.text, avail_w, font_size, 2.0) <= avail_h - 4.0:
			chosen = font_size
			break
	_hint_fit_size = chosen
	_hint_body.add_theme_font_size_override("font_size", chosen)
	if _hint_title != null:
		var title_size: int = 23
		while title_size > 15 and font.get_string_size(_hint_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > avail_w:
			title_size -= 1
		_hint_title.add_theme_font_size_override("font_size", title_size)


## Greedy word-wrap height estimate matching the hint Label (Autowrap Word
## Smart, word spaces, explicit newlines) so the auto-fit is deterministic.
func _measure_wrapped_height(font: Font, text: String, width: float, font_size: int, spacing: float) -> float:
	var line_h: float = font.get_height(font_size)
	var lines: int = 0
	for paragraph in text.split("\n"):
		var words: PackedStringArray = paragraph.split(" ", false)
		if words.is_empty():
			lines += 1
			continue
		var current: String = ""
		var para_lines: int = 1
		for word in words:
			var candidate: String = word if current == "" else current + " " + word
			if current != "" and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				para_lines += 1
				current = word
			else:
				current = candidate
		lines += para_lines
	return float(lines) * line_h + float(maxi(lines - 1, 0)) * spacing


func _refresh_wave(sim: BattleSim) -> void:
	var status: Dictionary = sim.get_wave_status()
	var total: int = int(status.get("total", 0))
	if total <= 0:
		_wave_label.text = ""
		_wave_pips.waves = []
		_wave_pips.visible = false
		return
	_wave_pips.visible = true
	_wave_pips.waves = sim.waves

	# Note: active_index / next_index are 1-based wave numbers; 0 means "none".
	var cleared: int = int(status.get("cleared_count", 0))
	var active: int = int(status.get("active_index", 0))
	var next_index: int = int(status.get("next_index", 0))
	var text: String = ""
	if sim.is_won or sim.is_lost or cleared >= total:
		text = "All waves cleared" if cleared >= total else "Wave %d of %d" % [mini(cleared + 1, total), total]
	elif active > 0 and active <= sim.waves.size():
		var wave: Dictionary = sim.waves[active - 1]
		var remaining: int = int(wave.get("alive", 0)) + int(wave.get("total_spawns", 0)) - int(wave.get("spawned", 0))
		text = "Wave %d of %d  \u00b7  %d remain" % [active, total, remaining]
	elif next_index > 0:
		var seconds: int = int(ceil(SimConstants.ticks_to_seconds(int(status.get("next_in_ticks", 0)))))
		text = "Wave %d of %d  \u00b7  begins in %ds" % [next_index, total, seconds]
	else:
		text = "Wave %d of %d" % [mini(cleared + 1, total), total]
	_wave_label.text = text


func _refresh_dusk(sim: BattleSim) -> void:
	var phase: int = sim.get_dusk_phase()
	var chip_style: StyleBoxFlat = _dusk_chip.get_theme_stylebox("panel") as StyleBoxFlat
	var dot_style: StyleBoxFlat = _dusk_dot.get_theme_stylebox("panel") as StyleBoxFlat
	match phase:
		2:
			_dusk_label.text = "Deep Night"
			if chip_style != null:
				chip_style.border_color = Color(0.62, 0.58, 1.0, 0.72)
			if dot_style != null:
				dot_style.bg_color = Color(0.62, 0.66, 1.0, 1.0)
				dot_style.shadow_color = Color(0.56, 0.60, 1.0, 0.6)
				dot_style.shadow_size = 8
		1:
			_dusk_label.text = "Dusk"
			if chip_style != null:
				chip_style.border_color = Color(1.0, 0.56, 0.52, 0.72)
			if dot_style != null:
				dot_style.bg_color = Color(1.0, 0.56, 0.50, 1.0)
				dot_style.shadow_color = Color(1.0, 0.50, 0.44, 0.55)
				dot_style.shadow_size = 8
		_:
			_dusk_label.text = "Golden Hour"
			if chip_style != null:
				chip_style.border_color = Color(1.0, 0.72, 0.42, 0.50)
			if dot_style != null:
				dot_style.bg_color = Color(1.0, 0.82, 0.46, 1.0)
				dot_style.shadow_size = 0


func _refresh_boss(sim: BattleSim) -> void:
	var boss: SimEnemy = null
	for enemy in sim.enemies:
		if enemy.alive and enemy.behavior == &"charger":
			boss = enemy
			break
	if boss == null:
		if _boss_bar.visible:
			_boss_bar.visible = false
			_root.queue_redraw()
		return
	var def: EnemyDef = sim.get_enemy_def(boss.kind)
	_boss_bar.boss_name = def.display_name if def != null else "The Rootbound Stag"
	_boss_bar.hp = boss.hp
	_boss_bar.max_hp = boss.max_hp
	_boss_bar.phase = boss.boss_phase
	_boss_bar.state = boss.boss_state
	if not _boss_bar.visible:
		_boss_bar.visible = true


func set_result_context(has_next: bool, seconds: float, new_best: bool) -> void:
	_result_has_next = has_next
	_result_seconds = seconds
	_result_new_best = new_best


func set_speed_text(text: String) -> void:
	if _speed_button != null:
		_speed_button.text = text


func set_paused(paused: bool) -> void:
	if not _built:
		return
	if paused:
		_result_overlay.visible = false
	_pause_overlay.visible = paused
	_pause_button.text = "Resume" if paused else "Pause"


func show_result(sim: BattleSim) -> void:
	if not _built:
		return
	_pause_overlay.visible = false
	_pause_button.text = "Pause"
	_result_overlay.visible = true
	var level_name: String = "%s %s \u00b7 %s" % [str(_level_cfg.get("biome", "Hearthgarden")), str(_level_cfg.get("index", "1-1")), str(_level_cfg.get("short_name", ""))]
	if sim.is_won:
		_result_title.text = "Garden Held!"
		_result_title.add_theme_color_override("font_color", COLOR_GOLD)
		_result_subtitle.text = "%s is safe \u2014 for tonight. The Gloam retreats into the trees." % level_name
	else:
		_result_title.text = "The Gloam Took Root"
		_result_title.add_theme_color_override("font_color", COLOR_DANGER)
		_result_subtitle.text = "%s \u2014 a Wardstone broke, and the garden slips into shadow\u2026" % level_name

	var total_time: float = float(sim.won_tick if sim.is_won else sim.current_tick) / float(SimConstants.TICK_RATE)
	var minutes: int = int(total_time) / 60
	var seconds: int = int(total_time) % 60
	var standing: int = sim.flora.size()
	var armed_spent: int = sim.wardstones_triggered_count
	var time_line: String = "Time  \u00b7  %d:%02d" % [minutes, seconds]
	if sim.is_won:
		if _result_new_best:
			time_line += "   \u2605 New best!"
		elif _result_seconds > 0.0:
			time_line += "   (best %d:%02d)" % [int(_result_seconds) / 60, int(_result_seconds) % 60]
	var lines: Array[String] = [
		time_line,
		"Creatures felled  \u00b7  %d of %d" % [sim.enemies_killed, sim.enemies_spawned],
		"Lumen gathered  \u00b7  %d" % sim.lumen_collected_total,
		"Flora standing  \u00b7  %d   (lost %d)" % [standing, sim.flora_lost_count],
		"Wardstones spent  \u00b7  %d of %d" % [armed_spent, SimConstants.GRID_LANES],
	]
	if sim.is_won:
		lines.append("Hearthgarden gardens cleared  \u00b7  %d of %d" % [ProgressStore.total_cleared(), M2Catalog.level_ids().size()])
	_result_stats.text = "\n".join(lines)

	_result_next_button.visible = sim.is_won and _result_has_next
	_result_retry_button.text = "Play Again" if not (sim.is_won and _result_has_next) else "Replay This Garden"
	_result_retry_button.add_theme_font_size_override("font_size", 25 if _result_next_button.visible == false else 23)
	if _result_next_button.visible:
		_apply_primary_style(_result_next_button, true)
		_apply_primary_style(_result_retry_button, false)
	else:
		_apply_primary_style(_result_retry_button, true)


func hide_result() -> void:
	if not _built:
		return
	_result_overlay.visible = false
	_pause_overlay.visible = false
	_pause_button.text = "Pause"
	if _boss_bar != null:
		_boss_bar.visible = false


func toggle_perf() -> bool:
	if _perf_label == null:
		return false
	_perf_label.visible = not _perf_label.visible
	return _perf_label.visible


func set_perf_text(text: String) -> void:
	if _perf_label != null and _perf_label.visible:
		_perf_label.text = text


# ---------------------------------------------------------------------------
# Small widget helpers
# ---------------------------------------------------------------------------

func _on_card_button_pressed(index: int) -> void:
	card_pressed.emit(index)


func _on_ability_button_pressed(index: int) -> void:
	ability_pressed.emit(index)


func _apply_primary_style(button: Button, primary: bool) -> void:
	if primary:
		button.add_theme_stylebox_override("normal", _make_panel_style(Color(1.0, 0.76, 0.48, 1.0), Color(1.0, 0.90, 0.68, 1.0), 2, 14, Color(1.0, 0.66, 0.32, 0.30), 12))
		button.add_theme_stylebox_override("hover", _make_panel_style(Color(1.0, 0.84, 0.58, 1.0), Color(1.0, 0.96, 0.82, 1.0), 2, 14, Color(1.0, 0.70, 0.36, 0.50), 18))
		button.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.90, 0.66, 0.40, 1.0), Color(1.0, 0.84, 0.56, 1.0), 2, 14))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, Color(0.075, 0.070, 0.110, 1.0))
	else:
		button.add_theme_stylebox_override("normal", _make_panel_style(Color(0.155, 0.205, 0.300, 0.97), Color(0.56, 0.94, 0.78, 0.45), 2, 12))
		button.add_theme_stylebox_override("hover", _make_panel_style(Color(0.195, 0.250, 0.360, 0.98), Color(0.56, 0.94, 0.78, 0.85), 2, 12))
		button.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.115, 0.160, 0.240, 0.99), Color(1.0, 0.76, 0.48, 0.90), 2, 12))
		button.add_theme_color_override("font_color", COLOR_BONE)
		button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.88, 1.0))
		button.add_theme_color_override("font_pressed_color", COLOR_AMBER)


func _make_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String, font_size: int, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_apply_primary_style(button, primary)
	return button


func _make_veil(color: Color) -> ColorRect:
	var veil := ColorRect.new()
	veil.color = color
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	return veil


func _make_panel_style(bg: Color, border: Color, border_width: int, radius: int, shadow: Color = Color(0, 0, 0, 0), shadow_size: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	if shadow_size > 0:
		style.shadow_color = shadow
		style.shadow_size = shadow_size
		style.shadow_offset = Vector2(0.0, 3.0)
	return style
