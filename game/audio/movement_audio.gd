class_name MovementAudio
extends Node
## Procedural movement sound. Everything is synthesized into AudioStreamWAV
## clips at startup, so the prototype ships no audio files: footsteps, jump,
## double jump, landing, blink, mantle, ring chimes, and looping wind, slide
## and wall-run layers whose volume follows your speed and state.

const RATE := 22050
## Volumes (linear) of the wind, slide and wall-run loops at full level: the
## wind at 29 m/s and up, the slide at 14 m/s and up, the wall run at any
## speed. These continuous layers sit under the one-shot sounds. Measured
## with ITU-R BS.1770 loudness (gain and pitch applied, 100 ms blocks): a
## full-strength footstep is -28 LUFS, the wind at full -38, the slide at
## full and a wall run at 13 m/s -36. The first mix had them at -14.6,
## -10.6 and -13.1, louder than any one-shot sound.
const WIND_GAIN := 0.037
const SLIDE_GAIN := 0.0215
const WALL_GAIN := 0.02
## Pentatonic steps for the ring chimes, so a clean run plays a rising tune.
const RING_STEPS: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]

var player: Player
var rig: CameraRig
var trial: TimeTrial

var _players: Dictionary = {}
var _wind: AudioStreamPlayer
var _slide: AudioStreamPlayer
var _wall: AudioStreamPlayer
var _wind_level := 0.0
var _slide_level := 0.0
var _wall_level := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4242
	_add("step", _make_step(), 4, -10.0)
	_add("jump", _make_jump(), 2, -11.0)
	_add("air_jump", _make_air_jump(), 2, -13.0)
	_add("land", _make_land(), 2, -5.0)
	_add("blink", _make_blink(), 2, -7.0)
	_add("mantle", _make_mantle(), 1, -9.0)
	_add("chime", _make_chime(), 6, -12.0)
	_add("respawn", _make_respawn(), 1, -12.0)
	_wind = _loop(_noise_loop(1.4, 60.0, 520.0))
	_slide = _loop(_noise_loop(1.0, 260.0, 2600.0))
	_wall = _loop(_noise_loop(1.0, 700.0, 4200.0))

	player.jumped.connect(_on_jumped)
	player.landed.connect(_on_landed)
	player.blink_started.connect(func(_d: Vector3) -> void: _play("blink", 1.0, _rng.randf_range(0.95, 1.05)))
	player.mantle_started.connect(func(_h: float) -> void: _play("mantle", 1.0, _rng.randf_range(0.95, 1.08)))
	player.respawned.connect(func() -> void: _play("respawn"))
	rig.footstep.connect(func(strength: float) -> void:
		_play("step", clampf(strength, 0.3, 1.0), _rng.randf_range(0.85, 1.12)))
	trial.started.connect(func() -> void: _chime(0))
	trial.ring_passed.connect(func(index: int, _t: float, _d: float, _b: bool) -> void: _chime(index))
	trial.finished.connect(_on_finished)


func _exit_tree() -> void:
	for child in get_children():
		(child as AudioStreamPlayer).stop()


func _process(delta: float) -> void:
	var speed := player.velocity.length()
	var wind_target := clampf((speed - 7.0) / 22.0, 0.0, 1.0)
	var slide_target := 1.0 if player.state == Player.State.SLIDE and player.is_on_floor() else 0.0
	var wall_target := 1.0 if player.state == Player.State.WALL_RUN else 0.0
	_wind_level = lerpf(_wind_level, wind_target, 1.0 - exp(-5.0 * delta))
	_slide_level = lerpf(_slide_level, slide_target * clampf(speed / 14.0, 0.3, 1.0), 1.0 - exp(-14.0 * delta))
	_wall_level = lerpf(_wall_level, wall_target, 1.0 - exp(-14.0 * delta))
	_set_loop(_wind, _wind_level * WIND_GAIN, 0.75 + _wind_level * 0.7)
	_set_loop(_slide, _slide_level * SLIDE_GAIN, 0.8 + clampf(speed / 30.0, 0.0, 0.6))
	_set_loop(_wall, _wall_level * WALL_GAIN, 0.9 + clampf(speed / 40.0, 0.0, 0.4))


func _on_jumped(kind: StringName) -> void:
	match kind:
		&"air":
			_play("air_jump", 1.0, _rng.randf_range(0.97, 1.03))
		&"wall":
			_play("jump", 1.0, 1.25)
		_:
			_play("jump", 1.0, _rng.randf_range(0.92, 1.06))


func _on_landed(impact: float) -> void:
	var v := clampf((impact - 2.0) / 20.0, 0.0, 1.0)
	if v > 0.05:
		_play("land", 0.25 + 0.75 * v, _rng.randf_range(0.9, 1.05))
	_play("step", 0.8, _rng.randf_range(0.8, 0.95))


