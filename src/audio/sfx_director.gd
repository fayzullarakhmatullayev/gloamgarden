extends Node
## Sfx — procedural audio director (autoload "Sfx").
##
## Every sound in Gloamgarden is synthesised at runtime into 16-bit mono PCM
## waveforms (no external audio files, no licensing debt). Streams are cached
## after first use. Headless runs (dummy audio driver) are safe: nothing here
## touches the display server and AudioServer accepts bus/player calls.

const MIX_RATE := 22050
const SFX_POOL_SIZE := 12
const UI_POOL_SIZE := 4
const BUS_NAMES: Array[String] = ["Music", "SFX", "Ambience", "UI"]
const MUSIC_LOOP_SECONDS := 16.0

var _streams: Dictionary = {}
var _defs: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _ui_next := 0
var _music_player: AudioStreamPlayer
var _music_wanted := false
var _last_played: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_defs = _build_defs()
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
	for i in UI_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"
		add_child(p)
		_ui_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.volume_db = -7.0
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)


func has_sound(sound_name: StringName) -> bool:
	return _defs.has(sound_name) or sound_name == &"music"


## Returns the cached stream for a sound, synthesising it on first request.
func get_stream(sound_name: StringName) -> AudioStreamWAV:
	if _streams.has(sound_name):
		return _streams[sound_name]
	if sound_name == &"music":
		var music := _build_music()
		_streams[sound_name] = music
		return music
	if not _defs.has(sound_name):
		return null
	var stream := _render(_defs[sound_name])
	_streams[sound_name] = stream
	return stream


func play(sound_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null or _sfx_pool.is_empty():
		return
	var now := Time.get_ticks_msec()
	# Collapse identical sounds fired in the same instant so big waves never clip.
	if _last_played.has(sound_name) and now - int(_last_played[sound_name]) < 28:
		return
	_last_played[sound_name] = now
	var player: AudioStreamPlayer = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch, 0.4, 2.5)
	player.play()


func play_ui(sound_name: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := get_stream(sound_name)
	if stream == null or _ui_pool.is_empty():
		return
	var player: AudioStreamPlayer = _ui_pool[_ui_next]
	_ui_next = (_ui_next + 1) % _ui_pool.size()
	player.stream = stream
	player.bus = "UI"
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch, 0.4, 2.5)
	player.play()


func start_music() -> void:
	_music_wanted = true
	if _music_player == null:
		return
	var stream := get_stream(&"music")
	if stream == null:
		return
	if _music_player.playing:
		return
	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_music_wanted = false
	if _music_player != null:
		_music_player.stop()


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func _on_music_finished() -> void:
	if _music_wanted and _music_player != null:
		_music_player.play()


func _ensure_buses() -> void:
	for bus_name in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	# Ambience and UI are always folded into SFX so the settings sliders stay meaningful.
	for child_name in ["Ambience", "UI"]:
		var child := AudioServer.get_bus_index(child_name)
		var sfx := AudioServer.get_bus_index("SFX")
		if child != -1 and sfx != -1:
			AudioServer.set_bus_send(child, "SFX")


# ---------------------------------------------------------------------------
# Sound definitions
# ---------------------------------------------------------------------------

func _bell(freq: float, dur: float, vol: float, delay: float = 0.0, decay: float = 2.6) -> Dictionary:
	return {"wave": "bell", "f0": freq, "dur": dur, "vol": vol, "delay": delay, "atk": 0.003, "decay": decay}


func _tone(wave: String, f0: float, f1: float, dur: float, vol: float, delay: float = 0.0, decay: float = 2.0, extra: Dictionary = {}) -> Dictionary:
	var layer := {"wave": wave, "f0": f0, "f1": f1, "dur": dur, "vol": vol, "delay": delay, "decay": decay, "atk": 0.004}
	layer.merge(extra, true)
	return layer


