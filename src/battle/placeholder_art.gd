class_name PlaceholderArt
extends RefCounted
## Stylized greybox placeholder art drawn with CanvasItem primitives.
##
## Final illustrated sprites replace these in M2; until then every flora, enemy,
## projectile, and Lumen mote is drawn procedurally so the battle reads clearly
## without any external assets. Colors follow docs/ART_BIBLE.md.

const EYE_EMBER: Color = Color(0.84, 1.0, 0.36, 1.0)      # gloam_ember #D6FF5C
const MOON_LILAC: Color = Color(0.66, 0.61, 0.96, 1.0)    # moon_lilac #A99BF5
const LUMEN_GOLD: Color = Color(1.0, 0.80, 0.48, 1.0)     # lantern_gold #FFC878
const LUMEN_TEAL: Color = Color(0.56, 0.94, 0.78, 1.0)    # lumen_teal #8FF0C8
const LEAF_STEM: Color = Color(0.20, 0.48, 0.38, 1.0)     # leaf_deep/leaf_mid blend
const SHADOW: Color = Color(0.02, 0.03, 0.07, 1.0)


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)


static func draw_glow(ci: CanvasItem, center: Vector2, radius: float, color: Color, alpha: float = 1.0) -> void:
	if alpha <= 0.0 or radius <= 0.0:
		return
	ci.draw_circle(center, radius, with_alpha(color, 0.10 * alpha))
	ci.draw_circle(center, radius * 0.72, with_alpha(color, 0.13 * alpha))
	ci.draw_circle(center, radius * 0.46, with_alpha(color, 0.20 * alpha))


const WING_GOLD: Color = Color(1.0, 0.84, 0.38, 1.0)


## The shared "can hit flyers" mark: a golden disc with a white wing glyph and
## dark rim. Cards draw it on flyer-capable flora; flying enemies wear the same
## mark, so the answer to a flyer is read without words. `pulse` 0..1 adds a
## pulsing ring while a flyer is on the field; `dim` fades the whole badge.
static func draw_wing_badge(ci: CanvasItem, center: Vector2, radius: float, pulse: float = 0.0, dim: float = 1.0) -> void:
	if radius <= 0.0:
		return
	var a: float = clampf(dim, 0.0, 1.0)
	if pulse > 0.0:
		var ring_r: float = radius + 3.0 + 3.0 * pulse
		ci.draw_circle(center, radius + 6.0 + 4.0 * pulse, Color(WING_GOLD.r, WING_GOLD.g, WING_GOLD.b, 0.18 * pulse * a))
		ci.draw_arc(center, ring_r, 0.0, TAU, 24, Color(1.0, 0.94, 0.64, 0.9 * pulse * a), maxf(radius * 0.16, 1.8), true)
	var rim := Color(0.26, 0.17, 0.08, 0.95 * a)
	ci.draw_circle(center + Vector2(0.0, radius * 0.12), radius, Color(0.25, 0.16, 0.08, 0.35 * a))
	ci.draw_circle(center, radius, Color(rim.r, rim.g, rim.b, a))
	ci.draw_circle(center, radius - maxf(radius * 0.13, 1.2), Color(WING_GOLD.r, WING_GOLD.g, WING_GOLD.b, a))
	ci.draw_circle(center + Vector2(-radius * 0.30, -radius * 0.34), radius * 0.30, Color(1.0, 1.0, 0.86, 0.55 * a))
	# White wing glyph: two feathers sweeping up-right.
	var s: float = radius / 15.0
	var feather_top := PackedVector2Array([
		center + Vector2(-8.0, 1.5) * s, center + Vector2(-6.0, -5.0) * s, center + Vector2(0.0, -8.5) * s,
		center + Vector2(8.0, -7.0) * s, center + Vector2(2.0, -1.0) * s, center + Vector2(-2.0, 2.0) * s,
	])
	var feather_bottom := PackedVector2Array([
		center + Vector2(-7.5, 2.5) * s, center + Vector2(-2.0, 2.5) * s, center + Vector2(5.0, 2.0) * s,
		center + Vector2(6.5, 6.0) * s, center + Vector2(0.5, 8.0) * s, center + Vector2(-5.0, 6.5) * s,
	])
	ci.draw_colored_polygon(feather_top, Color(1.0, 0.99, 0.94, a))
	ci.draw_colored_polygon(feather_bottom, Color(1.0, 0.97, 0.88, a))
	ci.draw_line(center + Vector2(-5.5, 0.5) * s, center + Vector2(3.0, -4.0) * s, Color(0.82, 0.60, 0.22, 0.8 * a), maxf(1.2 * s, 1.0), true)


static func ellipse_points(center: Vector2, rx: float, ry: float, segments: int = 24) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		var angle: float = TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


static func draw_shadow(ci: CanvasItem, foot: Vector2, rx: float, ry: float, alpha: float = 0.30) -> void:
	ci.draw_colored_polygon(ellipse_points(foot, rx, ry, 18), with_alpha(SHADOW, alpha))


