extends Control
## Pre-battle briefing (PLAN.md §2.10).
##
## Sits between the garden select and the battle for slice level `level_id`
## (taken from BattleLaunch). Two jobs:
##   1. The 6-slot loadout: the player starts with LOADOUT_SLOTS empty slots
##      and fills them from the garden's unlocked selection ("card_pool").
##      Click a flora to drop it into the next empty slot; click a filled slot
##      (or a chosen flora) to take it out again. "Recommended" auto-fills the
##      garden's recommended six. "Start Battle" unlocks once all six slots
##      hold distinct pool flora (`M2Catalog.loadout_rejection` == &"").
##   2. The enemy preview: every Gloam kind that can appear in this garden,
##      generated from the level's wave data via `M2Catalog.enemy_preview` —
##      portrait, name, threat badges and a one-line answer cue.
##
## The chosen six are handed to the battle through BattleLaunch.launch(id, six)
## and become the battle's card bar on hotkeys 1-6.

const TITLE_SCENE: String = "res://src/ui/main_menu.tscn"
const LEVEL_SELECT_SCENE: String = "res://src/ui/level_select.tscn"
const BATTLE_SCENE: String = "res://src/battle/battle.tscn"
const MENU_BACKGROUND_SHADER: Shader = preload("res://src/vfx/shaders/menu_background.gdshader")

const COLOR_TEXT := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED := Color(0.72, 0.74, 0.86, 0.94)
const COLOR_TEAL := Color(0.56, 0.94, 0.78, 1.0)
const COLOR_AMBER := Color(1.0, 0.76, 0.48, 1.0)
const COLOR_WARN := Color(1.0, 0.66, 0.56, 1.0)

const HINT_DEFAULT: String = "Click a flora to fill the next empty slot  \u00b7  click a filled slot to remove it  \u00b7  R recommended  \u00b7  Enter start  \u00b7  Esc back"


