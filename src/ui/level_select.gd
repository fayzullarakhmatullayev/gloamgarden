extends Control
## Hearthgarden garden select (Act I).
##
## Shows the six Hearthgarden gardens as illustrated cards in a 3 x 2 grid:
## index, time-of-day label, name, blurb, flora loadout portraits, Gloam
## roster portraits, terrain chips, and the local clear status / best time
## from ProgressStore. Choosing a card hands the level id to BattleLaunch and
## enters the battle scene.

const TITLE_SCENE: String = "res://src/ui/main_menu.tscn"
const BATTLE_SCENE: String = "res://src/battle/battle.tscn"
const MENU_BACKGROUND_SHADER: Shader = preload("res://src/vfx/shaders/menu_background.gdshader")

const COLOR_TEXT := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED := Color(0.72, 0.74, 0.86, 0.94)
const COLOR_TEAL := Color(0.56, 0.94, 0.78, 1.0)
const COLOR_AMBER := Color(1.0, 0.76, 0.48, 1.0)

const TERRAIN_LABELS: Dictionary = {
	SimGrid.Terrain.STONE: "Stone",
	SimGrid.Terrain.POND: "Pond",
	SimGrid.Terrain.SHADE: "Shade",
	SimGrid.Terrain.HIGH_GROUND: "High Ground",
}


