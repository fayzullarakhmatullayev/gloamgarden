extends Control
## Title screen (M1 greybox).
##
## Built in code so the first boot has no brittle scene dependencies. Replaced by the
## full illustrated menu in M2; for now it launches the greybox battle scene and
## proves the project renders, the shader background animates, the Settings autoload
## loads, and the app quits cleanly.

const BATTLE_SCENE: String = "res://src/battle/battle.tscn"

const MENU_BACKGROUND_SHADER: Shader = preload("res://src/vfx/shaders/menu_background.gdshader")

const COLOR_TEXT := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED := Color(0.72, 0.72, 0.84, 0.92)
const COLOR_ACCENT := Color(0.56, 0.94, 0.78, 1.0)
const COLOR_AMBER := Color(1.0, 0.76, 0.48, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_background()
	_build_content()
	_build_footer()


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
	center.add_theme_constant_override("separation", 8)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var kicker := _make_label("A LUMINOUS LANE-DEFENSE STORYBOOK", 20, COLOR_ACCENT)
	kicker.add_theme_constant_override("outline_size", 6)
	kicker.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.9))
	center.add_child(kicker)

	center.add_child(_spacer(10))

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

	center.add_child(_spacer(46))

	var status := _make_label("M1  \u00b7  FIRST BLOOM", 22, COLOR_AMBER)
	status.add_theme_constant_override("outline_size", 6)
	status.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.85))
	center.add_child(status)

	var blurb := _make_label("The garden wakes. Four flora, three Gloam creatures, one greybox battle.", 20, COLOR_MUTED)
	blurb.add_theme_constant_override("outline_size", 6)
	blurb.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.11, 0.8))
	center.add_child(blurb)

	center.add_child(_spacer(34))

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 20)
	button_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play_button := _make_button("Enter the Garden", 22, true)
	play_button.name = "PlayButton"
	play_button.custom_minimum_size = Vector2(310.0, 60.0)
	play_button.pressed.connect(_on_play_pressed)
	button_row.add_child(play_button)
	var quit_button := _make_button("Quit to Desktop")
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

	var hint := _make_label("M1 greybox \u2014 placeholder art and silence; the illustrated vertical slice lands in M2.", 16, Color(0.62, 0.65, 0.78, 0.7))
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
		return button

	var normal_style := _button_style(Color(0.09, 0.12, 0.22, 0.88), Color(0.56, 0.94, 0.78, 0.45))
	var hover_style := _button_style(Color(0.13, 0.18, 0.31, 0.95), Color(0.56, 0.94, 0.78, 0.9))
	var pressed_style := _button_style(Color(0.07, 0.10, 0.18, 0.98), Color(1.0, 0.76, 0.48, 0.9))
	var focus_style := _button_style(Color(0.11, 0.15, 0.27, 0.9), Color(1.0, 0.76, 0.48, 1.0))
	focus_style.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("focus", focus_style)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", COLOR_AMBER)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT)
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
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