func _build_defs() -> Dictionary:
	return {
		# --- UI ---
		&"ui_hover": {"dur": 0.06, "layers": [_tone("sine", 740.0, 820.0, 0.055, 0.14, 0.0, 2.4)]},
		&"ui_click": {"dur": 0.16, "layers": [_bell(660.0, 0.14, 0.26), _tone("sine", 330.0, 330.0, 0.06, 0.14, 0.0, 2.0)]},
		&"ui_back": {"dur": 0.18, "layers": [_tone("sine", 520.0, 360.0, 0.16, 0.22, 0.0, 1.8)]},
		&"ui_deny": {"dur": 0.16, "layers": [_tone("pulse", 150.0, 120.0, 0.14, 0.14, 0.0, 1.4, {"atk": 0.002})]},
		&"ui_start": {"dur": 0.7, "layers": [_bell(523.25, 0.5, 0.24), _bell(659.25, 0.5, 0.22, 0.09), _bell(783.99, 0.6, 0.22, 0.18), _bell(1046.5, 0.7, 0.24, 0.28)]},
		# --- Planting & economy ---
		&"plant": {"dur": 0.26, "layers": [_tone("tri", 220.0, 480.0, 0.14, 0.30, 0.0, 1.8), _tone("noise", 0.0, 0.0, 0.12, 0.16, 0.02, 2.2, {"smooth": 0.82}), _bell(880.0, 0.16, 0.10, 0.08)]},
		&"plant_deny": {"dur": 0.18, "layers": [_tone("pulse", 170.0, 130.0, 0.15, 0.12, 0.0, 1.2)]},
		&"shovel": {"dur": 0.22, "layers": [_tone("noise", 0.0, 0.0, 0.16, 0.24, 0.0, 2.0, {"smooth": 0.76}), _tone("tri", 300.0, 140.0, 0.16, 0.18, 0.02, 1.6)]},
		&"lumen_collect": {"dur": 0.42, "layers": [_bell(1046.5, 0.22, 0.20), _bell(1568.0, 0.26, 0.16, 0.045), _tone("sine", 700.0, 1400.0, 0.10, 0.10, 0.0, 2.0)]},
		&"lumen_spawn": {"dur": 0.3, "layers": [_bell(1174.7, 0.26, 0.07, 0.0, 1.6)]},
		&"lumen_expire": {"dur": 0.24, "layers": [_tone("sine", 700.0, 320.0, 0.22, 0.09, 0.0, 1.8)]},
		# --- Flora attacks ---
		&"shoot_thistle": {"dur": 0.12, "layers": [_tone("noise", 0.0, 0.0, 0.06, 0.18, 0.0, 2.4, {"smooth": 0.5}), _tone("sine", 560.0, 260.0, 0.08, 0.20, 0.0, 1.8)]},
		&"shoot_petal": {"dur": 0.16, "layers": [_bell(1318.5, 0.14, 0.14), _tone("sine", 820.0, 1250.0, 0.08, 0.14, 0.0, 1.8)]},
		&"shoot_ember": {"dur": 0.3, "layers": [_tone("noise", 0.0, 0.0, 0.22, 0.22, 0.0, 1.8, {"smooth": 0.62}), _tone("sine", 210.0, 85.0, 0.22, 0.26, 0.0, 1.6)]},
		&"hit_soft": {"dur": 0.1, "layers": [_tone("noise", 0.0, 0.0, 0.05, 0.16, 0.0, 2.6, {"smooth": 0.45}), _tone("tri", 240.0, 140.0, 0.06, 0.16, 0.0, 2.0)]},
		&"hit_chill": {"dur": 0.26, "layers": [_bell(1760.0, 0.22, 0.14), _tone("noise", 0.0, 0.0, 0.09, 0.12, 0.0, 2.4, {"smooth": 0.3}), _tone("sine", 660.0, 440.0, 0.12, 0.10, 0.0, 2.0)]},
		&"caltrop": {"dur": 0.12, "layers": [_tone("pulse", 420.0, 260.0, 0.05, 0.10, 0.0, 2.0), _tone("noise", 0.0, 0.0, 0.05, 0.12, 0.0, 2.6, {"smooth": 0.55})]},
		&"beam_charge": {"dur": 0.5, "layers": [_tone("sine", 160.0, 520.0, 0.48, 0.10, 0.0, 0.4, {"vib_hz": 9.0, "vib_amt": 0.03})]},
		&"beam_fire": {"dur": 0.6, "layers": [_tone("saw", 880.0, 180.0, 0.42, 0.20, 0.0, 1.6, {"smooth": 0.0}), _tone("bell", 1318.5, 0.5, 0.20, 0.0, 2.0), _tone("noise", 0.0, 0.0, 0.3, 0.18, 0.0, 2.0, {"smooth": 0.6}), _tone("sine", 110.0, 60.0, 0.35, 0.24, 0.0, 1.5)]},
		# --- Enemies ---
		&"enemy_die": {"dur": 0.24, "layers": [_tone("saw", 240.0, 70.0, 0.2, 0.18, 0.0, 1.8), _tone("noise", 0.0, 0.0, 0.14, 0.14, 0.0, 2.2, {"smooth": 0.6})]},
		&"enemy_bite": {"dur": 0.12, "layers": [_tone("pulse", 190.0, 110.0, 0.06, 0.14, 0.0, 2.2, {"atk": 0.002}), _tone("noise", 0.0, 0.0, 0.07, 0.16, 0.0, 2.6, {"smooth": 0.5})]},
		&"enemy_split": {"dur": 0.36, "layers": [_tone("noise", 0.0, 0.0, 0.24, 0.26, 0.0, 1.8, {"smooth": 0.72}), _tone("sine", 320.0, 80.0, 0.24, 0.24, 0.0, 1.6), _tone("tri", 180.0, 90.0, 0.14, 0.14, 0.16, 1.8)]},
		&"enemy_burrow": {"dur": 0.38, "layers": [_tone("noise", 0.0, 0.0, 0.3, 0.26, 0.0, 1.6, {"smooth": 0.86}), _tone("sine", 130.0, 55.0, 0.3, 0.26, 0.0, 1.5)]},
		&"enemy_fly": {"dur": 0.2, "layers": [_tone("noise", 0.0, 0.0, 0.16, 0.08, 0.0, 1.4, {"smooth": 0.7, "vib_hz": 26.0, "vib_amt": 0.5})]},
		&"enemy_spit": {"dur": 0.2, "layers": [_tone("sine", 560.0, 170.0, 0.12, 0.22, 0.0, 1.8), _tone("noise", 0.0, 0.0, 0.1, 0.16, 0.02, 2.4, {"smooth": 0.55})]},
		&"flora_die": {"dur": 0.3, "layers": [_tone("tri", 420.0, 150.0, 0.26, 0.24, 0.0, 1.8), _tone("noise", 0.0, 0.0, 0.18, 0.12, 0.02, 2.0, {"smooth": 0.7})]},
		&"flora_hit": {"dur": 0.14, "layers": [_tone("noise", 0.0, 0.0, 0.07, 0.16, 0.0, 2.6, {"smooth": 0.45}), _tone("tri", 300.0, 200.0, 0.07, 0.12, 0.0, 2.0)]},
		# --- Wardstone & waves ---
		&"wardstone_break": {"dur": 1.2, "layers": [_tone("noise", 0.0, 0.0, 0.5, 0.34, 0.0, 1.6, {"smooth": 0.5}), _tone("sine", 160.0, 50.0, 0.6, 0.34, 0.0, 1.4), _bell(392.0, 0.9, 0.18, 0.05), _bell(311.1, 0.9, 0.16, 0.14)]},
		&"wardstone_safe": {"dur": 0.4, "layers": [_bell(523.25, 0.36, 0.12), _bell(783.99, 0.36, 0.10, 0.05)]},
		&"wardstone_arm": {"dur": 0.5, "layers": [_bell(440.0, 0.3, 0.16), _bell(659.25, 0.42, 0.18, 0.08)]},
		&"wave_horn": {"dur": 0.9, "layers": [_tone("tri", 196.0, 196.0, 0.8, 0.20, 0.0, 0.9, {"atk": 0.12, "vib_hz": 4.5, "vib_amt": 0.006}), _tone("tri", 293.66, 293.66, 0.8, 0.14, 0.03, 0.9, {"atk": 0.14, "vib_hz": 4.5, "vib_amt": 0.006})]},
		&"wave_clear": {"dur": 0.7, "layers": [_bell(587.33, 0.4, 0.18), _bell(880.0, 0.5, 0.16, 0.1)]},
		# --- Dusk ---
		&"dusk_fall": {"dur": 1.6, "layers": [_tone("tri", 146.83, 130.81, 1.5, 0.20, 0.0, 0.8, {"atk": 0.3}), _tone("sine", 220.0, 196.0, 1.5, 0.14, 0.1, 0.8, {"atk": 0.35}), _bell(392.0, 1.0, 0.10, 0.5)]},
		&"deep_night": {"dur": 1.8, "layers": [_tone("tri", 110.0, 98.0, 1.7, 0.24, 0.0, 0.8, {"atk": 0.35}), _tone("sine", 164.81, 146.83, 1.7, 0.14, 0.1, 0.8, {"atk": 0.4}), _tone("noise", 0.0, 0.0, 1.2, 0.06, 0.2, 1.0, {"smooth": 0.94})]},
		# --- Abilities ---
		&"ability_dawnlance": {"dur": 0.9, "layers": [_tone("sine", 260.0, 1560.0, 0.34, 0.26, 0.0, 1.2), _bell(1318.5, 0.6, 0.22, 0.1), _bell(1975.5, 0.5, 0.14, 0.16), _tone("noise", 0.0, 0.0, 0.3, 0.20, 0.0, 1.8, {"smooth": 0.35}), _tone("sine", 180.0, 70.0, 0.3, 0.24, 0.04, 1.6)]},
		&"ability_raincall": {"dur": 1.5, "layers": [_tone("noise", 0.0, 0.0, 0.9, 0.16, 0.0, 0.9, {"smooth": 0.9, "atk": 0.15}), _bell(659.25, 0.6, 0.16, 0.08), _bell(783.99, 0.6, 0.16, 0.2), _bell(987.77, 0.7, 0.18, 0.32), _bell(1318.5, 0.8, 0.2, 0.46), _tone("sine", 520.0, 1040.0, 0.3, 0.12, 0.05, 1.6)]},
		&"ability_ready": {"dur": 0.3, "layers": [_bell(987.77, 0.22, 0.12), _bell(1318.5, 0.26, 0.10, 0.06)]},
		&"heal": {"dur": 0.5, "layers": [_tone("sine", 660.0, 990.0, 0.22, 0.14, 0.0, 1.8), _bell(783.99, 0.3, 0.14, 0.1), _bell(1174.7, 0.34, 0.12, 0.18)]},
		# --- Boss ---
		&"boss_roar": {"dur": 1.3, "layers": [_tone("saw", 92.0, 48.0, 1.1, 0.34, 0.0, 1.1, {"atk": 0.08, "vib_hz": 7.0, "vib_amt": 0.05}), _tone("tri", 140.0, 62.0, 1.0, 0.24, 0.06, 1.2, {"atk": 0.1}), _tone("noise", 0.0, 0.0, 0.9, 0.22, 0.0, 1.3, {"smooth": 0.82, "atk": 0.1})]},
		&"boss_charge": {"dur": 1.0, "layers": [_tone("saw", 120.0, 260.0, 0.9, 0.20, 0.0, 0.7, {"atk": 0.25, "vib_hz": 12.0, "vib_amt": 0.04}), _tone("noise", 0.0, 0.0, 0.9, 0.2, 0.0, 0.6, {"smooth": 0.7, "atk": 0.3})]},
		&"boss_impact": {"dur": 0.8, "layers": [_tone("noise", 0.0, 0.0, 0.4, 0.40, 0.0, 1.8, {"smooth": 0.55}), _tone("sine", 105.0, 38.0, 0.5, 0.42, 0.0, 1.4), _tone("saw", 190.0, 60.0, 0.25, 0.18, 0.0, 1.6)]},
		&"boss_stagger": {"dur": 0.8, "layers": [_bell(392.0, 0.6, 0.22), _bell(493.88, 0.6, 0.18, 0.07), _tone("tri", 196.0, 98.0, 0.5, 0.2, 0.0, 1.2)]},
		&"boss_weak_hit": {"dur": 0.3, "layers": [_bell(1568.0, 0.22, 0.2), _tone("noise", 0.0, 0.0, 0.1, 0.2, 0.0, 2.2, {"smooth": 0.4}), _tone("sine", 110.0, 70.0, 0.2, 0.26, 0.0, 1.8)]},
		&"boss_phase": {"dur": 1.4, "layers": [_tone("saw", 110.0, 55.0, 1.1, 0.32, 0.0, 1.0, {"atk": 0.05, "vib_hz": 8.0, "vib_amt": 0.06}), _bell(220.0, 1.0, 0.2, 0.0), _bell(311.1, 0.9, 0.16, 0.12), _tone("noise", 0.0, 0.0, 0.8, 0.2, 0.0, 1.2, {"smooth": 0.8})]},
		&"boss_die": {"dur": 1.8, "layers": [_tone("saw", 130.0, 40.0, 1.3, 0.3, 0.0, 1.0, {"atk": 0.04, "vib_hz": 6.0, "vib_amt": 0.08}), _tone("noise", 0.0, 0.0, 0.9, 0.26, 0.05, 1.4, {"smooth": 0.72}), _bell(523.25, 1.0, 0.2, 0.5), _bell(783.99, 1.0, 0.2, 0.65), _bell(1046.5, 1.0, 0.2, 0.8)]},
		# --- Battle results ---
		&"victory": {"dur": 1.9, "layers": [_bell(523.25, 0.7, 0.24, 0.0), _bell(659.25, 0.7, 0.24, 0.14), _bell(783.99, 0.8, 0.24, 0.28), _bell(1046.5, 1.1, 0.28, 0.44), _bell(1318.5, 1.2, 0.18, 0.6), _tone("tri", 261.63, 261.63, 1.4, 0.14, 0.0, 0.9, {"atk": 0.06})]},
		&"defeat": {"dur": 1.8, "layers": [_tone("tri", 392.0, 392.0, 0.45, 0.24, 0.0, 1.2), _tone("tri", 329.63, 329.63, 0.45, 0.24, 0.3, 1.2), _tone("tri", 261.63, 261.63, 0.5, 0.24, 0.6, 1.2), _tone("tri", 196.0, 174.61, 0.8, 0.26, 0.92, 1.1), _tone("sine", 98.0, 98.0, 1.1, 0.16, 0.92, 1.0)]},
	}