## One of the six loadout slots. Empty slots show "Empty slot"; filled slots
## show the flora's portrait, cost and role tag, and can be clicked to remove.
class SlotCard extends Button:
	const C_TEXT := Color(0.96, 0.93, 0.86, 1.0)
	const C_MUTED := Color(0.72, 0.74, 0.86, 0.94)
	const C_DARK := Color(0.075, 0.070, 0.110, 1.0)
	const C_GOLD := Color(1.0, 0.82, 0.46, 1.0)

	var slot_index: int = 0
	var flora_def: FloraDef = null
	var accent: Color = Color(1.0, 0.80, 0.46, 1.0)
	var hovered: bool = false

	var _t: float = 0.0
	var _sb_empty: StyleBoxFlat
	var _sb_empty_hover: StyleBoxFlat
	var _sb_filled: StyleBoxFlat
	var _sb_filled_hover: StyleBoxFlat
	var _sb_badge_filled: StyleBoxFlat
	var _sb_badge_empty: StyleBoxFlat
	var _sb_cost: StyleBoxFlat

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		var empty := StyleBoxEmpty.new()
		for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state_name, empty)
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)

	func configure(index: int, accent_color: Color) -> void:
		slot_index = index
		accent = accent_color
		_sb_empty = _make_box(Color(0.095, 0.125, 0.215, 0.72), Color(0.62, 0.68, 0.88, 0.36), 2, 20)
		_sb_empty_hover = _make_box(Color(0.125, 0.160, 0.265, 0.82), Color(0.62, 0.68, 0.88, 0.6), 2, 20)
		_sb_filled = _make_box(Color(0.145, 0.195, 0.295, 0.97), Color(accent.r, accent.g, accent.b, 0.62), 2, 20, Color(0.0, 0.0, 0.0, 0.35), 14)
		_sb_filled_hover = _make_box(Color(0.190, 0.245, 0.355, 0.99), Color(1.0, 0.76, 0.48, 0.95), 3, 20, Color(1.0, 0.72, 0.40, 0.24), 16)
		_sb_badge_filled = _make_box(accent, Color(1.0, 0.97, 0.88, 0.85), 1, 10)
		_sb_badge_empty = _make_box(Color(0.14, 0.175, 0.27, 0.94), Color(0.62, 0.68, 0.88, 0.42), 1, 10)
		_sb_cost = _make_box(Color(0.085, 0.120, 0.185, 0.92), Color(1.0, 0.82, 0.46, 0.55), 1, 10)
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
			style.shadow_offset = Vector2(0.0, 5.0)
		return style

	func set_flora(def: FloraDef) -> void:
		flora_def = def
		disabled = def == null
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if def != null else Control.CURSOR_ARROW
		if def != null:
			tooltip_text = "%s \u2014 %s\nSlot %d. Click to remove it from the loadout." % [def.display_name, def.role, slot_index + 1]
		else:
			tooltip_text = "Empty slot %d \u2014 pick a flora from the selection below." % (slot_index + 1)
		queue_redraw()

	func _on_mouse_entered() -> void:
		hovered = true
		if flora_def != null:
			Audio.ui(self, &"ui_hover", -10.0)
		queue_redraw()

	func _on_mouse_exited() -> void:
		hovered = false
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if flora_def != null:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0:
			return
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		var filled: bool = flora_def != null
		if filled:
			draw_style_box(_sb_filled_hover if hovered else _sb_filled, Rect2(Vector2.ZERO, size))
		else:
			draw_style_box(_sb_empty_hover if hovered else _sb_empty, Rect2(Vector2.ZERO, size))

		# Slot number (top-left) and, when filled, the cost pill (top-right).
		draw_style_box(_sb_badge_filled if filled else _sb_badge_empty, Rect2(10.0, 10.0, 34.0, 28.0))
		_text_centered(font, str(slot_index + 1), 27.0, 31.0, 17, C_DARK if filled else C_MUTED)

		if not filled:
			# Empty slot: a softly pulsing "+" ring and a nudge to the selection.
			var pulse: float = 0.5 + 0.5 * sin(_t * 2.4 + float(slot_index) * 0.6)
			var c: Vector2 = Vector2(w * 0.5, h * 0.44)
			var ring_r: float = minf(w, h) * 0.16 + 2.0 * pulse
			draw_arc(c, ring_r, 0.0, TAU, 40, Color(0.62, 0.70, 0.92, 0.34 + 0.18 * pulse), 3.0, true)
			draw_line(c - Vector2(13.0, 0.0), c + Vector2(13.0, 0.0), Color(0.72, 0.80, 0.98, 0.66), 4.0, true)
			draw_line(c - Vector2(0.0, 13.0), c + Vector2(0.0, 13.0), Color(0.72, 0.80, 0.98, 0.66), 4.0, true)
			_text_centered(font, "Empty slot", w * 0.5, h - 62.0, 18, Color(0.76, 0.79, 0.92, 0.88))
			_text_centered(font, "Pick below", w * 0.5, h - 40.0, 14, Color(0.62, 0.66, 0.82, 0.72))
			return

		var accent_col: Color = flora_def.placeholder_color
		draw_rect(Rect2(14.0, 4.0, w - 28.0, 3.0), Color(accent_col.r, accent_col.g, accent_col.b, 0.9))

		var cost_w: float = 66.0
		var cost_x: float = w - cost_w - 10.0
		draw_style_box(_sb_cost, Rect2(cost_x, 10.0, cost_w, 28.0))
		draw_circle(Vector2(cost_x + 16.0, 24.0), 6.5, C_GOLD)
		draw_circle(Vector2(cost_x + 14.5, 22.5), 2.4, Color(1.0, 0.97, 0.86, 1.0))
		_text_centered(font, str(flora_def.cost), cost_x + 40.0, 31.0, _fit_font_size(font, str(flora_def.cost), 34.0, 17, 12), C_GOLD)

		# Portrait.
		var icon_center: Vector2 = Vector2(w * 0.5, h * 0.44)
		var icon_size: float = minf(w * 0.76, h * 0.50)
		draw_circle(icon_center + Vector2(0.0, 4.0), icon_size * 0.46, Color(accent_col.r, accent_col.g, accent_col.b, 0.17))
		var tex: Texture2D = ArtLibrary.flora_texture(flora_def.id)
		if tex != null:
			var bob: float = sin(_t * 2.2 + float(slot_index) * 0.7) * 2.0
			var draw_size: float = icon_size * (1.05 if hovered else 1.0)
			draw_texture_rect(tex, Rect2(icon_center.x - draw_size * 0.5, icon_center.y - draw_size * 0.5 + bob - 2.0, draw_size, draw_size), false, Color(1, 1, 1, 1))
		else:
			PlaceholderArt.draw_flora(self, flora_def.id, icon_center, 44.0, accent_col, _t + float(slot_index), 1.0)

		# Golden wing mark for the two flora that can hit flyers.
		if flora_def.hits_flyers():
			PlaceholderArt.draw_wing_badge(self, Vector2(w - 24.0, h * 0.44), 15.0, 0.0, 1.0)

		var name_font: int = _fit_font_size(font, flora_def.display_name, w - 20.0, 21, 13)
		_text_centered(font, flora_def.display_name, w * 0.5, h - 46.0, name_font, C_TEXT, 5, Color(0.03, 0.04, 0.09, 0.9))
		var role_font: int = _fit_font_size(font, flora_def.role, w - 24.0, 14, 11)
		_text_centered(font, flora_def.role, w * 0.5, h - 22.0, role_font, Color(accent_col.r, accent_col.g, accent_col.b, 0.95).lightened(0.25))

	func _fit_font_size(font: Font, text: String, max_width: float, start: int, minimum: int) -> int:
		var font_size: int = start
		while font_size > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			font_size -= 1
		return font_size

	func _text_centered(font: Font, text: String, center_x: float, baseline_y: float, font_size: int, color: Color, outline_size: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> void:
		var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var pos: Vector2 = Vector2(center_x - text_width * 0.5, baseline_y)
		if outline_size > 0:
			draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## One flora card in the selection grid. Clicking adds it to the next empty
## slot, or removes it when it is already in the loadout.
class RosterCard extends Button:
	const C_TEXT := Color(0.96, 0.93, 0.86, 1.0)
	const C_MUTED := Color(0.72, 0.74, 0.86, 0.94)
	const C_TEAL := Color(0.56, 0.94, 0.78, 1.0)
	const C_GOLD := Color(1.0, 0.82, 0.46, 1.0)
	const C_DARK := Color(0.075, 0.070, 0.110, 1.0)

	var flora_def: FloraDef = null
	var accent: Color = Color(1.0, 0.80, 0.46, 1.0)
	var chosen_slot: int = -1   ## 0-based slot index when chosen, else -1
	var available: bool = true  ## false when all slots are full and this card is not chosen
	var hovered: bool = false

	var _sb_base: StyleBoxFlat
	var _sb_hover: StyleBoxFlat
	var _sb_chosen: StyleBoxFlat
	var _sb_chosen_hover: StyleBoxFlat
	var _sb_medal: StyleBoxFlat

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		pivot_offset = Vector2(150.0, 84.0)
		var empty := StyleBoxEmpty.new()
		for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state_name, empty)
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)

	func configure(def: FloraDef, accent_color: Color) -> void:
		flora_def = def
		accent = accent_color
		_sb_base = _make_box(Color(0.135, 0.185, 0.280, 0.95), Color(accent.r, accent.g, accent.b, 0.34), 2, 20)
		_sb_hover = _make_box(Color(0.185, 0.245, 0.355, 0.98), Color(accent.r, accent.g, accent.b, 0.92), 3, 20, Color(accent.r, accent.g, accent.b, 0.20), 14)
		_sb_chosen = _make_box(Color(0.165, 0.225, 0.320, 0.98), Color(1.0, 0.80, 0.46, 1.0), 3, 20, Color(1.0, 0.72, 0.40, 0.34), 18)
		_sb_chosen_hover = _make_box(Color(0.205, 0.265, 0.365, 0.99), Color(1.0, 0.88, 0.60, 1.0), 3, 20, Color(1.0, 0.72, 0.40, 0.44), 20)
		_sb_medal = _make_box(Color(accent.r, accent.g, accent.b, 0.16), Color(accent.r, accent.g, accent.b, 0.48), 2, 18)
		if def != null:
			var targets_line: String = "Targets: ground AND flyers (wing mark)" if def.hits_flyers() else "Targets: ground only"
			tooltip_text = "%s \u2014 %s\n%s\nCost: %d Lumen  \u00b7  Recharge: %.1f s\n%s" % [
				def.display_name, def.role, def.description, def.cost, SimConstants.ticks_to_seconds(def.recharge_ticks), targets_line,
			]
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

	func set_state(slot_index: int, can_add: bool) -> void:
		chosen_slot = slot_index
		available = can_add or slot_index >= 0
		modulate = Color(1, 1, 1, 1) if available else Color(1, 1, 1, 0.55)
		queue_redraw()

	func _on_mouse_entered() -> void:
		hovered = true
		Audio.ui(self, &"ui_hover", -10.0)
		queue_redraw()

	func _on_mouse_exited() -> void:
		hovered = false
		queue_redraw()

	func _process(delta: float) -> void:
		if size.x > 0.0 and size.y > 0.0:
			pivot_offset = size * 0.5
			var target: Vector2 = Vector2.ONE * (1.018 if hovered and available else 1.0)
			scale = scale.lerp(target, clampf(delta * 12.0, 0.0, 1.0))
		if hovered:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0 or flora_def == null:
			return
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		var chosen: bool = chosen_slot >= 0
		if chosen:
			draw_style_box(_sb_chosen_hover if hovered else _sb_chosen, Rect2(Vector2.ZERO, size))
		elif hovered and available:
			draw_style_box(_sb_hover, Rect2(Vector2.ZERO, size))
		else:
			draw_style_box(_sb_base, Rect2(Vector2.ZERO, size))

		var accent_col: Color = flora_def.placeholder_color
		var medal_size: float = minf(104.0, h - 34.0)
		var medal_origin := Vector2(16.0, (h - medal_size) * 0.5)
		draw_style_box(_sb_medal, Rect2(medal_origin, Vector2(medal_size, medal_size)))
		var icon_center: Vector2 = medal_origin + Vector2(medal_size * 0.5, medal_size * 0.5)
		var tex: Texture2D = ArtLibrary.flora_texture(flora_def.id)
		if tex != null:
			var draw_size: float = medal_size * 1.04
			draw_texture_rect(tex, Rect2(icon_center.x - draw_size * 0.5, icon_center.y - draw_size * 0.5 - 2.0, draw_size, draw_size), false, Color(1, 1, 1, 1))
		else:
			PlaceholderArt.draw_flora(self, flora_def.id, icon_center, 40.0, accent_col, 0.0, 1.0)
		if flora_def.hits_flyers():
			PlaceholderArt.draw_wing_badge(self, medal_origin + Vector2(medal_size - 6.0, 12.0), 13.0, 0.0, 1.0)

		var tx: float = medal_origin.x + medal_size + 16.0
		var inner_w: float = w - tx - 14.0
		var name_font: int = _fit_font_size(font, flora_def.display_name, inner_w, 23, 14)
		draw_string(font, Vector2(tx, 42.0), flora_def.display_name, HORIZONTAL_ALIGNMENT_LEFT, inner_w, name_font, C_TEXT)
		var role_font: int = _fit_font_size(font, flora_def.role, inner_w, 15, 11)
		draw_string(font, Vector2(tx, 66.0), flora_def.role, HORIZONTAL_ALIGNMENT_LEFT, inner_w, role_font, C_MUTED)

		# Cost pill.
		draw_circle(Vector2(tx + 8.0, 86.0), 6.5, C_GOLD)
		draw_circle(Vector2(tx + 6.5, 84.5), 2.4, Color(1.0, 0.97, 0.86, 1.0))
		draw_string(font, Vector2(tx + 20.0, 92.0), "%d Lumen" % flora_def.cost, HORIZONTAL_ALIGNMENT_LEFT, inner_w - 20.0, 16, C_GOLD)

		# State line (shrunk to fit the narrow columns of the four-card grid).
		var state_y: float = h - 16.0
		var state_text: String = ""
		var state_color: Color = C_TEAL
		if chosen:
			state_text = "\u2605  In loadout  \u00b7  Slot %d" % (chosen_slot + 1)
			state_color = C_GOLD
		elif not available:
			state_text = "Slots full"
			state_color = C_MUTED
		else:
			state_text = "+  Add to loadout"
		var state_font: int = _fit_font_size(font, state_text, inner_w, 16, 11)
		draw_string(font, Vector2(tx, state_y), state_text, HORIZONTAL_ALIGNMENT_LEFT, inner_w, state_font, state_color)

	func _fit_font_size(font: Font, text: String, max_width: float, start: int, minimum: int) -> int:
		var font_size: int = start
		while font_size > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			font_size -= 1
		return font_size


