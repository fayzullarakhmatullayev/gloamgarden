extends Node2D
## M0 rendering baseline benchmark.
##
## Usage (requires a real display and GPU — NOT --headless):
##   godot --path . res://src/dev/benchmark.tscn
##   godot --path . res://src/dev/benchmark.tscn -- --duration=8
##
## Renders a synthetic 2D HDR scene at 1920x1080 with vsync disabled:
## 420 additive glow sprites, bloom via WorldEnvironment, a moving PointLight2D,
## and an animated fullscreen shader. Reports average FPS and 1% low FPS.
## Target: average >= 60 fps and 1% low >= 50 fps (see docs/PLAN.md section 4.4).

const ORB_SHADER: Shader = preload("res://src/vfx/shaders/bench_orb.gdshader")
const MENU_BG_SHADER: Shader = preload("res://src/vfx/shaders/menu_background.gdshader")

const ORB_COUNT: int = 420
const WARMUP_FRAMES: int = 90
const DEFAULT_DURATION: float = 8.0
const TARGET_AVG_FPS: float = 60.0
const TARGET_ONE_PERCENT_LOW_FPS: float = 50.0

var _duration: float = DEFAULT_DURATION
var _warmup_left: int = WARMUP_FRAMES
var _elapsed: float = 0.0
var _last_frame_usec: int = 0
var _frame_usec: PackedInt64Array = PackedInt64Array()
var _finished: bool = false

var _center: Vector2 = Vector2(960.0, 540.0)
var _anim_time: float = 0.0
var _light: PointLight2D
var _orb_nodes: Array[Sprite2D] = []
var _orb_angles: PackedFloat32Array = PackedFloat32Array()
var _orb_radii: PackedFloat32Array = PackedFloat32Array()
var _orb_speeds: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_parse_args()

	if DisplayServer.get_name() == "headless":
		print("[benchmark] A rendering display is required. Run without --headless.")
		get_tree().quit(2)
		return

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var window: Window = get_window()
	window.size = Vector2i(1920, 1080)
	window.title = "Gloamgarden - M0 Render Benchmark"

	_build_environment()
	_build_orbs()
	_last_frame_usec = Time.get_ticks_usec()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--duration="):
			_duration = clampf(float(arg.get_slice("=", 1)), 2.0, 30.0)


func _build_environment() -> void:
	# Animated dusk backdrop (same shader as the title screen).
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var background := ColorRect.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_material := ShaderMaterial.new()
	bg_material.shader = MENU_BG_SHADER
	background.material = bg_material
	layer.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 2D HDR bloom.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CANVAS
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.15
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world_environment := WorldEnvironment.new()
	world_environment.name = "BenchEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	# Moving 2D light.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.35, Color(1.0, 1.0, 1.0, 0.65))
	var radial_texture := GradientTexture2D.new()
	radial_texture.gradient = gradient
	radial_texture.width = 256
	radial_texture.height = 256
	radial_texture.fill = GradientTexture2D.FILL_RADIAL
	radial_texture.fill_from = Vector2(0.5, 0.5)
	radial_texture.fill_to = Vector2(1.0, 0.5)

	_light = PointLight2D.new()
	_light.name = "MovingLight"
	_light.texture = radial_texture
	_light.texture_scale = 6.0
	_light.energy = 1.2
	_light.color = Color(0.76, 0.9, 1.0)
	_light.position = _center
	add_child(_light)

	# Keep the texture alive for the orbs built after this call.
	_light.set_meta("radial_texture", radial_texture)


