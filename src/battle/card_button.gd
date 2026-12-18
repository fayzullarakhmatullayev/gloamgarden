class_name BattleCardButton
extends Button
## Greybox card / tool button for the battle HUD.
##
## A normal Button (for clicks, hover, and accessibility) with fully custom
## drawing: placeholder flora icon, hotkey badge, cost gem, selected rim,
## recharge veil with countdown, and a dimmed "cannot afford" state.

const COLOR_TEXT: Color = Color(0.96, 0.93, 0.86, 1.0)
const COLOR_MUTED: Color = Color(0.66, 0.69, 0.82, 1.0)
const COLOR_AMBER: Color = Color(1.0, 0.76, 0.48, 1.0)
const COLOR_GOLD: Color = Color(1.0, 0.82, 0.46, 1.0)
const COLOR_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)

var flora_def: FloraDef = null
var shovel_mode: bool = false
var hotkey_text: String = "1"
var selected: bool = false
var cooldown_remaining: int = 0
var cooldown_total: int = 0
var affordable: bool = true
## True for flora whose attacks reach flying Gloam: draws the golden wing mark.
var air_capable: bool = false
## True while a flying enemy is on the field: the wing mark pulses gold so the
## eye finds the cards that can answer it without reading anything.
var air_alert: bool = false

var _hovered: bool = false
var _anim_time: float = 0.0
var _sb_base: StyleBoxFlat
var _sb_hover: StyleBoxFlat
var _sb_pressed: StyleBoxFlat
var _sb_selected: StyleBoxFlat
var _sb_badge: StyleBoxFlat
var _sb_cost: StyleBoxFlat


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	text = ""
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var empty := StyleBoxEmpty.new()
	for state_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state_name, empty)

	var dark_bg := Color(0.135, 0.185, 0.270, 0.97)
	_sb_base = _make_style(dark_bg, Color(0.56, 0.94, 0.78, 0.38), 2, 14, Color(0, 0, 0, 0), 0)
	_sb_hover = _make_style(Color(0.180, 0.240, 0.340, 0.98), Color(0.56, 0.94, 0.78, 0.85), 2, 14, Color(0.56, 0.94, 0.78, 0.20), 14)
	_sb_pressed = _make_style(Color(0.105, 0.150, 0.225, 0.99), Color(1.0, 0.76, 0.48, 0.95), 2, 14, Color(1.0, 0.76, 0.48, 0.22), 12)
	_sb_selected = _make_style(Color(0.195, 0.255, 0.360, 0.99), Color(1.0, 0.76, 0.48, 1.0), 4, 14, Color(1.0, 0.72, 0.40, 0.38), 20)
	_sb_badge = _make_style(Color(0.085, 0.120, 0.185, 0.94), Color(0.56, 0.94, 0.78, 0.55), 1, 7, Color(0, 0, 0, 0), 0)
	_sb_cost = _make_style(Color(0.085, 0.120, 0.185, 0.92), Color(1.0, 0.82, 0.46, 0.50), 1, 9, Color(0, 0, 0, 0), 0)

	mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func configure(def: FloraDef, key_label: String) -> void:
	flora_def = def
	shovel_mode = false
	hotkey_text = key_label
	air_capable = def != null and def.hits_flyers()
	air_alert = false
	if def != null:
		var targets_line: String = "Targets: ground AND flyers (wing mark)" if air_capable else "Targets: ground only (cannot hit flyers)"
		tooltip_text = "%s \u2014 %s\n%s\nCost: %d Lumen  \u00b7  Recharge: %.1f s\n%s" % [
			def.display_name, def.role, def.description, def.cost, SimConstants.ticks_to_seconds(def.recharge_ticks), targets_line,
		]
	else:
		tooltip_text = ""
	queue_redraw()


func configure_shovel(key_label: String) -> void:
	flora_def = null
	shovel_mode = true
	hotkey_text = key_label
	air_capable = false
	air_alert = false
	tooltip_text = "Shovel \u2014 uproot a planted flora and free its plot.\nNo Lumen refund; the card keeps recharging."
	queue_redraw()