## One Gloam kind in the "Possible Gloam" panel: portrait medal, name, threat
## badge chips and the one-line answer cue. Drawn from the preview dictionary.
class EnemyRow extends Control:
	const C_NAME := Color(0.98, 0.94, 0.90, 1.0)
	const C_CUE := Color(0.80, 0.83, 0.95, 0.94)
	const C_DARK := Color(0.075, 0.070, 0.110, 1.0)

	var entry: Dictionary = {}
	var _sb_row: StyleBoxFlat
	var _sb_medal: StyleBoxFlat
	var _chip_styles: Dictionary = {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 84.0)
		_sb_row = _make_box(Color(0.105, 0.140, 0.235, 0.78), Color(1.0, 0.62, 0.54, 0.30), 1, 14)
		_sb_medal = _make_box(Color(1.0, 0.56, 0.50, 0.16), Color(1.0, 0.56, 0.50, 0.46), 2, 14)
		resized.connect(queue_redraw)

	func configure(preview_entry: Dictionary) -> void:
		entry = preview_entry
		queue_redraw()

	func _make_box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = bg
		style.border_color = border
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		return style

	func _chip_style(badge: String) -> StyleBoxFlat:
		if not _chip_styles.has(badge):
			_chip_styles[badge] = _make_box(_badge_color(badge), Color(1.0, 0.98, 0.92, 0.55), 1, 8)
		return _chip_styles[badge] as StyleBoxFlat

	func _badge_color(badge: String) -> Color:
		match badge:
			"Boss":
				return Color(1.0, 0.80, 0.38, 0.96)
			"Air":
				return Color(0.56, 0.94, 0.84, 0.96)
			"Fortified":
				return Color(0.78, 0.80, 1.0, 0.96)
			"Armored":
				return Color(0.98, 0.84, 0.58, 0.96)
			"Burrower":
				return Color(0.96, 0.74, 0.56, 0.96)
			"Splitter":
				return Color(0.88, 0.70, 1.0, 0.96)
			"Spitter":
				return Color(0.74, 1.0, 0.52, 0.96)
			_:
				return Color(0.70, 0.76, 0.92, 0.94)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0 or entry.is_empty():
			return
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		draw_style_box(_sb_row, Rect2(Vector2.ZERO, size))

		# Rows shrink into a compact layout when a garden fields many kinds
		# (eight or nine rows have to share the panel with the header), and a
		# tight variant below 68 px (nine kinds) that still fits a two-line cue.
		# With few kinds the rows stretch tall; keep the text block centred
		# next to the (already centred) portrait medal.
		var compact: bool = h < 78.0
		var tight: bool = h < 68.0
		var oy: float = 0.0 if compact else clampf((h - 84.0) * 0.5, 0.0, 30.0)
		var name_y: float = (20.0 if tight else (24.0 if compact else 27.0)) + oy
		var chip_y: float = (3.0 if tight else (7.0 if compact else 11.0)) + oy
		var cue_y: float = (36.0 if tight else (42.0 if compact else 50.0)) + oy
		var cue_size: int = 13 if tight else (14 if compact else 15)

		# Portrait medal.
		var medal_size: float = minf(62.0, h - 16.0)
		var medal_origin := Vector2(10.0, (h - medal_size) * 0.5)
		draw_style_box(_sb_medal, Rect2(medal_origin, Vector2(medal_size, medal_size)))
		var kind: StringName = StringName(str(entry.get("kind", &"")))
		var cen: Vector2 = medal_origin + Vector2(medal_size * 0.5, medal_size * 0.5)
		var tex: Texture2D = ArtLibrary.enemy_texture(kind)
		if tex != null:
			var draw_size: float = medal_size * 1.12
			draw_texture_rect(tex, Rect2(cen.x - draw_size * 0.5, cen.y - draw_size * 0.5 - 2.0, draw_size, draw_size), false, Color(1.0, 0.96, 0.96, 1.0))
		else:
			var def: EnemyDef = entry.get("def", null) as EnemyDef
			var col: Color = def.placeholder_color if def != null else Color(0.3, 0.25, 0.4, 1.0)
			PlaceholderArt.draw_enemy(self, kind, cen, medal_size * 0.3, col, 0.0, 1.0)
		if bool(entry.get("flying", false)):
			PlaceholderArt.draw_wing_badge(self, medal_origin + Vector2(medal_size - 4.0, 10.0), 11.0, 0.0, 1.0)

		# Name.
		var tx: float = medal_origin.x + medal_size + 12.0
		var inner_w: float = w - tx - 12.0
		var display_name: String = str(entry.get("name", "?"))
		var name_font: int = 21
		while name_font > 14 and font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_font).x > inner_w * 0.62:
			name_font -= 1
		draw_string(font, Vector2(tx, name_y), display_name, HORIZONTAL_ALIGNMENT_LEFT, inner_w, name_font, C_NAME)
		var name_w: float = font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_font).x

		# Threat badge chips after the name.
		var cx: float = tx + name_w + 10.0
		var badges: Array = entry.get("badges", []) as Array
		for raw_badge in badges:
			var badge: String = str(raw_badge)
			var bw: float = font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
			if cx + bw > w - 10.0:
				break
			draw_style_box(_chip_style(badge), Rect2(cx, chip_y, bw, 20.0))
			draw_string(font, Vector2(cx + 8.0, chip_y + 14.5), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_DARK)
			cx += bw + 6.0

		# One-line answer cue (wraps to two lines when needed).
		var cue: String = str(entry.get("cue", ""))
		if cue != "":
			draw_multiline_string(font, Vector2(tx, cue_y), cue, HORIZONTAL_ALIGNMENT_LEFT, inner_w, cue_size, 2, C_CUE)


