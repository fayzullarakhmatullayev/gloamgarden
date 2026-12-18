extends Control
## Title screen (M2 vertical slice).
##
## Built in code over the animated shader backdrop: title lockup, a cast line of
## the illustrated Hearthgarden flora and Gloam (ArtLibrary sprites), the
## "Enter Hearthgarden" primary action that opens the garden select, and Quit.

const LEVEL_SELECT_SCENE: String = "res://src/ui/level_select.tscn"

const MENU_BACKGROUND_SHADER: Shader = preload("res://src/vfx/shaders/menu_background.gdshader")

const COLOR_TEXT := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED := Color(0.78, 0.78, 0.88, 0.94)
const COLOR_ACCENT := Color(0.56, 0.94, 0.78, 1.0)
const COLOR_AMBER := Color(1.0, 0.76, 0.48, 1.0)

const CAST_FLORA: Array[StringName] = [
	&"lanternbud", &"thistle_slinger", &"bramble_bulwark", &"cinderbloom",
	&"frostfern", &"twinbell", &"caltrop_creeper", &"heartroot",
]
const CAST_ENEMIES: Array[StringName] = [
	&"gloamling", &"skitter", &"barkback", &"gloam_moth", &"burrower", &"bloater", &"sporecap", &"cairnback", &"rootbound_stag",
]


## Illustrated cast line: eight flora medallions, a lantern-lit gap, then the
## nine Gloam silhouettes (the Stag largest). Bobs gently; purely decorative.
class CastRow extends Control:
	const FLORA_RING := Color(1.0, 0.84, 0.52, 0.55)
	const FLORA_FILL := Color(1.0, 0.84, 0.52, 0.10)
	const GLOAM_RING := Color(1.0, 0.52, 0.48, 0.55)
	const GLOAM_FILL := Color(1.0, 0.46, 0.44, 0.10)
	const FLORA_SIZE := 78.0
	const ENEMY_SIZE := 74.0
	const STAG_SIZE := 104.0
	const FLORA_STEP := 82.0
	const ENEMY_STEP := 80.0
	const GAP := 46.0
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(1340.0, 132.0)

	func _process(delta: float) -> void:
		_t += delta
		if visible:
			queue_redraw()

	func _draw() -> void:
		var n_flora: int = CAST_FLORA.size()
		var n_enemies: int = CAST_ENEMIES.size()
		# Row geometry: flora step FLORA_STEP, then GAP, then every non-boss
		# Gloam at ENEMY_STEP, then the Stag with a little breathing room.
		var flora_w: float = float(n_flora - 1) * FLORA_STEP + FLORA_SIZE
		var enemies_w: float = float(n_enemies - 2) * ENEMY_STEP + ENEMY_SIZE + 14.0 + STAG_SIZE
		var row_w: float = flora_w + GAP + enemies_w
		var cx: float = (size.x - row_w) * 0.5
		var cy: float = size.y * 0.5
		# Soft ground line under the whole cast.
		draw_rect(Rect2(cx - 16.0, cy + 54.0, row_w + 32.0, 2.0), Color(1.0, 0.84, 0.52, 0.16))

		for i in n_flora:
			var kind: StringName = CAST_FLORA[i]
			var x: float = cx + FLORA_SIZE * 0.5 + float(i) * FLORA_STEP
			_draw_medallion(kind, true, Vector2(x, cy + sin(_t * 1.5 + float(i) * 0.85) * 3.5), FLORA_SIZE, FLORA_RING, FLORA_FILL)

		var ex: float = cx + flora_w + GAP
		for i in n_enemies:
			var kind: StringName = CAST_ENEMIES[i]
			var last: bool = i == n_enemies - 1
			if not last:
				_draw_medallion(kind, false, Vector2(ex + ENEMY_SIZE * 0.5 + float(i) * ENEMY_STEP, cy + sin(_t * 1.25 + float(i) * 1.1 + 2.0) * 2.4), ENEMY_SIZE, GLOAM_RING, GLOAM_FILL)
			else:
				var stag_x: float = ex + ENEMY_SIZE + float(n_enemies - 2) * ENEMY_STEP + 14.0 + STAG_SIZE * 0.5
				_draw_medallion(kind, false, Vector2(stag_x, cy + sin(_t * 1.1 + 5.0) * 3.4), STAG_SIZE, GLOAM_RING, GLOAM_FILL)

	func _draw_medallion(kind: StringName, flora: bool, center: Vector2, diameter: float, ring: Color, fill: Color) -> void:
		draw_circle(center, diameter * 0.5, fill)
		draw_arc(center, diameter * 0.5, 0.0, TAU, 40, ring, 2.0, true)
		var tex: Texture2D = ArtLibrary.flora_texture(kind) if flora else ArtLibrary.enemy_texture(kind)
		if tex != null:
			var s: float = diameter * 1.34
			var tint: Color = Color(1, 1, 1, 1) if flora else Color(0.95, 0.90, 0.95, 1.0)
			draw_texture_rect(tex, Rect2(center.x - s * 0.5, center.y - s * 0.5 + diameter * 0.03, s, s), false, tint)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_content()
	_build_footer()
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


