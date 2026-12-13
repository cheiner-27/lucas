class_name SpellAudio
extends Node
## Procedural spell sounds, synthesized at startup like MovementAudio: a pluck
## per press (pitched by kit slot), a buzz when a code fizzles or an aimed
## spell has nothing to aim at, a whoosh or swell when a spell is created,
## soft ticks for the menus, and a sound for every spell: zaps, explosions,
## thumps, a rush of wind (Updraft, Meteor Dive, the cone spells, Tornado), a
## hiss (Steam Jet), splashes (Tidal Wave, pools, Splash Aura), and pings for
## Starfall's stars and Storm's strikes. Spells without one of their own get
## a cast swell.

const RATE := 22050
## Semitones for kit slots 1 to 4, so codes play little tunes.
const SLOT_STEPS: Array[int] = [0, 3, 7, 10]

var crafter: SpellCrafter
var player: Player
var combat: SpellCombat
var passives: SpellPassives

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
	_add("whoosh", _make_whoosh(), 2, -7.0)
	_add("hiss", _make_hiss(), 1, -11.0)
	_add("splash", _make_splash(), 2, -7.0)
	_add("ping", _make_tick(), 3, -18.0)
	crafter.rune_entered.connect(func(slot: int) -> void:
		_play("rune", 1.0, pow(2.0, SLOT_STEPS[slot % SLOT_STEPS.size()] / 12.0)))
	crafter.fizzled.connect(func() -> void: _play("fizzle"))
	crafter.cast_blocked.connect(func(_s: Dictionary) -> void: _play("fizzle", 0.6, 1.5))
	crafter.pick_blocked.connect(func() -> void: _play("tick", 0.8, 0.55))
	crafter.menu_toggled.connect(func(open: bool) -> void: _play("tick", 1.0, 1.25 if open else 0.85))
	crafter.cast_cooling.connect(func(_s: Dictionary) -> void: _play("tick", 0.6, 0.7))
	crafter.spell_created.connect(_on_spell_created)
	crafter.spell_crafted.connect(func(spell: Dictionary) -> void:
		_play("passive" if SpellBook.is_passive(spell) else "ready", 1.0, 1.0 if SpellBook.is_passive(spell) else 1.3))
	player.grapple_started.connect(func(_anchor: Vector3) -> void: _play("zap", 1.0, _rng.randf_range(0.95, 1.05)))
	player.grapple_ended.connect(func() -> void: _play("ready", 0.5, 2.0))
	player.eclipse_stepped.connect(func(_from: Vector3, _to: Vector3) -> void:
		_play("teleport", 1.0, _rng.randf_range(0.95, 1.05)))
	player.updraft_cast.connect(func(_at: Vector3) -> void: _play("whoosh", 1.0, 1.1))
	player.steam_jet_started.connect(func() -> void: _play("hiss"))
	player.meteor_dive_started.connect(func(_t: Vector3) -> void: _play("whoosh", 0.9, 0.7))
	player.stone_spring_cast.connect(func(_b: Vector3, _h: float) -> void: _play("thump", 0.8, 1.45))
	player.burrow_started.connect(func(_f: Vector3, _t: Vector3) -> void: _play("thump", 0.7, 0.55))
	player.flash_step_started.connect(func(_d: Vector3) -> void: _play("zap", 1.0, 2.3))
	if combat:
		combat.fireball_exploded.connect(func(_at: Vector3, _hits: int) -> void:
			_play("boom", 1.0, _rng.randf_range(0.9, 1.1)))
		combat.black_hole_imploded.connect(func(_at: Vector3, _hits: int) -> void: _play("boom", 1.0, 0.6))
		combat.quake_hit.connect(func(_at: Vector3, _radius: float, _hits: int) -> void:
			_play("thump", 1.0, _rng.randf_range(0.95, 1.05)))
		combat.exploded.connect(_on_exploded)
		combat.wave_launched.connect(func(_at: Vector3) -> void: _play("splash", 1.0, 1.0))
		combat.wave_broke.connect(func(_at: Vector3) -> void: _play("splash", 0.6, 0.75))
		combat.bolt_chained.connect(func(_hits: int) -> void: _play("zap", 1.0, 1.4))
		combat.swept.connect(func(_id: StringName, _hits: int) -> void: _play("whoosh", 0.8, 1.6))
		combat.projectile_landed.connect(func(_id: StringName, _at: Vector3, _hits: int) -> void: _play("splash", 0.7, 1.4))
		combat.areas.placed.connect(func(id: StringName, _at: Vector3) -> void:
			if id == &"rip_current" or id == &"quicksand" or id == &"geyser":
				_play("splash", 0.9, 0.55)
			else:
				_play("thump", 0.6, 1.3))
		combat.areas.struck.connect(func(_id: StringName, _at: Vector3, _hits: int) -> void:
			_play("ping", 1.0, _rng.randf_range(1.6, 2.2)))
		combat.areas.depths_rose.connect(func(_at: Vector3, _eaten: int) -> void: _play("thump", 1.0, 0.45))
		combat.areas.crush_smashed.connect(func(_hits: int) -> void: _play("thump", 1.0, 0.7))
		combat.areas.recalled.connect(func(_to: Vector3) -> void: _play("teleport", 1.0, 0.8))
	player.roll_started.connect(func(_d: Vector3) -> void: _play("thump", 0.8, 0.6))
	if passives:
		passives.tornado_started.connect(func() -> void: _play("whoosh", 0.7, 1.3))
		passives.splashed.connect(func(_hits: int) -> void: _play("splash", 0.6, 1.2))
		passives.missiles_fired.connect(func(_n: int) -> void: _play("zap", 0.6, 2.6))