var level_id: StringName = M2Catalog.LEVEL_1_1
var level_cfg: Dictionary = {}
## The garden's unlocked selection (a copy of M2Catalog.level_pool(level_id)).
var card_pool: Array[StringName] = []
## The six slots, in battle-bar order. An empty slot is &"".
var slots: Array[StringName] = []
var accent: Color = Color(1.0, 0.80, 0.46, 1.0)

var _slot_cards: Array[SlotCard] = []
var _roster_cards: Dictionary = {}   # kind -> RosterCard
var _status_label: Label
var _hint_label: Label
var _start_button: Button
var _recommended_button: Button
var _feedback_text: String = ""
var _feedback_time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_id = BattleLaunch.current_or_default()
	level_cfg = M2Catalog.level(level_id)
	card_pool = M2Catalog.level_pool(level_id)
	accent = M2Catalog.LEVEL_ACCENTS.get(level_id, COLOR_AMBER) as Color
	# The player always starts with six empty slots (PLAN.md §2.10).
	slots.clear()
	for _i in M2Catalog.LOADOUT_SLOTS:
		slots.append(&"")
	_build_background()
	_build_content()
	_refresh()
	_update_hint()
	Audio.music(self, true)


func _process(delta: float) -> void:
	if _feedback_time > 0.0:
		_feedback_time -= delta
		if _feedback_time <= 0.0:
			_feedback_text = ""
			_update_hint()