func update_state(selected_now: bool, cooldown_now: int, cooldown_total_now: int, affordable_now: bool, air_alert_now: bool = false) -> void:
	var alert_now: bool = air_capable and air_alert_now
	if selected != selected_now or cooldown_remaining != cooldown_now or cooldown_total != cooldown_total_now or affordable != affordable_now or air_alert != alert_now:
		selected = selected_now
		cooldown_remaining = cooldown_now
		cooldown_total = cooldown_total_now
		affordable = affordable_now
		air_alert = alert_now
		queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return

	var style: StyleBoxFlat
	if selected:
		style = _sb_selected
	elif button_pressed or (is_pressed() and _hovered):
		style = _sb_pressed
	elif _hovered:
		style = _sb_hover
	else:
		style = _sb_base
	draw_style_box(style, Rect2(Vector2.ZERO, size))

	# Soft accent tint along the top edge of the card.
	var accent: Color = Color(0.86, 0.74, 0.52, 1.0) if shovel_mode else (flora_def.placeholder_color if flora_def != null else COLOR_TEAL)
	draw_rect(Rect2(14.0, 4.0, w - 28.0, 3.0), Color(accent.r, accent.g, accent.b, 0.55 if not selected else 0.95))

	# Icon: hand-illustrated portrait when available, greybox fallback otherwise.
	var icon_center: Vector2 = Vector2(w * 0.5, h * 0.40)
	var icon_size: float = minf(w * 0.62, h * 0.56)
	if shovel_mode:
		PlaceholderArt.draw_shovel_icon(self, icon_center, 44.0)
	elif flora_def != null:
		var tex: Texture2D = ArtLibrary.flora_texture(flora_def.id)
		if tex != null:
			# Soft accent glow behind the portrait; portraits bob gently when hovered or selected.
			draw_circle(icon_center + Vector2(0.0, 4.0), icon_size * 0.50, Color(accent.r, accent.g, accent.b, 0.13 if not (selected or _hovered) else 0.22))
			var bob: float = sin(_anim_time * 2.6 + float(get_instance_id() % 7)) * (2.0 if (selected or _hovered) else 1.0)
			var draw_size: float = icon_size * (1.06 if (selected or _hovered) else 1.0)
			draw_texture_rect(tex, Rect2(icon_center.x - draw_size * 0.5, icon_center.y - draw_size * 0.5 + bob - 2.0, draw_size, draw_size), false, Color(1.0, 1.0, 1.0, 1.0 if affordable or selected else 0.86))
		else:
			PlaceholderArt.draw_flora(self, flora_def.id, icon_center, 46.0, accent, _anim_time + float(get_instance_id() % 7), 1.0)

	# Hotkey badge (top-left).
	draw_style_box(_sb_badge, Rect2(10.0, 10.0, 32.0, 28.0))
	_text_centered(hotkey_text, 26.0, 31.0, 19, COLOR_TEAL if not shovel_mode else COLOR_GOLD)

	# Cost badge (top-right) for flora cards. The badge is sized so the gem and
	# up to three digits never touch each other.
	if not shovel_mode and flora_def != null:
		var cost_w: float = 80.0
		var cost_x: float = w - cost_w - 10.0
		draw_style_box(_sb_cost, Rect2(cost_x, 10.0, cost_w, 28.0))
		var gem_center: Vector2 = Vector2(cost_x + 18.0, 24.0)
		draw_circle(gem_center, 7.5, COLOR_GOLD)
		draw_circle(gem_center + Vector2(-2.0, -2.0), 3.0, Color(1.0, 0.97, 0.86, 1.0))
		var cost_font: int = _fit_font_size(str(flora_def.cost), cost_w - 36.0, 20, 14)
		_text_centered(str(flora_def.cost), cost_x + 54.0, 31.5, cost_font, COLOR_GOLD)

	# Golden wing mark: this flora can hit flying Gloam. It pulses while a flyer
	# is on the field so the answer is obvious without reading the card.
	if not shovel_mode and flora_def != null and air_capable:
		var pulse: float = 0.0
		if air_alert:
			pulse = 0.55 + 0.45 * absf(sin(_anim_time * 4.2))
			if not selected:
				draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), Color(1.0, 0.86, 0.40, 0.45 + 0.40 * pulse), false, 3.0)
		PlaceholderArt.draw_wing_badge(self, Vector2(w - 26.0, h * 0.50), 15.0, pulse, 1.0 if (affordable or selected) else 0.72)

	# Name: auto-shrinks so long names ("Bramble Bulwark") always fit the card.
	var display_name: String = "Shovel" if shovel_mode else (flora_def.display_name if flora_def != null else "?")
	var name_color: Color = COLOR_AMBER if selected else COLOR_TEXT
	var name_font: int = _fit_font_size(display_name, w - 26.0, 25, 15)
	_text_centered(display_name, w * 0.5, h - 20.0, name_font, name_color, 5, Color(0.03, 0.04, 0.09, 0.9))

	# Cooldown veil rising from the bottom, with a seconds countdown.
	if not shovel_mode and cooldown_remaining > 0 and cooldown_total > 0:
		var fraction: float = clampf(float(cooldown_remaining) / float(cooldown_total), 0.0, 1.0)
		var veil_h: float = (h - 6.0) * fraction
		draw_rect(Rect2(4.0, h - 3.0 - veil_h, w - 8.0, veil_h), Color(0.03, 0.045, 0.09, 0.74))
		draw_line(Vector2(6.0, h - 3.0 - veil_h), Vector2(w - 6.0, h - 3.0 - veil_h), Color(1.0, 0.76, 0.48, 0.85), 2.0)
		var seconds: float = SimConstants.ticks_to_seconds(cooldown_remaining)
		_text_centered("%.1f" % seconds, w * 0.5, h * 0.47, 38, COLOR_AMBER, 8, Color(0.03, 0.04, 0.09, 0.95))
		_text_centered("recharging", w * 0.5, h * 0.47 + 22.0, 16, Color(0.86, 0.84, 0.80, 0.9), 5, Color(0.03, 0.04, 0.09, 0.9))

	# Not enough Lumen: dim veil (only when the card is otherwise ready).
	if not shovel_mode and not affordable and cooldown_remaining <= 0:
		draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), Color(0.06, 0.09, 0.18, 0.36))
		_text_centered("Need Lumen", w * 0.5, h * 0.47, 19, Color(0.95, 0.62, 0.56, 1.0), 6, Color(0.03, 0.04, 0.09, 0.95))


func _make_style(bg: Color, border: Color, border_width: int, radius: int, shadow: Color, shadow_size: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	if shadow_size > 0:
		style.shadow_color = shadow
		style.shadow_size = shadow_size
		style.shadow_offset = Vector2(0.0, 2.0)
	return style


## Largest font size in [minimum, start] whose rendered width fits max_width.
func _fit_font_size(text: String, max_width: float, start: int, minimum: int) -> int:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return start
	var font_size: int = start
	while font_size > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		font_size -= 1
	return font_size


func _text_centered(text: String, center_x: float, baseline_y: float, font_size: int, color: Color, outline_size: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos: Vector2 = Vector2(center_x - text_width * 0.5, baseline_y)
	if outline_size > 0:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, outline_color)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