## One selectable garden card, drawn entirely in `_draw`.
class LevelCard extends Button:
	const C_TEXT := Color(0.96, 0.93, 0.86, 1.0)
	const C_MUTED := Color(0.72, 0.74, 0.86, 0.94)
	const C_TEAL := Color(0.56, 0.94, 0.78, 1.0)
	const C_DARK := Color(0.075, 0.070, 0.110, 1.0)

	var level_id: StringName = &""
	var cfg: Dictionary = {}
	var flora_kinds: Array[StringName] = []
	var enemy_kinds: Array[StringName] = []
	var terrain_chips: Array[String] = []
	var wave_count: int = 0
	var flora_names: Dictionary = {}
	var enemy_names: Dictionary = {}
	var cleared: bool = false
	var best_seconds: float = -1.0
	var accent: Color = Color(1.0, 0.80, 0.46, 1.0)

	var _hover: float = 0.0
	var _hover_target: float = 0.0
	var _t: float = 0.0
	var _sb_body: StyleBoxFlat
	var _sb_hover: StyleBoxFlat
	var _sb_shadow: StyleBoxFlat
	var _sb_medal: StyleBoxFlat
	var _sb_medal_enemy: StyleBoxFlat
	var _sb_chip: StyleBoxFlat
	var _sb_badge: StyleBoxFlat
	var _sb_clear: StyleBoxFlat
	var _sb_open: StyleBoxFlat

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		pivot_offset = Vector2(280.0, 320.0)
		var empty := StyleBoxEmpty.new()
		for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state_name, empty)
		_sb_shadow = StyleBoxFlat.new()
		_sb_shadow.bg_color = Color(0.0, 0.0, 0.0, 0.30)
		_sb_shadow.set_corner_radius_all(26)
		_sb_shadow.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
		_sb_shadow.shadow_size = 18
		_sb_shadow.shadow_offset = Vector2(0.0, 8.0)
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
		focus_entered.connect(_on_focus_entered)
		focus_exited.connect(_on_focus_exited)

	func configure(id: StringName, level_cfg: Dictionary, accent_color: Color) -> void:
		level_id = id
		cfg = level_cfg
		accent = accent_color
		var loadout: Array = level_cfg.get("loadout", [])
		for raw_kind in loadout:
			flora_kinds.append(StringName(raw_kind))
		var fdefs: Dictionary = level_cfg.get("flora_defs", {})
		for raw_kind in loadout:
			var kind: StringName = StringName(raw_kind)
			var def: FloraDef = fdefs.get(kind, null) as FloraDef
			flora_names[kind] = def.display_name if def != null else String(kind).capitalize()
		var edefs: Dictionary = level_cfg.get("enemy_defs", {})
		var waves: Array = level_cfg.get("waves", [])
		wave_count = waves.size()
		for wave_raw in waves:
			var wave: Dictionary = wave_raw
			for spawn_raw in wave.get("spawns", []):
				var spawn: Dictionary = spawn_raw
				var kind: StringName = StringName(spawn.get("kind", &""))
				if kind != &"" and not enemy_kinds.has(kind):
					enemy_kinds.append(kind)
		for kind in enemy_kinds:
			var def: EnemyDef = edefs.get(kind, null) as EnemyDef
			enemy_names[kind] = def.display_name if def != null else String(kind).capitalize()
		# Terrain chips: every non-loam terrain that appears in the grid.
		var counts: Dictionary = {}
		var rows: Array = level_cfg.get("terrain_rows", [])
		for row_raw in rows:
			var row: String = str(row_raw)
			for i in row.length():
				var terrain: int = SimGrid.terrain_from_char(row[i])
				if terrain > 0:
					counts[terrain] = int(counts.get(terrain, 0)) + 1
		for terrain in [SimGrid.Terrain.STONE, SimGrid.Terrain.POND, SimGrid.Terrain.SHADE, SimGrid.Terrain.HIGH_GROUND]:
			if counts.has(terrain):
				terrain_chips.append("%s \u00d7%d" % [str(TERRAIN_LABELS.get(terrain, "?")), int(counts[terrain])])
		cleared = ProgressStore.is_cleared(id)
		best_seconds = ProgressStore.get_best_seconds(id)
		_sb_body = _make_box(Color(0.135, 0.185, 0.275, 0.97), Color(accent.r, accent.g, accent.b, 0.34), 2, 24)
		_sb_hover = _make_box(Color(0.190, 0.250, 0.360, 0.98), Color(accent.r, accent.g, accent.b, 0.95), 3, 24, Color(accent.r, accent.g, accent.b, 0.22), 16)
		_sb_medal = _make_box(Color(accent.r, accent.g, accent.b, 0.18), Color(accent.r, accent.g, accent.b, 0.50), 2, 16)
		_sb_medal_enemy = _make_box(Color(1.0, 0.56, 0.50, 0.18), Color(1.0, 0.56, 0.50, 0.46), 2, 16)
		_sb_chip = _make_box(Color(0.205, 0.260, 0.375, 0.95), Color(0.60, 0.66, 0.86, 0.40), 1, 10)
		_sb_badge = _make_box(accent, Color(1.0, 0.97, 0.88, 0.85), 1, 12)
		_sb_clear = _make_box(Color(0.56, 0.94, 0.78, 0.16), Color(0.56, 0.94, 0.78, 0.72), 2, 12)
		_sb_open = _make_box(Color(0.265, 0.285, 0.430, 0.82), Color(0.62, 0.64, 0.80, 0.36), 1, 12)
		tooltip_text = "Enter %s" % str(level_cfg.get("name", "garden"))
		queue_redraw()

	func _make_box(bg: Color, border: Color, width: int, radius: int, shadow: Color = Color(0, 0, 0, 0), shadow_size: int = 0) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		if shadow_size > 0:
			style.shadow_color = shadow
			style.shadow_size = shadow_size
			style.shadow_offset = Vector2(0.0, 4.0)
		return style

	func _on_mouse_entered() -> void:
		_hover_target = 1.0
		Audio.ui(self, &"ui_hover", -9.0)

	func _on_mouse_exited() -> void:
		_hover_target = 0.0

	func _on_focus_entered() -> void:
		_hover_target = 1.0

	func _on_focus_exited() -> void:
		if not is_hovered():
			_hover_target = 0.0

	func _process(delta: float) -> void:
		_t += delta
		_hover = move_toward(_hover, _hover_target, delta * 7.0)
		if size.x > 0.0 and size.y > 0.0:
			pivot_offset = size * 0.5
		if _hover > 0.0 or _hover_target > 0.0 or visible:
			scale = Vector2.ONE * (1.0 + 0.022 * ease(_hover, 0.4))
			queue_redraw()

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		var w: float = size.x
		var h: float = size.y
		# Two layouts share one card: a tall single-row card (>= 560 px) and a
		# compact card for the 3 x 2 grid. The compact layout is used by the
		# level select; tests and small screens scale the same numbers.
		var compact: bool = h < 560.0
		var lift: float = -6.0 * ease(_hover, 0.4)
		var origin := Vector2(0.0, lift)
		draw_style_box(_sb_shadow, Rect2(Vector2(0.0, 4.0), size))
		draw_style_box(_sb_body, Rect2(origin, size))
		if _hover > 0.01:
			draw_style_box(_sb_hover, Rect2(origin, size))
		# Top accent ribbon.
		draw_rect(Rect2(origin + Vector2(30.0, 0.0), Vector2(w - 60.0, 4.0)), Color(accent.r, accent.g, accent.b, 0.55 + 0.35 * _hover))

		var left: float = 26.0 if compact else 32.0
		var inner_w: float = w - left * 2.0
		var y_badge: float = 16.0 if compact else 26.0
		var badge_h: float = 36.0 if compact else 42.0
		var badge_font: int = 22 if compact else 26
		var y_status: float = 20.0 if compact else 34.0
		var status_font: int = 15 if compact else 16
		var status_h: float = 26.0 if compact else 28.0
		var y_title: float = 86.0 if compact else 122.0
		var title_font: int = 30 if compact else 38
		var y_blurb: float = 102.0 if compact else 160.0
		var blurb_font: int = 15 if compact else 19
		var blurb_lines: int = 3
		var y_flora_cap: float = 168.0 if compact else 276.0
		var flora_size: float = 50.0 if compact else 66.0
		var y_gloam_cap: float = 242.0 if compact else 398.0
		var gloam_size: float = 44.0 if compact else 58.0
		var y_terrain: float = 316.0 if compact else 488.0
		var chip_h: float = 24.0 if compact else 26.0
		var chip_font: int = 14 if compact else 16
		var y_div: float = 334.0 if compact else 530.0
		var y_footer: float = h - 20.0 if compact else 584.0
		var footer_font: int = 19 if compact else 22

		# Index badge + time-of-day chip + status pill.
		var badge_rect: Rect2 = Rect2(origin + Vector2(left, y_badge), Vector2(74.0 if compact else 82.0, badge_h))
		draw_style_box(_sb_badge, badge_rect)
		var idx: String = str(cfg.get("index", "1-1"))
		var idx_w: float = font.get_string_size(idx, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_font).x
		draw_string(font, badge_rect.position + Vector2((badge_rect.size.x - idx_w) * 0.5, badge_h - 10.0), idx, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_font, C_DARK)

		var time_label: String = str(cfg.get("time_label", ""))
		if time_label != "":
			var chip_x: float = left + badge_rect.size.x + 10.0
			var tw: float = font.get_string_size(time_label, HORIZONTAL_ALIGNMENT_LEFT, -1, status_font).x + 34.0
			var chip_rect: Rect2 = Rect2(origin + Vector2(chip_x, y_status), Vector2(tw, status_h))
			draw_style_box(_sb_chip, chip_rect)
			draw_circle(chip_rect.position + Vector2(14.0, status_h * 0.5), 5.0, Color(accent.r, accent.g, accent.b, 0.95))
			draw_string(font, chip_rect.position + Vector2(24.0, status_h * 0.5 + 5.0), time_label, HORIZONTAL_ALIGNMENT_LEFT, -1, status_font, Color(0.90, 0.92, 0.98, 1.0))

		var status_text: String = "HELD" if cleared else "OPEN"
		var status_w: float = font.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, status_font).x + 28.0
		var status_rect: Rect2 = Rect2(origin + Vector2(w - left - status_w, y_status), Vector2(status_w, status_h))
		draw_style_box(_sb_clear if cleared else _sb_open, status_rect)
		draw_string(font, status_rect.position + Vector2(14.0, status_h - 8.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, status_font, C_TEAL if cleared else C_MUTED)

		# Title + blurb.
		draw_string(font, origin + Vector2(left, y_title), str(cfg.get("short_name", "Garden")), HORIZONTAL_ALIGNMENT_LEFT, inner_w, title_font, C_TEXT)
		var blurb: String = str(cfg.get("blurb", ""))
		draw_multiline_string(font, origin + Vector2(left, y_blurb), blurb, HORIZONTAL_ALIGNMENT_LEFT, inner_w, blurb_font, blurb_lines, C_MUTED)

		# Flora portraits.
		_draw_caption(font, origin + Vector2(left, y_flora_cap), "FLORA  \u00b7  %d CARDS" % flora_kinds.size(), accent, 13 if compact else 14)
		_draw_portraits(origin + Vector2(left, y_flora_cap + 8.0), inner_w, flora_kinds, flora_size, _sb_medal, Color(1, 1, 1, 1), true)

		# Gloam roster.
		_draw_caption(font, origin + Vector2(left, y_gloam_cap), "GLOAM  \u00b7  %d WAVES  \u00b7  %d KINDS" % [wave_count, enemy_kinds.size()], Color(1.0, 0.66, 0.60, 1.0), 13 if compact else 14)
		_draw_portraits(origin + Vector2(left, y_gloam_cap + 8.0), inner_w, enemy_kinds, gloam_size, _sb_medal_enemy, Color(1.0, 0.90, 0.92, 1.0), false)

		# Terrain chips.
		draw_string(font, origin + Vector2(left, y_terrain), "TERRAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if compact else 14, Color(0.66, 0.70, 0.86, 0.9))
		var cx: float = left + (70.0 if compact else 84.0)
		for chip in terrain_chips:
			var cw: float = font.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, chip_font).x + 20.0
			if cx + cw > w - left:
				break
			var chip_rect: Rect2 = Rect2(origin + Vector2(cx, y_terrain - chip_h + 3.0), Vector2(cw, chip_h))
			draw_style_box(_sb_chip, chip_rect)
			draw_string(font, chip_rect.position + Vector2(10.0, chip_h - 7.0), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, chip_font, Color(0.86, 0.88, 0.95, 1.0))
			cx += cw + 6.0

		# Divider + footer.
		draw_line(origin + Vector2(left, y_div), origin + Vector2(w - left, y_div), Color(1.0, 1.0, 1.0, 0.12), 2.0)
		var footer_text: String = ""
		var footer_color: Color = C_MUTED
		if cleared and best_seconds >= 0.0:
			footer_text = "\u2605  Held  \u00b7  best %d:%02d" % [int(best_seconds) / 60, int(best_seconds) % 60]
			footer_color = C_TEAL
		elif cleared:
			footer_text = "\u2605  Held"
			footer_color = C_TEAL
		else:
			footer_text = "Not yet held"
			footer_color = Color(1.0, 0.80, 0.52, 0.95)
		draw_string(font, origin + Vector2(left, y_footer), footer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, footer_font, footer_color)
		var enter_text: String = "Enter Garden  \u2192"
		var ew: float = font.get_string_size(enter_text, HORIZONTAL_ALIGNMENT_LEFT, -1, footer_font).x
		draw_string(font, origin + Vector2(w - left - ew + 4.0 * ease(_hover, 0.4), y_footer), enter_text, HORIZONTAL_ALIGNMENT_LEFT, -1, footer_font, Color(accent.r, accent.g, accent.b, 0.75 + 0.25 * _hover))

	func _draw_caption(font: Font, pos: Vector2, text: String, color: Color, font_size: int = 14) -> void:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color.r, color.g, color.b, 0.92))

	func _draw_portraits(origin: Vector2, inner_w: float, kinds: Array[StringName], max_size: float, medal_box: StyleBoxFlat, tint: Color, flora: bool) -> void:
		var n: int = kinds.size()
		if n <= 0:
			return
		var slot: float = inner_w / float(n)
		var icon: float = minf(max_size, slot - 6.0)
		var cy: float = origin.y + max_size * 0.5
		var bob_amp: float = 2.5 if flora else 1.6
		for i in n:
			var kind: StringName = kinds[i]
			var cx: float = origin.x + slot * (float(i) + 0.5)
			var bob: float = sin(_t * 1.6 + float(i) * 1.1 + (0.0 if flora else 2.0)) * bob_amp
			var medal: Rect2 = Rect2(cx - max_size * 0.5, cy - max_size * 0.5, max_size, max_size)
			draw_style_box(medal_box, medal)
			var tex: Texture2D = ArtLibrary.flora_texture(kind) if flora else ArtLibrary.enemy_texture(kind)
			if tex != null:
				var size: float = icon * 1.10
				draw_texture_rect(tex, Rect2(cx - size * 0.5, cy - size * 0.5 - icon * 0.04 + bob, size, size), false, tint)


