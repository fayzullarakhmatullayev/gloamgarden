class_name BattleHud
extends CanvasLayer
## Greybox battle HUD built entirely in code.
##
## Layout is anchored so it works at the base 1920x1080 logical size and
## stretches gracefully at other aspect ratios: top status bar (Lumen, wave
## tracker, speed, pause), bottom garden bar (flora cards, shovel, hints), and
## the pause / result overlays. Presentation-only: emits intent signals that
## the battle controller turns into simulation commands or scene changes.

signal card_pressed(index: int)
signal shovel_pressed
signal speed_pressed
signal pause_pressed
signal resume_pressed
signal retry_pressed
signal title_pressed

const COLOR_BONE: Color = Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED: Color = Color(0.66, 0.69, 0.82, 1.0)
const COLOR_GOLD: Color = Color(1.0, 0.82, 0.46, 1.0)
const COLOR_AMBER: Color = Color(1.0, 0.76, 0.48, 1.0)
const COLOR_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)
const COLOR_DANGER: Color = Color(1.0, 0.52, 0.44, 1.0)

const CARD_W: float = 204.0
const CARD_H: float = 178.0
const CARD_START_X: float = 28.0
const CARD_GAP: float = 12.0
const BAR_CONTROL_Y: float = 30.0
const SHOVEL_W: float = 136.0
const HINT_LEFT: float = 1064.0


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
		_sb_pending = _make_pip(Color(0.15, 0.18, 0.29, 0.92), Color(0.40, 0.44, 0.60, 0.65))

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


var _built: bool = false
var _root: Control
var _lumen_label: Label
var _lumen_dot: Panel
var _wave_label: Label
var _wave_pips: WavePips
var _speed_button: Button
var _pause_button: Button
var _card_buttons: Array[BattleCardButton] = []
var _shovel_button: BattleCardButton
var _hint_title: Label
var _hint_body: Label
var _perf_label: Label
var _pause_overlay: Control
var _result_overlay: Control
var _result_title: Label
var _result_subtitle: Label
var _result_stats: Label
var _result_retry_button: Button
var _lumen_shown: int = -1


# ---------------------------------------------------------------------------
# Construction
# ---------------------------------------------------------------------------