static func draw_leaf(ci: CanvasItem, base: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var direction: Vector2 = tip - base
	if direction.length_squared() < 0.0001:
		return
	var normal: Vector2 = Vector2(-direction.y, direction.x).normalized()
	var mid: Vector2 = base + direction * 0.52
	var points := PackedVector2Array([
		base,
		mid + normal * width * 0.5 + direction * 0.10,
		tip,
		mid - normal * width * 0.5 + direction * 0.10,
	])
	ci.draw_colored_polygon(points, color)


static func draw_triangle(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([a, b, c]), color)


## Draws one flora centred at `center` with nominal radius `r` (about 56 px at
## board scale). `alpha` fades the whole plant for pop-in animations.
static func draw_flora(ci: CanvasItem, kind: StringName, center: Vector2, r: float, color: Color, time: float, alpha: float = 1.0) -> void:
	if alpha <= 0.0 or r <= 0.0:
		return
	var sway: float = sin(time * 1.9 + center.x * 0.017) * r * 0.05
	var head: Vector2 = center + Vector2(sway, -r * 0.08)
	var ground: Vector2 = center + Vector2(0.0, r * 0.62)
	var stem: Color = with_alpha(LEAF_STEM.lightened(0.08), alpha)
	var stem_light: Color = with_alpha(LEAF_STEM.lightened(0.24), alpha)
	var body: Color = with_alpha(color, alpha)
	var dark: Color = with_alpha(color.darkened(0.30), alpha)
	var light: Color = with_alpha(color.lightened(0.24), alpha)
	var line_w: float = maxf(2.0, r * 0.10)

	match kind:
		&"lanternbud":
			ci.draw_line(ground, head, stem, maxf(3.0, r * 0.12), true)
			draw_leaf(ci, ground + Vector2(0.0, -r * 0.12), ground + Vector2(-r * 0.48, -r * 0.30), r * 0.32, stem)
			draw_leaf(ci, ground + Vector2(0.0, -r * 0.12), ground + Vector2(r * 0.48, -r * 0.30), r * 0.32, stem)
			var pulse: float = 0.78 + 0.22 * sin(time * 2.6 + center.x * 0.01)
			draw_glow(ci, head, r * 1.18 * (0.92 + 0.08 * pulse), color, alpha * (0.72 + 0.28 * pulse))
			ci.draw_circle(head, r * 0.40, body)
			ci.draw_circle(head + Vector2(-r * 0.10, -r * 0.10), r * 0.22, light)
			ci.draw_circle(head + Vector2(-r * 0.14, -r * 0.14), r * 0.08, Color(1.0, 1.0, 0.95, alpha * 0.85))
			draw_triangle(ci, head + Vector2(-r * 0.30, -r * 0.28), head + Vector2(0.0, -r * 0.54), head + Vector2(r * 0.30, -r * 0.28), stem)
			ci.draw_line(head + Vector2(-r * 0.22, r * 0.36), head + Vector2(r * 0.22, r * 0.36), dark, line_w, true)
		&"thistle_slinger":
			draw_leaf(ci, ground, ground + Vector2(-r * 0.64, -r * 0.32), r * 0.36, stem)
			draw_leaf(ci, ground, ground + Vector2(r * 0.64, -r * 0.32), r * 0.36, stem)
			draw_leaf(ci, ground + Vector2(0.0, -r * 0.05), ground + Vector2(-r * 0.36, -r * 0.62), r * 0.28, stem_light)
			draw_leaf(ci, ground + Vector2(0.0, -r * 0.05), ground + Vector2(r * 0.36, -r * 0.62), r * 0.28, stem_light)
			ci.draw_line(ground, head + Vector2(0.0, r * 0.2), stem, maxf(3.0, r * 0.11), true)
			# Ring of thorns around the seed head.
			for i in 12:
				var angle: float = TAU * float(i) / 12.0 + 0.13
				var direction: Vector2 = Vector2(cos(angle), sin(angle))
				var side: Vector2 = Vector2(-direction.y, direction.x)
				var base_a: Vector2 = head + direction * r * 0.28 + side * r * 0.11
				var base_b: Vector2 = head + direction * r * 0.28 - side * r * 0.11
				var tip: Vector2 = head + direction * r * 0.62
				draw_triangle(ci, base_a, tip, base_b, light if i % 2 == 0 else dark)
			ci.draw_circle(head, r * 0.34, body)
			ci.draw_circle(head + Vector2(-r * 0.08, -r * 0.08), r * 0.15, light)
			# Sling pouch on the right (the shooting side).
			ci.draw_circle(head + Vector2(r * 0.44, r * 0.08), r * 0.18, dark)
			ci.draw_circle(head + Vector2(r * 0.48, r * 0.04), r * 0.09, light)
		&"bramble_bulwark":
			ci.draw_circle(center + Vector2(-r * 0.38, r * 0.12), r * 0.50, dark)
			ci.draw_circle(center + Vector2(r * 0.38, r * 0.12), r * 0.50, dark)
			ci.draw_circle(center + Vector2(0.0, -r * 0.04), r * 0.60, body)
			ci.draw_circle(center + Vector2(-r * 0.12, -r * 0.16), r * 0.34, light)
			for i in 10:
				var angle: float = TAU * (float(i) + 0.5) / 10.0
				var direction: Vector2 = Vector2(cos(angle), sin(angle) * 0.8).normalized()
				var base_p: Vector2 = center + Vector2(direction.x * r * 0.60, direction.y * r * 0.50 + r * 0.06)
				var side: Vector2 = Vector2(-direction.y, direction.x) * r * 0.11
				var tip: Vector2 = base_p + direction * r * 0.34
				draw_triangle(ci, base_p + side, tip, base_p - side, light)
			ci.draw_arc(center + Vector2(0.0, r * 0.08), r * 0.30, PI * 0.12, PI * 0.88, 10, Color(0.14, 0.09, 0.07, alpha * 0.65), line_w, true)
		&"cinderbloom":
			draw_leaf(ci, ground, ground + Vector2(-r * 0.56, -r * 0.28), r * 0.36, stem)
			draw_leaf(ci, ground, ground + Vector2(r * 0.56, -r * 0.28), r * 0.36, stem)
			ci.draw_line(ground, head + Vector2(0.0, r * 0.18), stem, maxf(3.0, r * 0.12), true)
			var pulse: float = 0.80 + 0.20 * sin(time * 3.1 + center.x * 0.02)
			draw_glow(ci, head, r * 1.25 * pulse, color, alpha * 0.85)
			for i in 6:
				var angle: float = TAU * float(i) / 6.0 + time * 0.12
				var petal_center: Vector2 = head + Vector2(cos(angle), sin(angle)) * r * 0.34
				ci.draw_circle(petal_center, r * 0.24, body if i % 2 == 0 else light)
			ci.draw_circle(head, r * 0.27, Color(1.0, 0.86, 0.45, alpha))
			ci.draw_circle(head + Vector2(-r * 0.05, -r * 0.05), r * 0.12, Color(1.0, 0.97, 0.80, alpha))
		&"frostfern":
			# Fallback: crystal-blue fronds radiating from a frosted core.
			for i in 7:
				var angle: float = -PI + PI * float(i) / 6.0
				var tip: Vector2 = ground + Vector2(cos(angle) * r * 0.78, sin(angle) * r * 0.82 - r * 0.08)
				draw_leaf(ci, ground + Vector2(0.0, -r * 0.08), tip, r * 0.26, stem.lightened(0.35) if i % 2 == 0 else stem.lightened(0.18))
			draw_glow(ci, head, r * 0.9, Color(0.76, 0.94, 1.0, 1.0), alpha * 0.8)
			ci.draw_circle(head + Vector2(0.0, r * 0.10), r * 0.28, Color(0.70, 0.92, 1.0, alpha))
			ci.draw_circle(head + Vector2(-r * 0.06, r * 0.03), r * 0.13, Color(1.0, 1.0, 1.0, alpha * 0.9))
		&"twinbell":
			# Fallback: two bells on leaning stems.
			ci.draw_line(ground, head + Vector2(-r * 0.34, -r * 0.06), stem, maxf(3.0, r * 0.10), true)
			ci.draw_line(ground, head + Vector2(r * 0.34, -r * 0.06), stem, maxf(3.0, r * 0.10), true)
			for side in [-1.0, 1.0]:
				var bell: Vector2 = head + Vector2(side * r * 0.40, r * 0.04)
				ci.draw_circle(bell, r * 0.26, light if side < 0.0 else body)
				ci.draw_circle(bell + Vector2(-r * 0.06, -r * 0.08), r * 0.10, Color(1.0, 1.0, 1.0, alpha * 0.55))
				ci.draw_circle(bell + Vector2(0.0, -r * 0.30), r * 0.07, body.lightened(0.3))
			ci.draw_circle(ground + Vector2(0.0, -r * 0.22), r * 0.14, body)
		&"caltrop_creeper":
			# Fallback: low thorny mound hugging the ground.
			ci.draw_colored_polygon(ellipse_points(center + Vector2(0.0, r * 0.26), r * 0.74, r * 0.36, 20), body)
			for i in 7:
				var angle: float = -PI + PI * float(i) / 6.0
				var dir: Vector2 = Vector2(cos(angle), sin(angle) * 0.9)
				var base_p: Vector2 = center + Vector2(dir.x * r * 0.46, dir.y * r * 0.24 + r * 0.18)
				var side: Vector2 = Vector2(-dir.y, dir.x) * r * 0.09
				draw_triangle(ci, base_p + side, base_p + dir * r * 0.34, base_p - side, light)
			ci.draw_circle(center + Vector2(-r * 0.18, r * 0.24), r * 0.07, with_alpha(EYE_EMBER, alpha))
			ci.draw_circle(center + Vector2(r * 0.18, r * 0.24), r * 0.07, with_alpha(EYE_EMBER, alpha))
		&"heartroot":
			# Fallback: rose heart bulb with a glowing core.
			for i in 4:
				var root_dir: Vector2 = Vector2(-0.6 + 0.4 * float(i), 1.0).normalized()
				ci.draw_line(center + Vector2(0.0, r * 0.30), center + Vector2(0.0, r * 0.30) + root_dir * r * 0.44, dark, maxf(3.0, r * 0.11), true)
			ci.draw_circle(center + Vector2(-r * 0.24, -r * 0.08), r * 0.36, body)
			ci.draw_circle(center + Vector2(r * 0.24, -r * 0.08), r * 0.36, body)
			draw_triangle(ci, center + Vector2(-r * 0.56, r * 0.08), center + Vector2(0.0, r * 0.62), center + Vector2(r * 0.56, r * 0.08), body)
			var glow_p: float = 0.75 + 0.25 * sin(time * 3.0 + center.x * 0.01)
			draw_glow(ci, center + Vector2(0.0, r * 0.04), r * 0.62 * glow_p, LUMEN_GOLD, alpha)
			ci.draw_circle(center + Vector2(0.0, r * 0.04), r * 0.18, Color(1.0, 0.95, 0.78, alpha))
		_:
			ci.draw_circle(center, r * 0.6, body)


## Draws one enemy facing left. `tick_phase` is derived from simulation ticks so
## walk cycles freeze with pause; `lunge` (0..1) shifts the body left on a bite.
static func draw_enemy(ci: CanvasItem, kind: StringName, center: Vector2, r: float, color: Color, tick_phase: float, alpha: float = 1.0, lunge: float = 0.0) -> void:
	if alpha <= 0.0 or r <= 0.0:
		return
	var body: Color = with_alpha(color, alpha)
	var rim: Color = with_alpha(MOON_LILAC, alpha * 0.50)
	var rim_w: float = maxf(2.0, r * 0.06)
	var eye: Color = with_alpha(EYE_EMBER, alpha)
	var light: Color = with_alpha(color.lightened(0.24), alpha)
	var lunge_px: float = lunge * r * 0.22

	match kind:
		&"skitter":
			var bob: float = sin(tick_phase * 1.6) * r * 0.04
			var c: Vector2 = center + Vector2(-lunge_px, bob)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.72), r * 0.62, r * 0.15, 0.28 * alpha)
			for side in [-1.0, 1.0]:
				for k in 3:
					var root: Vector2 = c + Vector2(-r * 0.30 + float(k) * r * 0.30, r * 0.10)
					var swing: float = sin(tick_phase * 2.1 + float(k) * 1.3 + (0.0 if side < 0.0 else 0.9)) * r * 0.12
					var knee: Vector2 = root + Vector2(-r * 0.14 + float(k) * r * 0.10 + swing * 0.5, r * 0.34)
					var foot: Vector2 = knee + Vector2(r * 0.08 + swing, r * 0.24)
					ci.draw_line(root, knee, with_alpha(color.lightened(0.14), alpha), maxf(2.0, r * 0.10), true)
					ci.draw_line(knee, foot, body, maxf(2.0, r * 0.08), true)
			# Back bristles.
			for k in 3:
				var base_x: float = -r * 0.18 + float(k) * r * 0.20
				draw_triangle(ci, c + Vector2(base_x - r * 0.08, -r * 0.28), c + Vector2(base_x + r * 0.04, -r * 0.58), c + Vector2(base_x + r * 0.10, -r * 0.26), body)
			ci.draw_colored_polygon(ellipse_points(c + Vector2(0.0, -r * 0.02), r * 0.60, r * 0.40, 20), body)
			ci.draw_arc(c + Vector2(0.0, -r * 0.02), r * 0.60, -PI * 0.62, -PI * 0.08, 10, rim, rim_w, true)
			draw_glow(ci, c + Vector2(-r * 0.34, -r * 0.10), r * 0.18, EYE_EMBER, alpha * 0.7)
			ci.draw_circle(c + Vector2(-r * 0.34, -r * 0.10), r * 0.075, eye)
			ci.draw_circle(c + Vector2(-r * 0.14, -r * 0.12), r * 0.060, eye)
		&"barkback":
			var bob: float = sin(tick_phase * 0.8) * r * 0.05
			var c: Vector2 = center + Vector2(-lunge_px, bob)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.74), r * 0.76, r * 0.18, 0.34 * alpha)
			for dx in [-0.44, -0.16, 0.22, 0.46]:
				ci.draw_circle(Vector2(center.x + float(dx) * r - lunge_px, center.y + r * 0.56 + bob * 0.3), r * 0.17, with_alpha(color.darkened(0.25), alpha))
			# Bark spikes on the back.
			draw_triangle(ci, c + Vector2(-r * 0.34, -r * 0.48), c + Vector2(-r * 0.24, -r * 0.92), c + Vector2(-r * 0.04, -r * 0.52), body)
			draw_triangle(ci, c + Vector2(r * 0.08, -r * 0.52), c + Vector2(r * 0.30, -r * 0.88), c + Vector2(r * 0.38, -r * 0.42), body)
			ci.draw_colored_polygon(ellipse_points(c + Vector2(0.0, -r * 0.04), r * 0.74, r * 0.60, 26), body)
			# Bark plates.
			var plate: Color = with_alpha(color.lightened(0.22), alpha * 0.85)
			for i in 3:
				var plate_center: Vector2 = c + Vector2(r * (0.30 - float(i) * 0.28), -r * 0.06)
				ci.draw_arc(plate_center, r * 0.44, -PI * 0.92, -PI * 0.18, 10, plate, maxf(2.0, r * 0.075), true)
			# Front shoulder plate facing the garden (left).
			ci.draw_colored_polygon(ellipse_points(c + Vector2(-r * 0.50, r * 0.02), r * 0.24, r * 0.42, 16), with_alpha(color.lightened(0.10), alpha))
			ci.draw_arc(c + Vector2(0.0, -r * 0.04), r * 0.74, -PI * 0.66, -PI * 0.04, 14, rim, rim_w, true)
			draw_glow(ci, c + Vector2(-r * 0.42, -r * 0.14), r * 0.16, EYE_EMBER, alpha * 0.7)
			ci.draw_circle(c + Vector2(-r * 0.42, -r * 0.14), r * 0.065, eye)
			ci.draw_circle(c + Vector2(-r * 0.22, -r * 0.18), r * 0.055, eye)
		&"gloam_moth":
			var flap: float = sin(tick_phase * 2.4) * r * 0.20
			var c: Vector2 = center + Vector2(-lunge_px, -r * 0.30 + sin(tick_phase * 1.2) * r * 0.06)
			# Lifted wings.
			draw_triangle(ci, c + Vector2(-r * 0.10, 0.0), c + Vector2(-r * 0.92, -r * 0.56 + flap), c + Vector2(-r * 0.36, r * 0.34), with_alpha(color.lightened(0.24), alpha * 0.92))
			draw_triangle(ci, c + Vector2(r * 0.10, 0.0), c + Vector2(r * 0.88, -r * 0.60 + flap), c + Vector2(r * 0.40, r * 0.36), with_alpha(color.lightened(0.12), alpha * 0.92))
			ci.draw_colored_polygon(ellipse_points(c + Vector2(r * 0.06, r * 0.16), r * 0.24, r * 0.44, 16), body)
			ci.draw_circle(c + Vector2(-r * 0.10, -r * 0.24), r * 0.26, body.lightened(0.18))
			ci.draw_circle(c + Vector2(-r * 0.26, -r * 0.46), r * 0.10, with_alpha(EYE_EMBER, alpha * 0.85))
			ci.draw_circle(c + Vector2(r * 0.06, -r * 0.46), r * 0.10, with_alpha(EYE_EMBER, alpha * 0.85))
			draw_glow(ci, c + Vector2(-r * 0.22, -r * 0.14), r * 0.20, EYE_EMBER, alpha * 0.6)
			ci.draw_circle(c + Vector2(-r * 0.22, -r * 0.14), r * 0.07, eye)
			ci.draw_circle(c + Vector2(-r * 0.02, -r * 0.14), r * 0.06, eye)
		&"burrower":
			var c: Vector2 = center + Vector2(-lunge_px, sin(tick_phase * 1.0) * r * 0.04)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.62), r * 0.70, r * 0.18, 0.30 * alpha)
			ci.draw_circle(c + Vector2(r * 0.08, r * 0.10), r * 0.56, body)
			ci.draw_circle(c + Vector2(-r * 0.30, r * 0.02), r * 0.34, body.lightened(0.12))
			ci.draw_circle(c + Vector2(-r * 0.60, r * 0.06), r * 0.13, with_alpha(Color(0.90, 0.56, 0.62), alpha))
			# Digging claws.
			draw_triangle(ci, c + Vector2(-r * 0.30, r * 0.34), c + Vector2(-r * 0.84, r * 0.56), c + Vector2(-r * 0.36, r * 0.58), light)
			draw_triangle(ci, c + Vector2(-r * 0.18, r * 0.46), c + Vector2(-r * 0.62, r * 0.74), c + Vector2(-r * 0.18, r * 0.66), light)
			draw_glow(ci, c + Vector2(-r * 0.34, -r * 0.08), r * 0.14, EYE_EMBER, alpha * 0.6)
			ci.draw_circle(c + Vector2(-r * 0.34, -r * 0.08), r * 0.06, eye)
		&"bloater":
			var c: Vector2 = center + Vector2(-lunge_px, sin(tick_phase * 1.3) * r * 0.07)
			var swell: float = 1.0 + 0.04 * sin(tick_phase * 2.8)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.68), r * 0.62, r * 0.16, 0.30 * alpha)
			ci.draw_circle(c + Vector2(-r * 0.34, r * 0.56), r * 0.14, body.darkened(0.2))
			ci.draw_circle(c + Vector2(r * 0.34, r * 0.56), r * 0.14, body.darkened(0.2))
			draw_glow(ci, c, r * 1.05 * swell, body.lightened(0.3), alpha * 0.5)
			ci.draw_colored_polygon(ellipse_points(c, r * 0.64 * swell, r * 0.60 * swell, 24), body)
			ci.draw_circle(c + Vector2(-r * 0.22, -r * 0.24), r * 0.18, light)
			ci.draw_circle(c + Vector2(r * 0.26, -r * 0.10), r * 0.13, light)
			ci.draw_circle(c + Vector2(r * 0.20, r * 0.30), r * 0.10, light)
			ci.draw_circle(c + Vector2(-r * 0.30, -r * 0.08), r * 0.075, eye)
			ci.draw_circle(c + Vector2(-r * 0.06, -r * 0.10), r * 0.065, eye)
		&"rootbound_stag":
			var c: Vector2 = center + Vector2(-lunge_px, sin(tick_phase * 0.6) * r * 0.04)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.70), r * 0.80, r * 0.18, 0.38 * alpha)
			# Sweeping antlers.
			for side in [-1.0, 1.0]:
				var root: Vector2 = c + Vector2(side * r * 0.22, -r * 0.42)
				var mid: Vector2 = root + Vector2(side * r * 0.30, -r * 0.42)
				var tip: Vector2 = root + Vector2(side * r * 0.58, -r * 0.74)
				ci.draw_line(root, mid, with_alpha(color.lightened(0.22), alpha), maxf(3.0, r * 0.12), true)
				ci.draw_line(mid, tip, with_alpha(color.lightened(0.10), alpha), maxf(2.5, r * 0.09), true)
				ci.draw_line(mid, mid + Vector2(side * r * 0.22, -r * 0.18), with_alpha(color.lightened(0.10), alpha), maxf(2.5, r * 0.08), true)
			ci.draw_colored_polygon(ellipse_points(c + Vector2(r * 0.10, r * 0.10), r * 0.72, r * 0.54, 24), body)
			ci.draw_circle(c + Vector2(-r * 0.46, r * 0.0), r * 0.34, body.lightened(0.08))
			ci.draw_circle(c + Vector2(-r * 0.76, r * 0.12), r * 0.14, body.lightened(0.16))
			ci.draw_arc(c + Vector2(r * 0.08, r * 0.06), r * 0.66, -PI * 0.70, -PI * 0.10, 14, rim, rim_w, true)
			# Glowing weak node.
			draw_glow(ci, c + Vector2(r * 0.22, r * 0.14), r * 0.30, LUMEN_GOLD, alpha * 0.8)
			ci.draw_circle(c + Vector2(r * 0.22, r * 0.14), r * 0.12, Color(1.0, 0.86, 0.52, alpha))
			draw_glow(ci, c + Vector2(-r * 0.48, -r * 0.08), r * 0.16, EYE_EMBER, alpha * 0.7)
			ci.draw_circle(c + Vector2(-r * 0.48, -r * 0.08), r * 0.08, eye)
		_:  # gloamling
			var bob: float = sin(tick_phase) * r * 0.07
			var c: Vector2 = center + Vector2(-lunge_px, bob)
			draw_shadow(ci, Vector2(center.x, center.y + r * 0.78), r * 0.56, r * 0.16, 0.30 * alpha)
			# Drooping hood wisps.
			draw_triangle(ci, c + Vector2(-r * 0.22, -r * 0.44), c + Vector2(-r * 0.40, -r * 0.94), c + Vector2(r * 0.02, -r * 0.54), body)
			draw_triangle(ci, c + Vector2(r * 0.08, -r * 0.50), c + Vector2(r * 0.38, -r * 0.84), c + Vector2(r * 0.34, -r * 0.34), body)
			ci.draw_colored_polygon(ellipse_points(c, r * 0.58, r * 0.68, 24), body)
			ci.draw_arc(c, r * 0.58, -PI * 0.66, -PI * 0.05, 12, rim, rim_w, true)
			# Trailing Gloam drip.
			ci.draw_circle(c + Vector2(r * 0.42, r * 0.28 + sin(tick_phase * 0.7) * r * 0.06), r * 0.15, body)
			# Eyes (emissive gloam_ember).
			draw_glow(ci, c + Vector2(-r * 0.27, -r * 0.10), r * 0.22, EYE_EMBER, alpha * 0.75)
			ci.draw_circle(c + Vector2(-r * 0.27, -r * 0.10), r * 0.085, eye)
			ci.draw_circle(c + Vector2(-r * 0.02, -r * 0.15), r * 0.070, eye)
			# Little feet.
			var foot_l: Vector2 = Vector2(center.x - r * 0.26 - lunge_px + sin(tick_phase * 1.0 + 0.6) * r * 0.08, center.y + r * 0.66)
			var foot_r: Vector2 = Vector2(center.x + r * 0.20 - lunge_px - sin(tick_phase * 1.0) * r * 0.08, center.y + r * 0.66)
			ci.draw_circle(foot_l, r * 0.13, body)
			ci.draw_circle(foot_r, r * 0.13, body)