func _exit_tree() -> void:
	for child in get_children():
		(child as AudioStreamPlayer).stop()


## Spells with their own sounds play them when they happen (above); the rest
## get one here when cast.
const OWN_SOUNDS: Array[StringName] = [
	&"void_tether", &"eclipse_step", &"quake", &"updraft", &"blast_jump", &"steam_jet",
	&"meteor_dive", &"stone_spring", &"burrow", &"flash_step", &"tidal_wave", &"rolling_boulder",
]


func _on_exploded(id: StringName, _at: Vector3, _hits: int) -> void:
	match id:
		&"meteor_dive":
			_play("boom", 1.0, 0.8)
			_play("thump", 0.8, 0.9)
		&"burrow":
			_play("thump", 1.0, 0.75)
		_:
			_play("boom", 1.0, 1.25)


func _on_spell_created(spell: Dictionary) -> void:
	if OWN_SOUNDS.has(spell["id"]):
		return
	match spell["id"]:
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


## Wind: a rush of noise that sweeps up and fades.
func _make_whoosh() -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / 0.7
		lp += _coef(lerpf(400.0, 2600.0, sqrt(k))) * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += _coef(140.0) * (lp - lp2)
		var env := sin(PI * minf(k * 1.4, 1.0)) * (1.0 - k)
		out[i] = (lp - lp2) * env * 1.6
	return _wav(out)


## Steam: a bright hiss that holds, then tails off.
func _make_hiss() -> AudioStreamWAV:
	var n := int(1.3 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(7000.0) * (_rng.randf_range(-1.0, 1.0) - lp)
		lp2 += _coef(1500.0) * (lp - lp2)
		var env := minf(t / 0.03, 1.0) * (1.0 - smoothstep(1.0, 1.3, t)) * (0.85 + 0.15 * sin(t * 40.0))
		out[i] = (lp - lp2) * env * 1.4
	return _wav(out)


## Water: a low burst of noise that rolls off, with a short bubbling tail.
func _make_splash() -> AudioStreamWAV:
	var n := int(0.8 * RATE)
	var out := _buffer(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += _coef(lerpf(2400.0, 500.0, minf(t / 0.6, 1.0))) * (_rng.randf_range(-1.0, 1.0) - lp)
		phase += TAU * (180.0 + 90.0 * sin(t * 55.0)) / RATE
		var env := minf(t / 0.01, 1.0) * exp(-t * 4.5)
		out[i] = (lp * 1.5 + sin(phase) * 0.25 * exp(-t * 8.0)) * env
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