func _on_finished(_time: float, _best: float, is_record: bool) -> void:
	var notes: Array[int] = [12, 16, 19]
	if is_record:
		notes.append(24)
	for i in notes.size():
		get_tree().create_timer(0.09 * i, true, false, true).timeout.connect(_play.bind("chime", 1.0, pow(2.0, notes[i] / 12.0)))


func _chime(index: int) -> void:
	var step: int = RING_STEPS[mini(index, RING_STEPS.size() - 1)]
	_play("chime", 1.0, pow(2.0, step / 12.0))


func _play(id: String, volume := 1.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _players[id]
	p.volume_db = float(p.get_meta("base_db")) + linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = pitch
	p.play()


func _add(id: String, stream: AudioStreamWAV, polyphony: int, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.max_polyphony = polyphony
	p.set_meta("base_db", db)
	add_child(p)
	_players[id] = p


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


func _set_loop(p: AudioStreamPlayer, level: float, pitch: float) -> void:
	p.volume_db = linear_to_db(maxf(level, 0.0001))
	p.pitch_scale = pitch


# --- Synthesis ----------------------------------------------------------------

func _make_step() -> AudioStreamWAV:
	var n := int(0.11 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(1600.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		phase += TAU * lerpf(120.0, 70.0, t / 0.11) / RATE
		out[i] = lp * exp(-t * 55.0) * 1.4 + sin(phase) * exp(-t * 45.0) * 0.55
	return _wav(out)


func _make_jump() -> AudioStreamWAV:
	var n := int(0.24 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := _rng.randf_range(-1.0, 1.0)
		lp += _coef(lerpf(500.0, 3200.0, t / 0.24)) * (x - lp)
		lp2 += _coef(180.0) * (lp - lp2)
		var env := minf(t / 0.015, 1.0) * exp(-t * 13.0)
		out[i] = (lp - lp2) * env * 1.6
	return _wav(out)


func _make_air_jump() -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var glide := 1.0 + 0.12 * minf(t / 0.12, 1.0)
		p1 += TAU * 740.0 * glide / RATE
		p2 += TAU * 1110.0 * glide / RATE
		lp += _coef(5000.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		var env := minf(t / 0.008, 1.0) * exp(-t * 7.5)
		var shimmer := (_rng.randf_range(-1.0, 1.0) - lp) * exp(-t * 18.0) * 0.25
		out[i] = (sin(p1) * 0.5 + sin(p2) * 0.32) * env + shimmer
	return _wav(out)


func _make_land() -> AudioStreamWAV:
	var n := int(0.3 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(95.0, 42.0, minf(t / 0.2, 1.0)) / RATE
		lp += _coef(900.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		out[i] = sin(phase) * exp(-t * 16.0) * 0.95 + lp * exp(-t * 32.0) * 0.9
	return _wav(out)


func _make_blink() -> AudioStreamWAV:
	var n := int(0.4 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / 0.4
		lp += _coef(lerpf(4200.0, 260.0, sqrt(k))) * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += _coef(120.0) * (lp - lp2)
		phase += TAU * lerpf(1100.0, 110.0, pow(k, 0.5)) / RATE
		var env := minf(t / 0.006, 1.0) * exp(-t * 7.0)
		out[i] = ((lp - lp2) * 1.5 + sin(phase) * 0.4) * env
	return _wav(out)


func _make_mantle() -> AudioStreamWAV:
	var n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(1300.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		phase += TAU * 140.0 / RATE
		var env := minf(t / 0.02, 1.0) * exp(-t * 20.0)
		out[i] = lp * env * 1.3 + sin(phase) * exp(-t * 30.0) * 0.35
	return _wav(out)


func _make_chime() -> AudioStreamWAV:
	var n := int(1.0 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ratios: Array[float] = [1.0, 2.0, 3.01, 4.17]
	var amps: Array[float] = [1.0, 0.42, 0.2, 0.1]
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in ratios.size():
			s += sin(TAU * 784.0 * ratios[k] * t) * amps[k] * exp(-t * (3.5 + 2.5 * k))
		out[i] = s * minf(t / 0.003, 1.0) * 0.55
	return _wav(out)


func _make_respawn() -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(520.0, 190.0, t / 0.5) / RATE
		out[i] = sin(phase) * minf(t / 0.01, 1.0) * exp(-t * 5.0) * 0.6
	return _wav(out)


## Band-limited noise that loops without a click (the tail is crossfaded
## into the head).
func _noise_loop(seconds: float, low_hz: float, high_hz: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var fade := int(0.12 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n + fade)
	var lp := 0.0
	var hp := 0.0
	for i in buf.size():
		lp += _coef(high_hz) * (_rng.randf_range(-1.0, 1.0) - lp)
		hp += _coef(low_hz) * (lp - hp)
		buf[i] = (lp - hp) * 2.2
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = buf[i]
	for i in fade:
		var w := float(i) / fade
		out[i] = buf[i] * w + buf[n + i] * (1.0 - w)
	return _wav(out, true)


func _coef(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)


func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w
