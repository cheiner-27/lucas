class_name SpellAudio
extends Node
## Procedural spell sounds, synthesized at startup like MovementAudio: a pluck
## per press (pitched by kit slot), a buzz when a code fizzles or an aimed
## spell has nothing to aim at, a whoosh or swell when a spell is created,
## soft ticks for the menus, and the built spells: a tether zap and snap, the
## teleport, explosions for Fireball and Black Hole, a beam for Sunlance and
## a ground thump for Quake.

const RATE := 22050
## Semitones for kit slots 1 to 4, so codes play little tunes.
const SLOT_STEPS: Array[int] = [0, 3, 7, 10]

var crafter: SpellCrafter
var player: Player
var combat: SpellCombat

var _players: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 777
	_add("rune", _make_pluck(), 3, -10.0)
	_add("ready", _make_ready(), 2, -12.0)
	_add("fizzle", _make_fizzle(), 1, -10.0)
	_add("cast", _make_cast(), 3, -8.0)
	_add("passive", _make_passive(), 1, -10.0)
	_add("tick", _make_tick(), 2, -14.0)
	_add("zap", _make_zap(), 2, -9.0)
	_add("teleport", _make_teleport(), 2, -8.0)
	_add("boom", _make_boom(), 4, -6.0)
	_add("thump", _make_thump(), 2, -4.0)
	crafter.rune_entered.connect(func(slot: int) -> void:
		_play("rune", 1.0, pow(2.0, SLOT_STEPS[slot % SLOT_STEPS.size()] / 12.0)))
	crafter.fizzled.connect(func() -> void: _play("fizzle"))
	crafter.cast_blocked.connect(func(_s: Dictionary) -> void: _play("fizzle", 0.6, 1.5))
	crafter.pick_blocked.connect(func() -> void: _play("tick", 0.8, 0.55))
	crafter.menu_toggled.connect(func(open: bool) -> void: _play("tick", 1.0, 1.25 if open else 0.85))
	crafter.cast_cooling.connect(func(_s: Dictionary) -> void: _play("tick", 0.6, 0.7))
	crafter.spell_created.connect(_on_spell_created)
	player.grapple_started.connect(func(_anchor: Vector3) -> void: _play("zap", 1.0, _rng.randf_range(0.95, 1.05)))
	player.grapple_ended.connect(func() -> void: _play("ready", 0.5, 2.0))
	player.eclipse_stepped.connect(func(_from: Vector3, _to: Vector3) -> void:
		_play("teleport", 1.0, _rng.randf_range(0.95, 1.05)))
	if combat:
		combat.fireball_exploded.connect(func(_at: Vector3, _hits: int) -> void:
			_play("boom", 1.0, _rng.randf_range(0.9, 1.1)))
		combat.black_hole_imploded.connect(func(_at: Vector3, _hits: int) -> void: _play("boom", 1.0, 0.6))
		combat.quake_hit.connect(func(_at: Vector3, _radius: float, _hits: int) -> void:
			_play("thump", 1.0, _rng.randf_range(0.95, 1.05)))


func _exit_tree() -> void:
	for child in get_children():
		(child as AudioStreamPlayer).stop()


func _on_spell_created(spell: Dictionary) -> void:
	match spell["id"]:
		Player.TETHER, Player.ECLIPSE, Player.QUAKE:
			return # their own sounds play when the player carries them out
		&"sunlance":
			_play("zap", 1.0, 1.8)
		&"black_hole":
			_play("cast", 1.0, 0.55)
		_:
			if SpellBook.is_passive(spell):
				_play("passive")
			else:
				_play("cast", 1.0, _rng.randf_range(0.95, 1.05))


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


# --- Synthesis ----------------------------------------------------------------