func build(sim: BattleSim) -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "HudRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_build_top_bar()
	_build_bottom_bar(sim)
	_build_perf_label()
	_build_pause_overlay()
	_build_result_overlay()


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

	var bg := Panel.new()
	bg.name = "TopBarBackdrop"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.040, 0.050, 0.110, 0.94)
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
	pill_style.bg_color = Color(0.085, 0.100, 0.175, 0.96)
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

	# Wave readout (top-centre).
	_wave_label = _make_label("Wave 1 of 4", 24, COLOR_BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_wave_label.anchor_left = 0.5
	_wave_label.anchor_right = 0.5
	_wave_label.anchor_top = 0.0
	_wave_label.anchor_bottom = 0.0
	_wave_label.offset_left = -280.0
	_wave_label.offset_right = 280.0
	_wave_label.offset_top = 10.0
	_wave_label.offset_bottom = 42.0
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
	_wave_pips.offset_top = 46.0
	_wave_pips.offset_bottom = 72.0
	bar.add_child(_wave_pips)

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

	var bg := Panel.new()
	bg.name = "BottomBarBackdrop"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.040, 0.050, 0.110, 0.95)
	bg_style.border_color = Color(0.56, 0.94, 0.78, 0.26)
	bg_style.border_width_top = 2
	bg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	bg_style.shadow_size = 14
	bg_style.shadow_offset = Vector2(0.0, -3.0)
	bg.add_theme_stylebox_override("panel", bg_style)
	bar.add_child(bg)

	var loadout: Array[StringName] = sim.loadout
	for i in loadout.size():
		var kind: StringName = loadout[i]
		var def: FloraDef = sim.get_flora_def(kind)
		var card := BattleCardButton.new()
		card.name = "Card%d" % (i + 1)
		card.position = Vector2(CARD_START_X + float(i) * (CARD_W + CARD_GAP), BAR_CONTROL_Y)
		card.size = Vector2(CARD_W, CARD_H)
		card.custom_minimum_size = Vector2(CARD_W, CARD_H)
		card.configure(def, str(i + 1))
		card.pressed.connect(_on_card_button_pressed.bind(i))
		bar.add_child(card)
		_card_buttons.append(card)

	_shovel_button = BattleCardButton.new()
	_shovel_button.name = "ShovelButton"
	var shovel_x: float = CARD_START_X + float(loadout.size()) * (CARD_W + CARD_GAP) + 8.0
	_shovel_button.position = Vector2(shovel_x, BAR_CONTROL_Y)
	_shovel_button.size = Vector2(SHOVEL_W, CARD_H)
	_shovel_button.custom_minimum_size = Vector2(SHOVEL_W, CARD_H)
	_shovel_button.configure_shovel("X")
	_shovel_button.pressed.connect(func() -> void: shovel_pressed.emit())
	bar.add_child(_shovel_button)

	# Contextual hint panel to the right of the cards.
	var hint := Panel.new()
	hint.name = "HintPanel"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.0
	hint.anchor_top = 0.0
	hint.anchor_right = 1.0
	hint.anchor_bottom = 0.0
	hint.offset_left = HINT_LEFT
	hint.offset_top = BAR_CONTROL_Y
	hint.offset_right = -28.0
	hint.offset_bottom = BAR_CONTROL_Y + CARD_H
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = Color(0.065, 0.085, 0.150, 0.92)
	hint_style.border_color = Color(0.56, 0.94, 0.78, 0.24)
	hint_style.set_border_width_all(2)
	hint_style.set_corner_radius_all(14)
	hint.add_theme_stylebox_override("panel", hint_style)
	bar.add_child(hint)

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
	_hint_title.offset_top = 14.0
	_hint_title.offset_bottom = 44.0
	_hint_title.clip_text = true
	hint.add_child(_hint_title)

	_hint_body = _make_label("", 20, Color(0.86, 0.87, 0.93, 1.0))
	_hint_body.anchor_left = 0.0
	_hint_body.anchor_right = 1.0
	_hint_body.anchor_top = 0.0
	_hint_body.anchor_bottom = 1.0
	_hint_body.offset_left = 24.0
	_hint_body.offset_right = -20.0
	_hint_body.offset_top = 46.0
	_hint_body.offset_bottom = -12.0
	_hint_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_body.add_theme_constant_override("line_spacing", 4)
	hint.add_child(_hint_body)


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

	_pause_overlay.add_child(_make_veil(Color(0.020, 0.028, 0.070, 0.74)))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.060, 0.075, 0.140, 0.98), Color(0.56, 0.94, 0.78, 0.50), 3, 22))
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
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

	var title_button := _make_button("Back to Title", 23, false)
	title_button.custom_minimum_size = Vector2(340.0, 54.0)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_pressed.emit())
	column.add_child(title_button)

	var spacer_bottom := Control.new()
	spacer_bottom.custom_minimum_size = Vector2(0.0, 6.0)
	column.add_child(spacer_bottom)

	var keys := _make_label(
		"1\u20134  Plant card   \u00b7   X  Shovel   \u00b7   Right-click  Cancel tool\nTab  Speed   \u00b7   Esc  Pause   \u00b7   F3  Performance overlay\nClick the glowing Lumen motes to gather them.",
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

	_result_overlay.add_child(_make_veil(Color(0.020, 0.028, 0.070, 0.78)))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.060, 0.075, 0.140, 0.98), Color(1.0, 0.80, 0.48, 0.55), 3, 24))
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

	_result_retry_button = _make_button("Play Again", 25, true)
	_result_retry_button.custom_minimum_size = Vector2(360.0, 60.0)
	_result_retry_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	column.add_child(_result_retry_button)

	var title_button := _make_button("Back to Title", 23, false)
	title_button.custom_minimum_size = Vector2(360.0, 54.0)
	title_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_button.pressed.connect(func() -> void: title_pressed.emit())
	column.add_child(title_button)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func update_state(sim: BattleSim, selected_card: int, shovel_active: bool, hint_title: String, hint_body: String) -> void:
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
			card.update_state(selected_card == i, cooldown, def.recharge_ticks, sim.lumen >= def.cost)
		else:
			card.update_state(false, 0, 0, true)

	if _shovel_button != null:
		_shovel_button.update_state(shovel_active, 0, 0, true)

	_refresh_wave(sim)

	if _hint_title.text != hint_title:
		_hint_title.text = hint_title
	if _hint_body.text != hint_body:
		_hint_body.text = hint_body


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
	if sim.is_won:
		_result_title.text = "Garden Held!"
		_result_title.add_theme_color_override("font_color", COLOR_GOLD)
		_result_subtitle.text = "The Gloam retreats into the trees. Hearthgarden is safe \u2014 for tonight."
	else:
		_result_title.text = "The Gloam Took Root"
		_result_title.add_theme_color_override("font_color", COLOR_DANGER)
		_result_subtitle.text = "A lane was breached, and the garden slips into shadow\u2026"

	var total_time: float = SimConstants.ticks_to_seconds(sim.current_tick)
	var minutes: int = int(total_time) / 60
	var seconds: int = int(total_time) % 60
	var standing: int = sim.flora.size()
	var armed_spent: int = sim.wardstones_triggered_count
	var lines: Array[String] = [
		"Time  \u00b7  %d:%02d" % [minutes, seconds],
		"Creatures felled  \u00b7  %d of %d" % [sim.enemies_killed, sim.enemies_spawned],
		"Lumen gathered  \u00b7  %d" % sim.lumen_collected_total,
		"Flora standing  \u00b7  %d   (lost %d)" % [standing, sim.flora_lost_count],
		"Wardstones spent  \u00b7  %d of %d" % [armed_spent, SimConstants.GRID_LANES],
	]
	_result_stats.text = "\n".join(lines)


func hide_result() -> void:
	if not _built:
		return
	_result_overlay.visible = false
	_pause_overlay.visible = false
	_pause_button.text = "Pause"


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
	if primary:
		button.add_theme_stylebox_override("normal", _make_panel_style(Color(1.0, 0.76, 0.48, 1.0), Color(1.0, 0.90, 0.68, 1.0), 2, 14, Color(1.0, 0.66, 0.32, 0.30), 12))
		button.add_theme_stylebox_override("hover", _make_panel_style(Color(1.0, 0.84, 0.58, 1.0), Color(1.0, 0.96, 0.82, 1.0), 2, 14, Color(1.0, 0.70, 0.36, 0.50), 18))
		button.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.90, 0.66, 0.40, 1.0), Color(1.0, 0.84, 0.56, 1.0), 2, 14))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, Color(0.075, 0.070, 0.110, 1.0))
	else:
		button.add_theme_stylebox_override("normal", _make_panel_style(Color(0.095, 0.120, 0.205, 0.96), Color(0.56, 0.94, 0.78, 0.45), 2, 12))
		button.add_theme_stylebox_override("hover", _make_panel_style(Color(0.130, 0.165, 0.270, 0.98), Color(0.56, 0.94, 0.78, 0.85), 2, 12))
		button.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.070, 0.090, 0.155, 0.99), Color(1.0, 0.76, 0.48, 0.90), 2, 12))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_color_override("font_color", COLOR_BONE)
		button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.88, 1.0))
		button.add_theme_color_override("font_pressed_color", COLOR_AMBER)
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