func _build_orbs() -> void:
	var radial_texture: Texture2D = _light.get_meta("radial_texture") as Texture2D

	var palette: Array[Color] = [
		Color(0.45, 0.95, 0.78),
		Color(1.0, 0.72, 0.38),
		Color(0.66, 0.62, 1.0),
	]
	var materials: Array[ShaderMaterial] = []
	for i in palette.size():
		var material := ShaderMaterial.new()
		material.shader = ORB_SHADER
		material.set_shader_parameter("tint", palette[i])
		material.set_shader_parameter("phase", float(i) * 2.1)
		material.set_shader_parameter("intensity", 1.8)
		materials.append(material)

	for i in ORB_COUNT:
		var sprite := Sprite2D.new()
		sprite.texture = radial_texture
		sprite.material = materials[i % materials.size()]
		sprite.z_index = 1

		var angle: float = TAU * float(i) / float(ORB_COUNT) * 5.0
		var radius: float = 110.0 + fmod(float(i) * 173.0, 560.0)
		var size: float = 0.07 + fmod(float(i) * 0.37, 1.0) * 0.09
		sprite.scale = Vector2(size, size)

		add_child(sprite)
		_orb_nodes.append(sprite)
		_orb_angles.append(angle)
		_orb_radii.append(radius)
		_orb_speeds.append((0.08 + fmod(float(i) * 0.013, 0.45)) * (1.0 if i % 2 == 0 else -1.0))
		_place_orb(i)


func _place_orb(index: int) -> void:
	var angle: float = _orb_angles[index]
	var radius: float = _orb_radii[index]
	_orb_nodes[index].position = _center + Vector2(cos(angle), sin(angle) * 0.62) * radius


func _process(_delta: float) -> void:
	if _finished:
		return

	var now_usec: int = Time.get_ticks_usec()
	var frame_usec: int = now_usec - _last_frame_usec
	_last_frame_usec = now_usec

	if _warmup_left > 0:
		_warmup_left -= 1
	else:
		_frame_usec.append(frame_usec)
		_elapsed += float(frame_usec) / 1000000.0

	_animate_scene(float(frame_usec) / 1000000.0)

	if _elapsed >= _duration:
		_finish()


func _animate_scene(delta: float) -> void:
	_anim_time += delta
	for i in ORB_COUNT:
		_orb_angles[i] += _orb_speeds[i] * delta
		_place_orb(i)
	_light.position = _center + Vector2(cos(_anim_time * 0.7), sin(_anim_time * 0.9)) * 420.0


func _finish() -> void:
	_finished = true
	var count: int = _frame_usec.size()
	if count == 0:
		print("[benchmark] No frames sampled.")
		get_tree().quit(1)
		return

	var sorted: Array[float] = []
	for value in _frame_usec:
		sorted.append(float(value))
	sorted.sort()

	var total_usec: float = 0.0
	for value in sorted:
		total_usec += value

	var average_usec: float = total_usec / float(count)
	var p99_index: int = clampi(int(ceil(float(count) * 0.99)) - 1, 0, count - 1)
	var p99_usec: float = sorted[p99_index]
	var worst_usec: float = sorted[count - 1]

	var average_fps: float = 1000000.0 / average_usec
	var one_percent_low_fps: float = 1000000.0 / p99_usec
	var window_size: Vector2i = get_window().size
	var passed: bool = average_fps >= TARGET_AVG_FPS and one_percent_low_fps >= TARGET_ONE_PERCENT_LOW_FPS

	print("")
	print("=== Gloamgarden M0 render benchmark ===")
	print("adapter: %s" % RenderingServer.get_video_adapter_name())
	print("renderer: %s / %s | display: %s | window: %dx%d" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		DisplayServer.get_name(),
		window_size.x,
		window_size.y,
	])
	print("scene: %d additive HDR sprites + 2D bloom + moving PointLight2D + animated fullscreen shader" % ORB_COUNT)
	print("sampled: %d frames over %.2f s (vsync off; %d warmup frames discarded)" % [count, _elapsed, WARMUP_FRAMES])
	print("average fps: %.1f | avg frame: %.2f ms | p99 frame: %.2f ms | 1%% low fps: %.1f | worst frame: %.2f ms" % [
		average_fps, average_usec / 1000.0, p99_usec / 1000.0, one_percent_low_fps, worst_usec / 1000.0,
	])
	print("target: avg >= %.0f fps and 1%% low >= %.0f fps -> %s" % [
		TARGET_AVG_FPS, TARGET_ONE_PERCENT_LOW_FPS, "PASS" if passed else "FAIL",
	])
	get_tree().quit(0 if passed else 1)