# ---------------------------------------------------------------------------
# Loadout state (public: used by the UI, captures and tests)
# ---------------------------------------------------------------------------

## The six chosen flora in slot order, empty slots omitted.
func chosen_loadout() -> Array[StringName]:
	var picked: Array[StringName] = []
	for kind in slots:
		if kind != &"":
			picked.append(kind)
	return picked


## True when all six slots hold distinct flora from the garden's pool.
func can_start() -> bool:
	return M2Catalog.loadout_rejection(level_id, chosen_loadout()) == &""


## Click behaviour for a selection card: toggle the flora in the loadout. A
## chosen flora is removed; an unchosen one fills the first empty slot. Returns
## true when the loadout changed; plays the deny sound when all slots are full.
func pick(kind: StringName) -> bool:
	var existing: int = slots.find(kind)
	if existing >= 0:
		slots[existing] = &""
		Audio.ui(self, &"ui_click", -5.0)
		_feedback_text = ""
		_feedback_time = 0.0
		_refresh()
		_update_hint()
		return true
	if not card_pool.has(kind):
		Audio.ui(self, &"ui_deny", -4.0)
		return false
	var empty_index: int = slots.find(&"")
	if empty_index < 0:
		Audio.ui(self, &"ui_deny", -4.0)
		_set_feedback("All %d slots are full \u2014 click a filled slot or a chosen flora to make room." % slots.size())
		return false
	slots[empty_index] = kind
	Audio.ui(self, &"ui_click", -5.0)
	_feedback_text = ""
	_feedback_time = 0.0
	_refresh()
	_update_hint()
	return true