const STAR_INK: Color = Color(0.16, 0.08, 0.22, 1.0)      # deep plum outline, kin to the sprite ink
const STAR_GOLD: Color = Color(1.0, 0.78, 0.24, 1.0)
const STAR_CREAM: Color = Color(1.0, 0.94, 0.62, 1.0)


static func star_points(center: Vector2, outer: float, inner: float, points: int = 5, rotation: float = -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var angle: float = rotation + PI * float(i) / float(points)
		var radius: float = outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts


## Draws a Lumen star: a chunky golden five-point star with a thick plum ink
## outline, cream-lit face and white glint, so it stays readable over any
## background — including Lanternbud's own golden bulb — and under the Dusk tint.
static func draw_lumen_mote(ci: CanvasItem, center: Vector2, r: float, time: float, highlighted: bool = false, alpha: float = 1.0) -> void:
	if alpha <= 0.0 or r <= 0.0:
		return
	var pulse: float = 0.88 + 0.12 * sin(time * 3.4 + center.x * 0.02)
	var wobble: float = sin(time * 1.8 + center.y * 0.03) * 0.10
	# Soft warm halo (a touch stronger so the star glows over light lawns).
	draw_glow(ci, center, r * (2.7 if highlighted else 2.3) * pulse, LUMEN_GOLD, alpha * 1.4)
	# Dark backing disc: separates the bright star from bright lawns.
	ci.draw_circle(center, r * (1.36 if highlighted else 1.26), Color(STAR_INK.r, STAR_INK.g, STAR_INK.b, 0.26 * alpha))
	# Twinkling mini-sparkles orbiting the star.
	for i in 3:
		var sa: float = time * 1.3 + float(i) * TAU / 3.0 + center.x * 0.01
		var sr: float = r * (1.72 + 0.16 * sin(time * 4.0 + float(i) * 2.0))
		var sp: Vector2 = center + Vector2(cos(sa), sin(sa)) * sr
		var s_alpha: float = maxf(0.0, 0.55 + 0.45 * sin(time * 5.0 + float(i) * 1.9)) * alpha
		ci.draw_colored_polygon(star_points(sp, r * 0.36, r * 0.11, 4, 0.0), Color(1.0, 0.98, 0.84, s_alpha))
	# Thick plum ink outline (a larger dark star behind the bright one).
	var rot: float = -PI * 0.5 + wobble
	var outer: float = r * (1.30 if highlighted else 1.20) * pulse
	var inner: float = outer * 0.56
	ci.draw_colored_polygon(star_points(center, outer * 1.27, inner * 1.27, 5, rot), with_alpha(STAR_INK, alpha))
	# Filled golden star, then a cream-lit star nudged toward the light.
	ci.draw_colored_polygon(star_points(center, outer, inner, 5, rot), with_alpha(STAR_GOLD, alpha))
	ci.draw_colored_polygon(star_points(center + Vector2(-r * 0.09, -r * 0.11), outer * 0.66, inner * 0.66, 5, rot), with_alpha(STAR_CREAM, alpha))
	# Hot white core + specular glint.
	ci.draw_circle(center + Vector2(-r * 0.03, -r * 0.04), r * 0.30, Color(1.0, 0.99, 0.92, alpha))
	ci.draw_circle(center + Vector2(-r * 0.15, -r * 0.19), r * 0.13, Color(1.0, 1.0, 1.0, alpha))


## Direct projectiles (flying right). `kind` selects the look.
static func draw_projectile(ci: CanvasItem, kind: StringName, pos: Vector2, r: float, alpha: float = 1.0) -> void:
	match kind:
		&"ember":
			draw_glow(ci, pos, r * 2.6, Color(1.0, 0.55, 0.25, 1.0), alpha)
			ci.draw_circle(pos, r * 0.80, Color(1.0, 0.52, 0.22, alpha))
			ci.draw_circle(pos + Vector2(-r * 0.12, -r * 0.12), r * 0.42, Color(1.0, 0.86, 0.48, alpha))
			ci.draw_circle(pos + Vector2(-r * 0.18, -r * 0.18), r * 0.16, Color(1.0, 0.98, 0.86, alpha))
		&"petal":
			# Twinbell petal: soft lilac-gold dart with a twin glow trail.
			draw_glow(ci, pos, r * 2.4, Color(0.95, 0.72, 1.0, 1.0), alpha * 0.9)
			ci.draw_line(pos - Vector2(r * 3.2, 0.0), pos, Color(1.0, 0.80, 0.50, alpha * 0.55), maxf(2.0, r * 0.42), true)
			ci.draw_line(pos - Vector2(r * 2.2, r * 0.3), pos + Vector2(r * 0.2, r * 0.2), Color(0.78, 0.64, 1.0, alpha * 0.55), maxf(2.0, r * 0.34), true)
			ci.draw_colored_polygon(PackedVector2Array([
				pos + Vector2(r * 1.2, 0.0), pos + Vector2(0.0, -r * 0.70), pos + Vector2(-r * 0.9, -r * 0.2),
				pos + Vector2(-r * 0.5, 0.0), pos + Vector2(-r * 0.9, r * 0.2), pos + Vector2(0.0, r * 0.70),
			]), Color(0.93, 0.78, 1.0, alpha))
			ci.draw_circle(pos + Vector2(r * 0.1, 0.0), r * 0.32, Color(1.0, 0.94, 0.80, alpha))
		_:
			# Thistle thorn: small forward-pointing diamond with a speed streak.
			var trail_start: Vector2 = pos - Vector2(r * 3.0, 0.0)
			ci.draw_line(trail_start, pos, Color(0.56, 0.94, 0.78, alpha * 0.55), maxf(2.0, r * 0.42), true)
			var tip: Vector2 = pos + Vector2(r * 1.15, 0.0)
			var back: Vector2 = pos - Vector2(r * 0.85, 0.0)
			ci.draw_colored_polygon(PackedVector2Array([
				tip, pos + Vector2(-r * 0.10, -r * 0.62), back, pos + Vector2(-r * 0.10, r * 0.62),
			]), Color(0.42, 0.82, 0.58, alpha))
			ci.draw_circle(pos + Vector2(r * 0.08, 0.0), r * 0.26, Color(0.82, 1.0, 0.86, alpha))


## Wardstone pillar at the left edge of a lane.
static func draw_wardstone(ci: CanvasItem, center: Vector2, r: float, armed: bool, time: float, flash: float = 0.0) -> void:
	var stone: Color = Color(0.42, 0.44, 0.58, 1.0)
	var stone_light: Color = Color(0.58, 0.60, 0.74, 1.0)
	var stone_dark: Color = Color(0.26, 0.28, 0.40, 1.0)
	draw_shadow(ci, center + Vector2(0.0, r * 0.92), r * 0.82, r * 0.24, 0.36)
	# Pedestal and pillar.
	ci.draw_colored_polygon(ellipse_points(center + Vector2(0.0, r * 0.74), r * 0.82, r * 0.30, 20), stone_dark)
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.46, r * 0.74), center + Vector2(-r * 0.34, -r * 0.42),
		center + Vector2(r * 0.34, -r * 0.42), center + Vector2(r * 0.46, r * 0.74),
	]), stone)
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.46, r * 0.74), center + Vector2(-r * 0.34, -r * 0.42),
		center + Vector2(-r * 0.10, -r * 0.42), center + Vector2(-r * 0.16, r * 0.74),
	]), stone_light)
	# Capstone.
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.48, -r * 0.42), center + Vector2(0.0, -r * 0.92),
		center + Vector2(r * 0.48, -r * 0.42), center + Vector2(0.0, -r * 0.20),
	]), stone_light if armed else stone_dark)
	# Core gem.
	var gem: Vector2 = center + Vector2(0.0, r * 0.12)
	if armed:
		var pulse: float = 0.78 + 0.22 * sin(time * 2.2 + center.y * 0.02)
		draw_glow(ci, gem, r * 1.25 * pulse * (1.0 + flash * 0.8), LUMEN_TEAL, 0.9 + flash)
		ci.draw_circle(gem, r * 0.26, LUMEN_TEAL)
		ci.draw_circle(gem + Vector2(-r * 0.07, -r * 0.07), r * 0.12, Color(0.92, 1.0, 0.96, 1.0))
	else:
		ci.draw_circle(gem, r * 0.24, Color(0.10, 0.11, 0.16, 1.0))
		ci.draw_line(gem + Vector2(-r * 0.16, -r * 0.14), gem + Vector2(r * 0.10, r * 0.16), stone_dark, maxf(2.0, r * 0.07), true)
	if flash > 0.0:
		ci.draw_arc(gem, r * (0.6 + (1.0 - flash) * 1.6), 0.0, TAU, 28, Color(0.72, 1.0, 0.88, flash), maxf(2.0, r * 0.12), true)


## Simple shovel icon for the tool card.
static func draw_shovel_icon(ci: CanvasItem, center: Vector2, r: float, color: Color = Color(0.86, 0.74, 0.52, 1.0)) -> void:
	var handle_color: Color = Color(0.55, 0.40, 0.26, 1.0)
	ci.draw_line(center + Vector2(-r * 0.42, -r * 0.52), center + Vector2(r * 0.08, r * 0.06), handle_color, maxf(4.0, r * 0.16), true)
	ci.draw_circle(center + Vector2(-r * 0.50, -r * 0.60), r * 0.16, handle_color)
	ci.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.08, r * 0.12), center + Vector2(r * 0.52, -r * 0.26),
		center + Vector2(r * 0.80, r * 0.14), center + Vector2(r * 0.34, r * 0.72),
	]), color)
	ci.draw_line(center + Vector2(r * 0.36, r * 0.02), center + Vector2(r * 0.60, r * 0.26), color.darkened(0.28), maxf(2.0, r * 0.07), true)