var _cards: Array[LevelCard] = []
var _progress_label: Label
var _back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_content()
	Audio.music(self, true)


func _build_background() -> void:
	var background := ColorRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = MENU_BACKGROUND_SHADER
	background.material = material
	add_child(background)

	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0.05, 0.08, 0.16, 0.16)
	add_child(veil)


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var kicker := _make_label("HEARTHGARDEN  \u00b7  ACT I", 19, COLOR_TEAL, true)
	kicker.add_theme_constant_override("outline_size", 6)
	kicker.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.9))
	column.add_child(kicker)

	var title := _make_label("Choose Your Garden", 50, COLOR_TEXT, true)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0.055, 0.035, 0.11, 0.92))
	column.add_child(title)

	_progress_label = _make_label("", 21, COLOR_MUTED, true)
	_progress_label.add_theme_constant_override("outline_size", 6)
	_progress_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	column.add_child(_progress_label)
	_refresh_progress()

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	var cards_center := CenterContainer.new()
	cards_center.name = "CardsCenter"
	cards_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(cards_center)

	var cards_grid := GridContainer.new()
	cards_grid.name = "Cards"
	cards_grid.columns = 3
	cards_grid.add_theme_constant_override("h_separation", 22)
	cards_grid.add_theme_constant_override("v_separation", 16)
	cards_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cards_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cards_center.add_child(cards_grid)

	for id in M2Catalog.level_ids():
		var cfg: Dictionary = M2Catalog.level(id)
		var card := LevelCard.new()
		card.name = "Card_%s" % String(id)
		card.custom_minimum_size = Vector2(576.0, 388.0)
		card.configure(id, cfg, M2Catalog.LEVEL_ACCENTS.get(id, COLOR_AMBER))
		card.pressed.connect(_on_card_pressed.bind(id))
		cards_grid.add_child(card)
		_cards.append(card)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(footer)

	_back_button = _make_button("Back to Title", 21, false)
	_back_button.name = "BackButton"
	_back_button.custom_minimum_size = Vector2(220.0, 50.0)
	_back_button.pressed.connect(_on_back_pressed)
	footer.add_child(_back_button)

	var hint := _make_label("Click a garden or use the arrow keys and Enter  \u00b7  Esc to go back", 18, Color(0.68, 0.71, 0.84, 0.85), true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)