func _build_content() -> void:
	var center := VBoxContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 6)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var kicker := _make_label("A LUMINOUS LANE-DEFENSE STORYBOOK", 20, COLOR_ACCENT)
	kicker.add_theme_constant_override("outline_size", 6)
	kicker.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.9))
	center.add_child(kicker)

	center.add_child(_spacer(4))

	var title := _make_label("GLOAMGARDEN", 112, COLOR_TEXT)
	title.add_theme_constant_override("outline_size", 16)
	title.add_theme_color_override("font_outline_color", Color(0.055, 0.035, 0.11, 0.92))
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.62, 0.30, 0.28))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_constant_override("shadow_outline_size", 18)
	center.add_child(title)

	var subtitle := _make_label("\u201cWhere the light takes root.\u201d", 30, COLOR_MUTED)
	subtitle.add_theme_constant_override("outline_size", 8)
	subtitle.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.75))
	center.add_child(subtitle)

	center.add_child(_spacer(18))

	var cast := CastRow.new()
	cast.name = "CastRow"
	cast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(cast)

	center.add_child(_spacer(14))

	var status := _make_label("HEARTHGARDEN  \u00b7  ACT I  \u00b7  SIX GARDENS", 22, COLOR_AMBER)
	status.add_theme_constant_override("outline_size", 6)
	status.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.85))
	center.add_child(status)

	var blurb := _make_label("Eight flora. Nine Gloam creatures. Six hand-tended gardens \u2014 morning meadows to midnight Heartwood.", 20, COLOR_MUTED)
	blurb.add_theme_constant_override("outline_size", 6)
	blurb.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	center.add_child(blurb)

	center.add_child(_spacer(26))

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 20)
	button_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play_button := _make_button("Enter Hearthgarden", 23, true)
	play_button.name = "PlayButton"
	play_button.custom_minimum_size = Vector2(340.0, 62.0)
	play_button.pressed.connect(_on_play_pressed)
	button_row.add_child(play_button)
	var quit_button := _make_button("Quit to Desktop")
	quit_button.name = "QuitButton"
	quit_button.pressed.connect(_on_quit_pressed)
	button_row.add_child(quit_button)
	center.add_child(button_row)


func _build_footer() -> void:
	var version_text := "v%s  \u00b7  Godot %s" % [
		str(ProjectSettings.get_setting("application/config/version", "dev")),
		str(Engine.get_version_info().get("string", "?")),
	]
	var version := _make_label(version_text, 16, Color(0.62, 0.65, 0.78, 0.7))
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 32
	version.offset_top = -52
	version.offset_right = 900
	version.offset_bottom = -26
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(version)

	var hint := _make_label("Hand-illustrated sprites  \u00b7  procedural soundscape  \u00b7  no third-party assets", 16, Color(0.62, 0.65, 0.78, 0.7))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -900
	hint.offset_top = -52
	hint.offset_right = -32
	hint.offset_bottom = -26
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _make_button(text: String, font_size: int = 21, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", font_size)

	if primary:
		var normal := _button_style(Color(1.0, 0.76, 0.48, 1.0), Color(1.0, 0.90, 0.68, 1.0))
		var hover := _button_style(Color(1.0, 0.85, 0.60, 1.0), Color(1.0, 0.96, 0.84, 1.0))
		var pressed := _button_style(Color(0.90, 0.66, 0.40, 1.0), Color(1.0, 0.84, 0.56, 1.0))
		var focus := _button_style(Color(1.0, 0.84, 0.58, 1.0), Color(1.0, 0.97, 0.86, 1.0))
		normal.shadow_color = Color(1.0, 0.62, 0.30, 0.28)
		normal.shadow_size = 18
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("focus", focus)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, Color(0.075, 0.070, 0.110, 1.0))
		button.mouse_entered.connect(func() -> void: Audio.ui(self, &"ui_hover", -9.0))
		return button

	var normal_style := _button_style(Color(0.09, 0.12, 0.22, 0.88), Color(0.56, 0.94, 0.78, 0.45))
	var hover_style := _button_style(Color(0.13, 0.18, 0.31, 0.95), Color(0.56, 0.94, 0.78, 0.9))
	var pressed_style := _button_style(Color(0.07, 0.10, 0.18, 0.98), Color(1.0, 0.76, 0.48, 0.9))
	var focus_style := _button_style(Color(0.19, 0.24, 0.37, 0.95), Color(1.0, 0.76, 0.48, 1.0))
	focus_style.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus_style)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", COLOR_AMBER)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT)
	button.mouse_entered.connect(func() -> void: Audio.ui(self, &"ui_hover", -9.0))
	return button


func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


func _on_play_pressed() -> void:
	Audio.ui(self, &"ui_start", -2.0)
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


func _on_quit_pressed() -> void:
	Audio.ui(self, &"ui_back", -3.0)
	get_tree().quit()