# ---------------------------------------------------------------------------
# Synthesis
# ---------------------------------------------------------------------------

func _render(spec: Dictionary) -> AudioStreamWAV:
	var dur: float = float(spec.get("dur", 0.2))
	var n: int = maxi(1, int(ceil(dur * float(MIX_RATE))))
	var buf := PackedFloat32Array()
	buf.resize(n)
	buf.fill(0.0)
	var layers: Array = spec.get("layers", [])
	for layer in layers:
		_mix_layer(buf, layer)
	return _encode_wav(buf, bool(spec.get("loop", false)))


func _mix_layer(buf: PackedFloat32Array, layer: Dictionary) -> void:
	var wave: String = String(layer.get("wave", "sine"))
	var f0: float = float(layer.get("f0", 440.0))
	var f1: float = float(layer.get("f1", f0))
	var dur: float = float(layer.get("dur", 0.2))
	var delay: float = float(layer.get("delay", 0.0))
	var vol: float = float(layer.get("vol", 0.3))
	var atk: float = float(layer.get("atk", 0.004))
	var decay: float = float(layer.get("decay", 2.0))
	var vib_hz: float = float(layer.get("vib_hz", 0.0))
	var vib_amt: float = float(layer.get("vib_amt", 0.0))
	var swell: bool = bool(layer.get("swell", false))
	var smooth: float = float(layer.get("smooth", 0.0))
	var start: int = int(delay * float(MIX_RATE))
	var n: int = maxi(1, int(dur * float(MIX_RATE)))
	var phase: float = 0.0
	var lp_state: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layer.get("seed", 7919)) + int(f0 * 3.0)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	for i in n:
		var idx: int = start + i
		if idx >= buf.size():
			break
		if idx < 0:
			continue
		var t: float = float(i) * inv_rate
		var u: float = float(i) / float(n)
		var f: float = lerpf(f0, f1, u)
		if vib_hz > 0.0:
			f *= 1.0 + sin(TAU * vib_hz * t) * vib_amt
		phase += TAU * f * inv_rate
		var s: float = 0.0
		match wave:
			"sine":
				s = sin(phase)
			"tri":
				s = (2.0 / PI) * asin(sin(phase))
			"saw":
				var wrapped: float = phase - TAU * floor(phase / TAU + 0.5)
				s = wrapped / PI
			"pulse":
				s = 0.62 if sin(phase) >= 0.0 else -0.62
			"bell":
				s = (sin(phase) + 0.42 * sin(phase * 2.76) + 0.22 * sin(phase * 5.40)) / 1.55
			"noise":
				var raw: float = rng.randf_range(-1.0, 1.0)
				if smooth > 0.0:
					lp_state += (raw - lp_state) * (1.0 - smooth)
					s = lp_state
				else:
					s = raw
			_:
				s = sin(phase)
		var env: float = 1.0
		if swell:
			env = sin(PI * u)
			env *= env
		else:
			if atk > 0.0 and t < atk:
				env = t / atk
			env *= pow(1.0 - u, decay)
		buf[idx] += s * env * vol