func _refresh_progress() -> void:
	var total: int = M2Catalog.level_ids().size()
	var cleared: int = 0
	for id in M2Catalog.level_ids():
		if ProgressStore.is_cleared(id):
			cleared += 1
	if cleared <= 0:
		_progress_label.text = "Six nights stand between the Gloam and the Heartwood. None held yet."
	else:
		_progress_label.text = "%d of %d gardens held. The Gloam remembers every lane you keep." % [cleared, total]


func _make_label(text: String, font_size: int, color: Color, centered: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if centered else Control.SIZE_EXPAND_FILL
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
	if primary:
		button.add_theme_stylebox_override("normal", _button_style(Color(1.0, 0.76, 0.48, 1.0), Color(1.0, 0.90, 0.68, 1.0)))
		button.add_theme_stylebox_override("hover", _button_style(Color(1.0, 0.85, 0.60, 1.0), Color(1.0, 0.96, 0.84, 1.0)))
		button.add_theme_stylebox_override("pressed", _button_style(Color(0.90, 0.66, 0.40, 1.0), Color(1.0, 0.84, 0.56, 1.0)))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, Color(0.075, 0.070, 0.110, 1.0))
	else:
		button.add_theme_stylebox_override("normal", _button_style(Color(0.09, 0.12, 0.22, 0.88), Color(0.56, 0.94, 0.78, 0.45)))
		button.add_theme_stylebox_override("hover", _button_style(Color(0.13, 0.18, 0.31, 0.95), Color(0.56, 0.94, 0.78, 0.9)))
		button.add_theme_stylebox_override("pressed", _button_style(Color(0.07, 0.10, 0.18, 0.98), Color(1.0, 0.76, 0.48, 0.9)))
		button.add_theme_color_override("font_color", COLOR_TEXT)
		button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		button.add_theme_color_override("font_pressed_color", COLOR_AMBER)
	button.mouse_entered.connect(func() -> void: Audio.ui(self, &"ui_hover", -9.0))
	return button


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_card_pressed(level_id: StringName) -> void:
	Audio.ui(self, &"ui_start", -2.0)
	BattleLaunch.launch(level_id)
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_back_pressed() -> void:
	Audio.ui(self, &"ui_back", -3.0)
	get_tree().change_scene_to_file(TITLE_SCENE)