## Empties one slot. Returns true when a flora was removed.
func clear_slot(index: int) -> bool:
	if index < 0 or index >= slots.size() or slots[index] == &"":
		return false
	slots[index] = &""
	Audio.ui(self, &"ui_click", -5.0)
	_feedback_text = ""
	_feedback_time = 0.0
	_refresh()
	_update_hint()
	return true


## Empties every slot.
func clear_loadout() -> void:
	for i in slots.size():
		slots[i] = &""
	_feedback_text = ""
	_feedback_time = 0.0
	_refresh()
	_update_hint()


## Fills the six slots with the garden's recommended loadout.
func autofill() -> void:
	var recommended: Array[StringName] = M2Catalog.default_loadout(level_id)
	for i in slots.size():
		slots[i] = recommended[i] if i < recommended.size() else &""
	_feedback_text = ""
	_feedback_time = 0.0
	_refresh()
	_update_hint()


# ---------------------------------------------------------------------------
# Scene construction
# ---------------------------------------------------------------------------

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
	veil.color = Color(0.05, 0.08, 0.16, 0.20)
	add_child(veil)


func _build_content() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	# --- Header ---------------------------------------------------------------
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	header.add_child(title_col)

	var kicker := _make_label("HEARTHGARDEN  \u00b7  ACT I  \u00b7  BRIEFING", 17, COLOR_TEAL, false)
	kicker.add_theme_constant_override("outline_size", 6)
	kicker.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.9))
	title_col.add_child(kicker)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	title_col.add_child(title_row)

	var title := _make_label("%s  \u00b7  %s" % [str(level_cfg.get("index", "1-1")), str(level_cfg.get("short_name", "Garden"))], 44, COLOR_TEXT, true)
	title.name = "Title"
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0.055, 0.035, 0.11, 0.92))
	title_row.add_child(title)

	var time_label: String = str(level_cfg.get("time_label", ""))
	if time_label != "":
		var chip := _make_chip(time_label, accent)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(chip)

	var preview: Array[Dictionary] = M2Catalog.enemy_preview(level_id)
	var wave_count: int = (level_cfg.get("waves", []) as Array).size()
	var meta := _make_label("%d waves  \u00b7  %d Gloam kinds  \u00b7  %d Lumen to start  \u00b7  %d flora unlocked" % [
		wave_count, preview.size(), int(level_cfg.get("starting_lumen", 0)), card_pool.size(),
	], 18, COLOR_MUTED, false)
	meta.add_theme_constant_override("outline_size", 5)
	meta.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	title_col.add_child(meta)

	var back_button := _make_button("\u2190  Back to Gardens", 19, false)
	back_button.name = "BackButton"
	back_button.custom_minimum_size = Vector2(236.0, 46.0)
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(_on_back_pressed)
	header.add_child(back_button)

	# Wrapping labels must expand horizontally (a shrink-centered label would
	# collapse to its minimum width and wrap one letter per line).
	var blurb := _make_label(str(level_cfg.get("blurb", "")), 19, Color(0.86, 0.88, 0.96, 0.95), false)
	blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.add_theme_constant_override("outline_size", 6)
	blurb.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	column.add_child(blurb)

	# --- Main: loadout (left) + possible Gloam (right) -------------------------
	var main := HBoxContainer.new()
	main.name = "Main"
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 24)
	column.add_child(main)

	var left := VBoxContainer.new()
	left.name = "LoadoutColumn"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	main.add_child(left)

	var loadout_head := HBoxContainer.new()
	loadout_head.add_theme_constant_override("separation", 12)
	left.add_child(loadout_head)

	var loadout_cap := _make_label("YOUR LOADOUT", 19, accent.lightened(0.25), true)
	loadout_cap.add_theme_constant_override("outline_size", 5)
	loadout_cap.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.85))
	loadout_head.add_child(loadout_cap)

	_status_label = _make_label("", 17, COLOR_MUTED, true)
	_status_label.name = "StatusLabel"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_constant_override("outline_size", 5)
	_status_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.85))
	loadout_head.add_child(_status_label)

	_recommended_button = _make_button("Recommended", 18, false)
	_recommended_button.name = "RecommendedButton"
	_recommended_button.custom_minimum_size = Vector2(186.0, 42.0)
	_recommended_button.tooltip_text = "Auto-fill the six slots with this garden's recommended loadout."
	_recommended_button.pressed.connect(_on_recommended_pressed)
	loadout_head.add_child(_recommended_button)

	var slots_row := HBoxContainer.new()
	slots_row.name = "Slots"
	slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_row.size_flags_stretch_ratio = 1.0
	slots_row.add_theme_constant_override("separation", 12)
	left.add_child(slots_row)
	for i in M2Catalog.LOADOUT_SLOTS:
		var card := SlotCard.new()
		card.name = "Slot_%d" % (i + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.configure(i, accent)
		card.pressed.connect(_on_slot_pressed.bind(i))
		slots_row.add_child(card)
		_slot_cards.append(card)

	var roster_head := HBoxContainer.new()
	roster_head.add_theme_constant_override("separation", 12)
	left.add_child(roster_head)

	var roster_cap := _make_label("SELECTION  \u00b7  CLICK TO ADD OR REMOVE", 17, COLOR_TEAL, true)
	roster_cap.add_theme_constant_override("outline_size", 5)
	roster_cap.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.85))
	roster_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_head.add_child(roster_cap)

	var pool_note: String = "%d flora unlocked for this garden" % card_pool.size()
	if card_pool.size() <= M2Catalog.LOADOUT_SLOTS:
		pool_note = "All %d unlocked flora fit the six slots" % card_pool.size()
	var count_label := _make_label(pool_note, 15, COLOR_MUTED, true)
	count_label.add_theme_constant_override("outline_size", 5)
	count_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	roster_head.add_child(count_label)

	var roster_grid := GridContainer.new()
	roster_grid.name = "Roster"
	roster_grid.columns = 4
	roster_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_grid.size_flags_stretch_ratio = 1.12
	roster_grid.add_theme_constant_override("h_separation", 12)
	roster_grid.add_theme_constant_override("v_separation", 10)
	left.add_child(roster_grid)
	for kind in card_pool:
		var fdef: FloraDef = _flora_def(kind)
		if fdef == null:
			continue
		var rcard := RosterCard.new()
		rcard.name = "Pick_%s" % String(kind)
		rcard.custom_minimum_size = Vector2(0.0, 158.0)
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rcard.configure(fdef, accent)
		rcard.pressed.connect(_on_roster_pressed.bind(kind))
		roster_grid.add_child(rcard)
		_roster_cards[kind] = rcard

	# Possible Gloam panel.
	var right_panel := PanelContainer.new()
	right_panel.name = "EnemyPanel"
	right_panel.custom_minimum_size = Vector2(548.0, 0.0)
	right_panel.add_theme_stylebox_override("panel", _panel_style())
	main.add_child(right_panel)

	var rmargin := MarginContainer.new()
	rmargin.add_theme_constant_override("margin_left", 16)
	rmargin.add_theme_constant_override("margin_right", 16)
	rmargin.add_theme_constant_override("margin_top", 14)
	rmargin.add_theme_constant_override("margin_bottom", 14)
	right_panel.add_child(rmargin)

	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 7)
	rmargin.add_child(rcol)

	var enemy_head := HBoxContainer.new()
	rcol.add_child(enemy_head)
	var enemy_cap := _make_label("POSSIBLE GLOAM", 19, COLOR_WARN, true)
	enemy_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_head.add_child(enemy_cap)
	var enemy_count := _make_label("%d kinds" % preview.size(), 15, COLOR_MUTED, false)
	enemy_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	enemy_head.add_child(enemy_count)

	var enemy_sub := _make_label("Each Gloam kind in this garden's waves, and the answer to bring.", 14, Color(0.74, 0.77, 0.90, 0.92), false)
	enemy_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(enemy_sub)

	# Eight or nine rows share the panel with the header, so they get a shorter
	# minimum height (EnemyRow switches to its compact layout below 78 px and
	# its tight layout below 68 px).
	var row_height: float = 84.0 if preview.size() <= 7 else (72.0 if preview.size() <= 8 else 64.0)
	for entry in preview:
		var row := EnemyRow.new()
		row.name = "Enemy_%s" % String(entry["kind"])
		row.custom_minimum_size = Vector2(0.0, row_height)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.configure(entry)
		rcol.add_child(row)

	# --- Footer ----------------------------------------------------------------
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	column.add_child(footer)

	_hint_label = _make_label(HINT_DEFAULT, 17, Color(0.68, 0.71, 0.84, 0.88), true)
	_hint_label.name = "HintLabel"
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.add_theme_constant_override("outline_size", 5)
	_hint_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	footer.add_child(_hint_label)

	_start_button = _make_button("Start Battle  \u2192", 23, true)
	_start_button.name = "StartButton"
	_start_button.custom_minimum_size = Vector2(286.0, 56.0)
	_start_button.pressed.connect(_on_start_pressed)
	footer.add_child(_start_button)