func _encode_wav(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var n: int = buf.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var sample: float = clampf(buf[i] * 1.15, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(sample * 30000.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


## A slow, gentle four-chord garden lullaby (D minor · Bb · G minor · A),
## built from swelled pads with sparse bell sparkles. Seamless when looped
## because every voice swells from and back to silence.
func _build_music() -> AudioStreamWAV:
	var total: float = MUSIC_LOOP_SECONDS
	var n: int = int(total * float(MIX_RATE))
	var buf := PackedFloat32Array()
	buf.resize(n)
	buf.fill(0.0)
	var chord_len: float = 4.0
	var chords: Array = [
		[73.42, 146.83, 174.61, 220.0],   # D2 D3 F3 A3
		[58.27, 116.54, 146.83, 174.61],  # Bb1 Bb2 D3 F3
		[49.0, 98.0, 116.54, 146.83],     # G1 G2 Bb2 D3
		[55.0, 110.0, 138.59, 164.81],    # A1 A2 C#3 E3
	]
	for c in chords.size():
		var chord: Array = chords[c]
		var base: float = float(c) * chord_len
		_mix_layer(buf, {"wave": "tri", "f0": base_freq(chord, 0), "dur": chord_len + 0.6, "delay": base - 0.3, "vol": 0.10, "swell": true})
		for v in range(1, chord.size()):
			var detune: float = 1.0 + (0.0025 if v % 2 == 0 else -0.0020)
			_mix_layer(buf, {"wave": "sine", "f0": float(chord[v]) * detune, "dur": chord_len + 0.8, "delay": base - 0.4, "vol": 0.070, "swell": true, "vib_hz": 0.21 + 0.07 * v, "vib_amt": 0.004})
			_mix_layer(buf, {"wave": "tri", "f0": float(chord[v]) * 0.5, "dur": chord_len + 0.8, "delay": base - 0.4, "vol": 0.028, "swell": true})
		# sparse melodic bells drawn from the chord's upper structure (D minor pentatonic)
		var melody_pool: Array = [587.33, 698.46, 783.99, 880.0, 1046.5]
		for m in 2:
			var note: float = float(melody_pool[(c * 2 + m * 3) % melody_pool.size()])
			var at: float = base + 0.9 + float(m) * 1.6
			if at + 1.2 < total - 0.2:
				_mix_layer(buf, {"wave": "bell", "f0": note, "dur": 1.3, "delay": at, "vol": 0.036, "atk": 0.01, "decay": 2.6})
	# sub drone that swells over the whole loop (still zero at the seam)
	_mix_layer(buf, {"wave": "sine", "f0": 73.42, "dur": total, "delay": 0.0, "vol": 0.05, "swell": true, "vib_hz": 0.0625, "vib_amt": 0.01})
	return _encode_wav(buf, true)


func base_freq(chord: Array, idx: int) -> float:
	return float(chord[idx])