func _make_pluck() -> AudioStreamWAV:
	var n := int(0.22 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(3000.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		var tone := sin(TAU * 660.0 * t) * 0.7 + sin(TAU * 1320.0 * t) * 0.18
		out[i] = (tone * exp(-t * 16.0) + lp * exp(-t * 90.0) * 0.5) * minf(t / 0.002, 1.0)
	return _wav(out)


func _make_ready() -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var out := _buffer(n)
	for i in n:
		var t := float(i) / RATE
		var s := _bell(880.0, t) * 0.6
		if t > 0.08:
			s += _bell(1318.5, t - 0.08) * 0.7
		out[i] = s * 0.5
	return _wav(out)


func _make_fizzle() -> AudioStreamWAV:
	var n := int(0.38 * RATE)
	var out := _buffer(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += lerpf(210.0, 80.0, t / 0.38) / RATE
		var saw := fmod(phase, 1.0) * 2.0 - 1.0
		lp += _coef(1400.0) * (saw * 0.7 + _rng.randf_range(-1.0, 1.0) * 0.3 - lp)
		out[i] = lp * minf(t / 0.005, 1.0) * exp(-t * 7.0) * 0.9
	return _wav(out)


func _make_cast() -> AudioStreamWAV:
	var n := int(0.45 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / 0.45
		lp += _coef(lerpf(600.0, 5200.0, sqrt(k))) * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += _coef(300.0) * (lp - lp2)
		phase += TAU * lerpf(300.0, 1200.0, sqrt(k)) / RATE
		var env := minf(t / 0.01, 1.0) * exp(-t * 6.5)
		out[i] = ((lp - lp2) * 1.3 + sin(phase) * 0.35) * env
	return _wav(out)


func _make_passive() -> AudioStreamWAV:
	var n := int(0.9 * RATE)
	var out := _buffer(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.14, 1.0) * exp(-maxf(t - 0.14, 0.0) * 4.0)
		var s := sin(TAU * 392.0 * t) + sin(TAU * 394.5 * t) * 0.8 + sin(TAU * 587.3 * t) * 0.45
		out[i] = s * env * 0.32
	return _wav(out)


func _make_tick() -> AudioStreamWAV:
	var n := int(0.07 * RATE)
	var out := _buffer(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * lerpf(520.0, 760.0, t / 0.07) * t) * exp(-t * 60.0) * 0.8
	return _wav(out)


## Tether: a bright electric snap that drops in pitch, with a crackle.
func _make_zap() -> AudioStreamWAV:
	var n := int(0.32 * RATE)
	var out := _buffer(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(1800.0, 240.0, sqrt(t / 0.32)) / RATE
		lp += _coef(6000.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		var crackle := lp * (0.5 + 0.5 * signf(sin(t * 900.0)))
		out[i] = (sin(phase) * 0.6 + crackle * 0.45) * minf(t / 0.003, 1.0) * exp(-t * 9.0)
	return _wav(out)


## Teleport: a deep rushing inhale that snaps shut.
func _make_teleport() -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / 0.5
		lp += _coef(lerpf(300.0, 3800.0, k * k)) * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += _coef(150.0) * (lp - lp2)
		phase += TAU * lerpf(90.0, 520.0, k) / RATE
		var env := minf(t / 0.02, 1.0) * (1.0 - smoothstep(0.32, 0.5, t))
		out[i] = ((lp - lp2) * 1.2 + sin(phase) * 0.4) * env * 0.9
	return _wav(out)


## Explosion: a noise blast with a falling low tone.
func _make_boom() -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(lerpf(3000.0, 300.0, minf(t / 0.4, 1.0))) * (_rng.randf_range(-1.0, 1.0) - lp)
		phase += TAU * lerpf(110.0, 38.0, minf(t / 0.5, 1.0)) / RATE
		var env := minf(t / 0.004, 1.0) * exp(-t * 6.0)
		out[i] = (lp * 1.4 + sin(phase) * 0.9) * env * 0.8
	return _wav(out)


## Quake: a deep thud with a gravelly tail.
func _make_thump() -> AudioStreamWAV:
	var n := int(0.8 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * lerpf(70.0, 30.0, minf(t / 0.6, 1.0)) / RATE
		lp += _coef(500.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		out[i] = (sin(phase) * exp(-t * 4.5) * 1.1 + lp * exp(-t * 9.0) * 1.2) * minf(t / 0.003, 1.0) * 0.85
	return _wav(out)


func _bell(hz: float, t: float) -> float:
	return (sin(TAU * hz * t) + sin(TAU * hz * 2.0 * t) * 0.35 + sin(TAU * hz * 3.01 * t) * 0.12) \
		* exp(-t * 5.0) * minf(t / 0.003, 1.0)


func _buffer(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	return out


func _coef(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