func _flora_def(kind: StringName) -> FloraDef:
	var fdefs: Dictionary = level_cfg.get("flora_defs", {}) as Dictionary
	return fdefs.get(kind, null) as FloraDef


func _refresh() -> void:
	var filled: int = 0
	for i in slots.size():
		var kind: StringName = slots[i]
		var def: FloraDef = _flora_def(kind) if kind != &"" else null
		_slot_cards[i].set_flora(def)
		if kind != &"":
			filled += 1
	var full: bool = filled >= slots.size()
	for raw_kind in _roster_cards.keys():
		var rcard: RosterCard = _roster_cards[raw_kind] as RosterCard
		var slot_index: int = slots.find(StringName(str(raw_kind)))
		rcard.set_state(slot_index, not full)
	var ready: bool = can_start()
	_start_button.disabled = not ready
	if ready:
		_status_label.text = "Loadout ready  \u2014  all %d slots filled." % slots.size()
		_status_label.add_theme_color_override("font_color", COLOR_TEAL)
	elif filled == 0:
		_status_label.text = "0 of %d slots filled  \u2014  choose %d flora below, or press Recommended." % [slots.size(), slots.size()]
		_status_label.add_theme_color_override("font_color", COLOR_MUTED)
	else:
		_status_label.text = "%d of %d slots filled  \u2014  %d to go." % [filled, slots.size(), slots.size() - filled]
		_status_label.add_theme_color_override("font_color", COLOR_AMBER)


func _set_feedback(text: String) -> void:
	_feedback_text = text
	_feedback_time = 2.6
	_update_hint()


func _update_hint() -> void:
	if _hint_label == null:
		return
	if _feedback_text != "":
		_hint_label.text = _feedback_text
		_hint_label.add_theme_color_override("font_color", COLOR_AMBER)
	else:
		_hint_label.text = HINT_DEFAULT
		_hint_label.add_theme_color_override("font_color", Color(0.68, 0.71, 0.84, 0.88))


func _make_label(text: String, font_size: int, color: Color, centered: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if centered else Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_chip(text: String, bg: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = Color(1.0, 0.97, 0.88, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	chip.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(0.075, 0.070, 0.110, 1.0))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(label)
	return chip


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.095, 0.125, 0.205, 0.90)
	style.border_color = Color(1.0, 0.66, 0.58, 0.34)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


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
		button.add_theme_stylebox_override("disabled", _button_style(Color(0.20, 0.23, 0.33, 0.88), Color(0.52, 0.57, 0.74, 0.40)))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, Color(0.075, 0.070, 0.110, 1.0))
		button.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.80, 0.80))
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
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


# ---------------------------------------------------------------------------
# Input / navigation
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_start_pressed()
		return
	if event is InputEventKey and event.pressed and not event.ctrl_pressed and not event.alt_pressed:
		var key: InputEventKey = event
		var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if code == KEY_R:
			get_viewport().set_input_as_handled()
			_on_recommended_pressed()


func _on_roster_pressed(kind: StringName) -> void:
	pick(kind)


func _on_slot_pressed(index: int) -> void:
	clear_slot(index)


func _on_recommended_pressed() -> void:
	Audio.ui(self, &"ui_click", -4.0)
	autofill()


func _on_start_pressed() -> void:
	if not can_start():
		Audio.ui(self, &"ui_deny", -4.0)
		_set_feedback("Fill all %d slots from the selection to start the battle." % slots.size())
		return
	Audio.ui(self, &"ui_start", -2.0)
	BattleLaunch.launch(level_id, chosen_loadout())
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_back_pressed() -> void:
	Audio.ui(self, &"ui_back", -3.0)
	BattleLaunch.launch(level_id)
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
