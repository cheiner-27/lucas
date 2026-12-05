class_name SpellCombat
extends Node3D
## Carries out spells in the world. The attacks: Fireball, Tidal Wave,
## Sunlance, Black Hole, Quagmire, Undertow and Crystal Sentry when they are
## cast, and Quake's blast when the player releases it. And the parts of
## movement spells that hit things or stay behind: Blast Jump's and Meteor
## Dive's explosions, Steam Jet's scalding exhaust, Stone Spring's pillar,
## Burrow's burst and Flash Step's cut (the player does the moving). Hits go to
## the EnemySwarm when the level has one; without one the spells still show.

signal fireball_exploded(at: Vector3, hits: int)
signal sunlance_fired(from: Vector3, to: Vector3, hits: int)
signal black_hole_imploded(at: Vector3, hits: int)
signal quake_hit(at: Vector3, radius: float, hits: int)
## Blast Jump, Meteor Dive or Burrow went off.
signal exploded(spell_id: StringName, at: Vector3, hits: int)
signal wave_launched(at: Vector3)
signal wave_broke(at: Vector3)
## Quagmire's mud or Undertow's whirlpool appeared.
signal pool_placed(spell_id: StringName, at: Vector3)
signal pillar_raised(at: Vector3)
signal sentry_planted(at: Vector3)
signal sentry_fired(from: Vector3, to: Vector3)
signal flash_cut(from: Vector3, to: Vector3, hits: int)

const FIRE := Color(1.0, 0.5, 0.2)
const SUN := Color(1.0, 0.88, 0.45)
const VOID := Color(0.62, 0.35, 1.0)
const EARTH := Color(0.9, 0.7, 0.42)
const WATER := Color(0.3, 0.62, 1.0)
const MUD := Color(0.36, 0.25, 0.14)
const CRYSTAL := Color(0.95, 0.95, 0.55)
const FLASH := Color(0.85, 1.0, 0.9)
const STEAM := Color(0.92, 0.95, 1.0)
## Fireballs that hit nothing burst after this far.
const FIREBALL_REACH := 90.0
## Older sentries crumble when you plant more than this many.
const MAX_SENTRIES := 2
## Stone Spring's pillar footprint, and how long it takes to rise.
const PILLAR_WIDTH := 2.4
const PILLAR_RISE := 0.25

var player: Player
var rig: CameraRig
var fx: SpellFx
## Optional: without a swarm, spells only show.
var swarm: EnemySwarm
var settings: SpellSettings

## Each: {"node", "dir", "traveled"}.
var _fireballs: Array[Dictionary] = []
## Each: {"node", "ring", "dir", "age", "moving"}.
var _holes: Array[Dictionary] = []
## Each: {"node", "material", "age", "life"} for beams and light flashes.
var _fades: Array[Dictionary] = []
## Each: {"node", "front", "dir", "traveled", "foam"}.
var _waves: Array[Dictionary] = []
## Quagmire and Undertow. Each: {"id", "node", "spin", "material", "alpha",
## "center", "radius", "age", "life"}.
var _pools: Array[Dictionary] = []
## Each: {"body", "shape", "mesh", "height", "age"}.
var _pillars: Array[Dictionary] = []
## Each: {"node", "gem", "tip", "age", "next"}.
var _sentries: Array[Dictionary] = []
var _steam_puff := 0.0
var _rock: Material = load("res://level/materials/rock.tres")


func _ready() -> void:
	player.quake_released.connect(_quake)
	player.blast_jumped.connect(func(at: Vector3) -> void:
		_explode(&"blast_jump", at + Vector3.UP * 0.4, settings.blast_radius, settings.blast_damage, settings.blast_knockback, 4.0, FIRE))
	player.meteor_landed.connect(func(at: Vector3, _speed: float) -> void:
		_explode(&"meteor_dive", at + Vector3.UP * 0.4, settings.meteor_radius, settings.meteor_damage, settings.meteor_knockback, 6.0, FIRE.lerp(EARTH, 0.4))
		fx.burst_ring(at + Vector3.UP * 0.08, EARTH, 0.5, settings.meteor_radius * 1.1, 0.4))
	player.burrow_ended.connect(_burrow_burst)
	player.flash_stepped.connect(_flash_cut)
	player.stone_spring_cast.connect(_raise_pillar)


func cast(spell: Dictionary) -> void:
	match spell["id"]:
		&"fireball":
			_fireball()
		&"sunlance":
			_sunlance()
		&"black_hole":
			_black_hole()
		&"tidal_wave":
			_tidal_wave()
		&"quagmire":
			_quagmire()
		&"undertow":
			_undertow()
		&"crystal_sentry":
			_crystal_sentry()


func _physics_process(delta: float) -> void:
	_tick_fireballs(delta)
	_tick_holes(delta)
	_tick_waves(delta)
	_tick_pools(delta)
	_tick_sentries(delta)
	_tick_pillars(delta)
	_tick_steam(delta)
	_tick_fades(delta)


# --- Fireball: a bolt that bursts on whatever it meets ------------------------

func _fireball() -> void:
	var aim := _aim()
	var node := Node3D.new()
	node.add_child(_mesh(SpellFx.sphere_mesh(0.17), SpellFx.glow(FIRE.lightened(0.6), 1.0)))
	node.add_child(_mesh(SpellFx.sphere_mesh(0.4), SpellFx.glow(FIRE, 0.5)))
	var light := OmniLight3D.new()
	light.light_color = FIRE
	light.light_energy = 3.0
	light.omni_range = 6.0
	node.add_child(light)
	add_child(node)
	node.global_position = aim["from"]
	node.reset_physics_interpolation()
	_fireballs.append({"node": node, "dir": aim["dir"], "traveled": 0.0})


func _tick_fireballs(delta: float) -> void:
	for i in range(_fireballs.size() - 1, -1, -1):
		var f := _fireballs[i]
		var node: Node3D = f["node"]
		var dir: Vector3 = f["dir"]
		var from := node.global_position
		var to := from + dir * settings.fireball_speed * delta
		var hit := _ray(from, to)
		var at := Vector3.INF
		if not hit.is_empty():
			at = hit["position"] - dir * 0.2
		elif swarm and swarm.hit_test(to, 0.35):
			at = to
		elif float(f["traveled"]) > FIREBALL_REACH:
			at = to
		if at.is_finite():
			_explode_fireball(at)
			node.queue_free()
			_fireballs.remove_at(i)
		else:
			node.global_position = to
			f["traveled"] = float(f["traveled"]) + from.distance_to(to)


func _explode_fireball(at: Vector3) -> void:
	var hits := 0
	if swarm:
		hits = swarm.damage_sphere(at, settings.fireball_radius, settings.fireball_damage, settings.fireball_knockback, 3.0)
	fx.burst_sphere(at, FIRE, 0.4, settings.fireball_radius * 1.05, 0.35)
	fx.burst_sphere(at, FIRE.lightened(0.5), 0.2, settings.fireball_radius * 0.55, 0.2)
	_flash(at, FIRE, 6.0, 0.3)
	_shake_near(at, 0.25)
	fireball_exploded.emit(at, hits)


# --- Sunlance: an instant beam through everything in a line --------------------

func _sunlance() -> void:
	var cam := rig.camera.global_transform
	var from := cam.origin
	var end := from - cam.basis.z * settings.sunlance_range
	var hit := _ray(from, end)
	if not hit.is_empty():
		end = hit["position"]
	var hits := 0
	if swarm:
		hits = swarm.damage_segment(from, end, settings.sunlance_width, settings.sunlance_damage)
	_beam(fx.staff_tip(), end, SUN.lightened(0.3), 0.03, 0.22, 0.3)
	fx.burst_sphere(end, SUN, 0.2, 1.6, 0.25)
	_flash(end, SUN, 5.0, 0.2)
	sunlance_fired.emit(from, end, hits)


# --- Black Hole: a drifting orb that drags enemies in, then implodes ------------

func _black_hole() -> void:
	var aim := _aim()
	var dir: Vector3 = aim["dir"]
	# Keep it near the ground, where the enemies are.
	dir.y = clampf(dir.y, -0.25, 0.2)
	dir = dir.normalized()
	var node := Node3D.new()
	node.add_child(_mesh(SpellFx.sphere_mesh(0.45), _flat_material(Color(0.03, 0.0, 0.07))))
	node.add_child(_mesh(SpellFx.sphere_mesh(0.95), SpellFx.glow(VOID, 0.45)))
	var ring := _mesh(_torus(1.1, 1.3), SpellFx.glow(VOID.lightened(0.3), 0.7))
	node.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = VOID
	light.light_energy = 2.0
	light.omni_range = settings.black_hole_pull_radius
	node.add_child(light)
	add_child(node)
	node.global_position = aim["from"] + dir * 1.0
	node.reset_physics_interpolation()
	_holes.append({"node": node, "ring": ring, "dir": dir, "age": 0.0, "moving": true})


func _tick_holes(delta: float) -> void:
	for i in range(_holes.size() - 1, -1, -1):
		var h := _holes[i]
		var node: Node3D = h["node"]
		var age := float(h["age"]) + delta
		h["age"] = age
		var pos := node.global_position
		if h["moving"]:
			var dir: Vector3 = h["dir"]
			var to := pos + dir * settings.black_hole_speed * delta
			if _ray(pos, to + dir * 1.0).is_empty() and to.y > 0.6:
				node.global_position = to
				pos = to
			else:
				h["moving"] = false
		if swarm:
			swarm.pull(pos, settings.black_hole_pull_radius, settings.black_hole_pull_speed, settings.black_hole_dps, delta)
		var ring: Node3D = h["ring"]
		ring.rotation = Vector3(age * 1.3, age * 4.0, 0.0)
		node.scale = Vector3.ONE * (1.0 + 0.12 * sin(age * 14.0))
		if age >= settings.black_hole_duration:
			var hits := 0
			if swarm:
				hits = swarm.damage_sphere(pos, settings.black_hole_implode_radius, settings.black_hole_implode_damage, 6.0, 4.0)
			fx.burst_sphere(pos, VOID, settings.black_hole_implode_radius, 0.3, 0.25)
			fx.burst_sphere(pos, VOID.lightened(0.4), 0.3, settings.black_hole_implode_radius * 1.2, 0.4)
			_flash(pos, VOID, 7.0, 0.35)
			_shake_near(pos, 0.3)
			black_hole_imploded.emit(pos, hits)
			node.queue_free()
			_holes.remove_at(i)


# --- Quake: the blast where the player stood or landed -------------------------

func _quake(at: Vector3, impact_speed: float) -> void:
	var radius := settings.quake_radius + impact_speed * settings.quake_radius_per_speed
	var hits := 0
	if swarm:
		hits = swarm.damage_sphere(at + Vector3.UP * 0.3, radius, settings.quake_damage, settings.quake_knockback, settings.quake_lift)
	fx.burst_ring(at + Vector3.UP * 0.08, EARTH, 0.5, radius, 0.45)
	fx.burst_ring(at + Vector3.UP * 0.08, EARTH.lightened(0.4), 0.3, radius * 0.6, 0.3)
	rig.add_trauma(clampf(0.35 + impact_speed / 60.0, 0.0, 0.8))
	quake_hit.emit(at, radius, hits)


# --- Tidal Wave: a wall of water that carries enemies away ----------------------

func _tidal_wave() -> void:
	var dir := player.forward_dir()
	var front := player.global_position + dir * 0.8
	var node := Node3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(settings.tidal_width, 1.5, 0.7)
	# Plain see-through blue rather than glow, which piles up into white.
	var wall := _mesh(body, _flat_material(Color(WATER.darkened(0.1), 0.6)))
	wall.position = Vector3(0.0, 0.75, 0.35)
	node.add_child(wall)
	# A rolling crest along the top.
	var crest := CapsuleMesh.new()
	crest.radius = 0.45
	crest.height = settings.tidal_width + 0.9
	var curl := _mesh(crest, _flat_material(Color(WATER.lightened(0.45), 0.8)))
	curl.rotation = Vector3(0.0, 0.0, PI * 0.5)
	curl.position = Vector3(0.0, 1.55, 0.1)
	node.add_child(curl)
	add_child(node)
	node.global_transform = Transform3D(Basis(dir.cross(Vector3.UP), Vector3.UP, -dir), front)
	node.reset_physics_interpolation()
	_waves.append({"node": node, "front": front, "dir": dir, "traveled": 0.0, "foam": 0.0})
	wave_launched.emit(front)


func _tick_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		var node: Node3D = w["node"]
		var dir: Vector3 = w["dir"]
		var step := settings.tidal_speed * delta
		var front: Vector3 = w["front"] + dir * step
		w["traveled"] = float(w["traveled"]) + step
		var chest := front + Vector3.UP * 1.0
		if float(w["traveled"]) >= settings.tidal_range or not _ray(chest - dir * step, chest + dir * 0.5).is_empty():
			fx.burst_sphere(chest, WATER.lightened(0.3), 0.6, settings.tidal_width * 0.5, 0.4)
			wave_broke.emit(front)
			node.queue_free()
			_waves.remove_at(i)
			continue
		w["front"] = front
		node.global_position = front
		if swarm:
			swarm.sweep(front, dir, settings.tidal_width * 0.5, 1.8, settings.tidal_push, 2.5, settings.tidal_dps, delta)
		w["foam"] = float(w["foam"]) - delta
		if float(w["foam"]) <= 0.0:
			w["foam"] = 0.05
			var side := dir.cross(Vector3.UP) * randf_range(-0.5, 0.5) * settings.tidal_width
			fx.burst_sphere(front + side + Vector3.UP * 1.5, WATER.lightened(0.7), 0.2, 0.7, 0.3)


# --- Quagmire and Undertow: pools on the ground where you aim -------------------

func _quagmire() -> void:
	var at := player.ground_target(settings.quag_range)
	if not at.is_finite():
		return
	if swarm:
		swarm.add_slow_zone(at, settings.quag_radius, 1.0 - settings.quag_slow, settings.quag_duration)
	var mat := _flat_material(Color(MUD, 0.8))
	var node := Node3D.new()
	var disc := _mesh(_disc(), mat)
	disc.scale = Vector3(settings.quag_radius, 1.0, settings.quag_radius)
	node.add_child(disc)
	_add_pool(&"quagmire", at, node, null, mat, 0.8, settings.quag_radius, settings.quag_duration)


func _undertow() -> void:
	var at := player.ground_target(settings.undertow_range)
	if not at.is_finite():
		return
	var r := settings.undertow_radius
	var mat := SpellFx.glow(WATER, 0.35)
	var node := Node3D.new()
	var disc := _mesh(_disc(), mat)
	disc.scale = Vector3(r, 1.0, r)
	node.add_child(disc)
	# Two rings, one squashed, that spin like a whirlpool.
	var spin := Node3D.new()
	var outer := _mesh(_torus(0.9, 1.0), SpellFx.glow(WATER.lightened(0.4), 0.6))
	outer.scale = Vector3(r, 1.0, r)
	spin.add_child(outer)
	var inner := _mesh(_torus(0.85, 1.0), SpellFx.glow(Color(0.1, 0.2, 0.5), 0.8))
	inner.scale = Vector3(r * 0.5, 1.0, r * 0.35)
	spin.add_child(inner)
	node.add_child(spin)
	_add_pool(&"undertow", at, node, spin, mat, 0.35, r, settings.undertow_duration)


func _add_pool(id: StringName, at: Vector3, node: Node3D, spin: Node3D, mat: StandardMaterial3D, alpha: float, radius: float, life: float) -> void:
	add_child(node)
	node.global_position = at + Vector3.UP * 0.04
	node.reset_physics_interpolation()
	_pools.append({"id": id, "node": node, "spin": spin, "material": mat, "alpha": alpha,
		"center": at, "radius": radius, "age": 0.0, "life": life})
	fx.burst_ring(at + Vector3.UP * 0.08, mat.albedo_color.lightened(0.3), 0.5, radius, 0.4)
	pool_placed.emit(id, at)


func _tick_pools(delta: float) -> void:
	for i in range(_pools.size() - 1, -1, -1):
		var p := _pools[i]
		var age := float(p["age"]) + delta
		p["age"] = age
		var life := float(p["life"])
		var center: Vector3 = p["center"]
		var radius := float(p["radius"])
		var fade := clampf(age / 0.2, 0.0, 1.0) * clampf((life - age) / 0.5, 0.0, 1.0)
		(p["material"] as StandardMaterial3D).albedo_color.a = float(p["alpha"]) * fade
		if p["id"] == &"undertow":
			(p["spin"] as Node3D).rotation.y = age * 3.0
			if swarm:
				swarm.pull(center, radius, settings.undertow_pull, 0.0, delta)
				swarm.burn(center, radius, settings.undertow_dps, delta)
		elif randf() < delta * 6.0:
			var r := sqrt(randf()) * radius
			var a := randf() * TAU
			fx.burst_sphere(center + Vector3(cos(a) * r, 0.1, sin(a) * r), MUD.lightened(0.35), 0.1, 0.45, 0.4)
		if age >= life:
			(p["node"] as Node).queue_free()
			_pools.remove_at(i)


# --- Crystal Sentry: a crystal that shoots the nearest enemy ---------------------

func _crystal_sentry() -> void:
	var fwd := player.forward_dir()
	var at := _floor_below(player.global_position + fwd * 2.0 + Vector3.UP * 1.0, 3.0)
	if not at.is_finite():
		at = player.global_position
	var node := Node3D.new()
	var top := CylinderMesh.new()
	top.top_radius = 0.0
	top.bottom_radius = 0.32
	top.height = 0.8
	top.radial_segments = 4
	top.rings = 1
	var bottom := top.duplicate() as CylinderMesh
	bottom.top_radius = 0.32
	bottom.bottom_radius = 0.0
	bottom.height = 0.5
	var upper := _mesh(top, SpellFx.glow(CRYSTAL, 0.85))
	upper.position = Vector3(0.0, 1.35, 0.0)
	var lower := _mesh(bottom, SpellFx.glow(CRYSTAL.darkened(0.2), 0.85))
	lower.position = Vector3(0.0, 0.7, 0.0)
	var gem := Node3D.new()
	gem.add_child(upper)
	gem.add_child(lower)
	node.add_child(gem)
	var light := OmniLight3D.new()
	light.light_color = CRYSTAL
	light.light_energy = 1.5
	light.omni_range = 4.0
	light.position = Vector3(0.0, 1.1, 0.0)
	node.add_child(light)
	add_child(node)
	node.global_position = at
	node.reset_physics_interpolation()
	_sentries.append({"node": node, "gem": gem, "tip": at + Vector3.UP * 1.3, "age": 0.0, "next": 0.2})
	while _sentries.size() > MAX_SENTRIES:
		_crumble_sentry(0)
	fx.burst_ring(at + Vector3.UP * 0.06, CRYSTAL, 0.2, 1.6, 0.3)
	sentry_planted.emit(at)


func _tick_sentries(delta: float) -> void:
	for i in range(_sentries.size() - 1, -1, -1):
		var s := _sentries[i]
		var age := float(s["age"]) + delta
		s["age"] = age
		var gem: Node3D = s["gem"]
		gem.rotation.y = age * 1.5
		gem.position.y = 0.08 * sin(age * 3.0)
		if age >= settings.sentry_duration:
			_crumble_sentry(i)
			continue
		s["next"] = float(s["next"]) - delta
		if float(s["next"]) > 0.0 or swarm == null:
			continue
		s["next"] = settings.sentry_interval
		var tip: Vector3 = s["tip"]
		var target := swarm.nearest(tip, settings.sentry_range)
		if not target.is_finite() or not _ray(tip, target).is_empty():
			continue
		swarm.damage_sphere(target, 0.7, settings.sentry_damage)
		_beam(tip, target, CRYSTAL.lightened(0.3), 0.02, 0.05, 0.15)
		fx.burst_sphere(target, CRYSTAL, 0.1, 0.8, 0.15)
		sentry_fired.emit(tip, target)


func _crumble_sentry(i: int) -> void:
	var s := _sentries[i]
	fx.burst_sphere(s["tip"], CRYSTAL, 0.3, 1.4, 0.3)
	(s["node"] as Node).queue_free()
	_sentries.remove_at(i)


func sentry_count() -> int:
	return _sentries.size()


# --- Movement spells: what they hit and leave behind -----------------------------

## Damage, push and show an explosion. Returns how many enemies it hit.
func _explode(id: StringName, at: Vector3, radius: float, damage: float, knockback: float, lift: float, color: Color) -> int:
	var hits := 0
	if swarm:
		hits = swarm.damage_sphere(at, radius, damage, knockback, lift)
	fx.burst_sphere(at, color, 0.4, radius * 1.05, 0.35)
	fx.burst_sphere(at, color.lightened(0.5), 0.2, radius * 0.55, 0.2)
	_flash(at, color, 6.0, 0.3)
	_shake_near(at, 0.3)
	exploded.emit(id, at, hits)
	return hits


## Steam Jet scalds whatever is in its exhaust, under and behind you.
func _tick_steam(delta: float) -> void:
	if player.jet_left <= 0.0:
		return
	var dir := player.look_direction()
	dir.y = maxf(dir.y, -0.3)
	var exhaust := player.global_position + Vector3.UP * 0.6 - dir.normalized() * 1.2
	if swarm:
		swarm.burn(exhaust, settings.steam_radius, settings.steam_dps, delta)
	_steam_puff -= delta
	if _steam_puff <= 0.0:
		_steam_puff = 0.04
		fx.burst_sphere(exhaust + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)),
			STEAM, 0.25, 1.1, 0.4)


func _burrow_burst(at: Vector3) -> void:
	var hits := 0
	if swarm:
		hits = swarm.damage_sphere(at + Vector3.UP * 0.4, settings.burrow_radius, settings.burrow_damage, 6.0, settings.burrow_lift)
	fx.burst_ring(at + Vector3.UP * 0.06, EARTH, 0.3, settings.burrow_radius, 0.45)
	for k in 6:
		var a := TAU * k / 6.0
		fx.burst_sphere(at + Vector3(cos(a), 0.3, sin(a)) * 1.2, EARTH.darkened(0.2), 0.2, 0.9, 0.5)
	_shake_near(at, 0.3)
	exploded.emit(&"burrow", at, hits)


func _flash_cut(from: Vector3, to: Vector3) -> void:
	var a := from + Vector3.UP * 0.9
	var b := to + Vector3.UP * 0.9
	var hits := 0
	if swarm:
		hits = swarm.damage_segment(a, b, settings.flash_width, settings.flash_damage)
	_beam(a, b, FLASH, 0.15, 0.15, 0.35)
	fx.burst_sphere(b, FLASH, 0.3, 1.5, 0.25)
	flash_cut.emit(from, to, hits)


## Stone Spring: a stone pillar rises from `base` and stands for a while.
## Its collision switches on once it has risen, by when you are above it.
func _raise_pillar(base: Vector3, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Player.WORLD_MASK
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PILLAR_WIDTH, height, PILLAR_WIDTH)
	shape.shape = box
	shape.position = Vector3.UP * height * 0.5
	shape.disabled = true
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(PILLAR_WIDTH, height, PILLAR_WIDTH)
	mesh.mesh = block
	mesh.material_override = _rock
	body.add_child(mesh)
	add_child(body)
	body.global_position = base
	body.rotation.y = player.look_yaw
	body.reset_physics_interpolation()
	_pillars.append({"body": body, "shape": shape, "mesh": mesh, "height": height, "age": 0.0})
	_set_pillar_rise(_pillars.back(), 0.02)
	fx.burst_ring(base + Vector3.UP * 0.06, EARTH, 0.4, 3.0, 0.4)
	pillar_raised.emit(base)


func _tick_pillars(delta: float) -> void:
	for i in range(_pillars.size() - 1, -1, -1):
		var p := _pillars[i]
		var age := float(p["age"]) + delta
		p["age"] = age
		var life := settings.spring_duration
		var shape: CollisionShape3D = p["shape"]
		if age < PILLAR_RISE:
			_set_pillar_rise(p, 1.0 - pow(1.0 - age / PILLAR_RISE, 2.0))
		elif age < life - PILLAR_RISE:
			_set_pillar_rise(p, 1.0)
			if shape.disabled and not _pillar_holds_player(p):
				shape.set_deferred("disabled", false)
		elif age < life:
			if not shape.disabled:
				shape.set_deferred("disabled", true)
			_set_pillar_rise(p, (life - age) / PILLAR_RISE)
		else:
			(p["body"] as Node).queue_free()
			_pillars.remove_at(i)


func _set_pillar_rise(p: Dictionary, k: float) -> void:
	var mesh: MeshInstance3D = p["mesh"]
	var height := float(p["height"])
	k = maxf(k, 0.02)
	mesh.scale = Vector3(1.0, k, 1.0)
	mesh.position = Vector3.UP * height * k * 0.5


## True while the player's body is inside the pillar's block (a launch into
## a wall can leave you there), so its collision waits until you are out.
func _pillar_holds_player(p: Dictionary) -> bool:
	var body: Node3D = p["body"]
	var local := body.global_transform.affine_inverse() * player.global_position
	var reach := PILLAR_WIDTH * 0.5 + Player.RADIUS
	return absf(local.x) < reach and absf(local.z) < reach \
		and local.y < float(p["height"]) and local.y > -Player.STAND_HEIGHT


func pillar_count() -> int:
	return _pillars.size()


# --- Helpers ---------------------------------------------------------------------

## Where the crosshair points: the staff tip to start from, and the direction
## from it to whatever is under the crosshair, so bolts land where you aim.
func _aim() -> Dictionary:
	var cam := rig.camera.global_transform
	var far := cam.origin - cam.basis.z * 200.0
	var hit := _ray(cam.origin, far)
	var target: Vector3 = hit["position"] if not hit.is_empty() else far
	var from := fx.staff_tip()
	return {"from": from, "dir": (target - from).normalized()}


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Player.WORLD_MASK, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


## The floor under `from`, within `reach`, or Vector3.INF.
func _floor_below(from: Vector3, reach: float) -> Vector3:
	var hit := _ray(from, from + Vector3.DOWN * reach)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return hit["position"]


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _flat_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 40
	t.ring_segments = 6
	return t


## A flat disc of radius 1 on the ground, for pools.
func _disc() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 0.04
	c.radial_segments = 40
	c.rings = 1
	return c


## A beam from `a` to `b` that fades over `life` seconds.
func _beam(a: Vector3, b: Vector3, color: Color, start_radius: float, end_radius: float, life: float) -> void:
	var beam := CylinderMesh.new()
	beam.bottom_radius = start_radius
	beam.top_radius = end_radius
	beam.height = 1.0
	beam.radial_segments = 8
	beam.rings = 1
	var mat := SpellFx.glow(color, 0.95)
	var node := _mesh(beam, mat)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	SpellFx.stretch(node, a, b)
	_fades.append({"node": node, "material": mat, "age": 0.0, "life": life, "alpha": 0.95})


## A light that blooms and dies away, so blasts light up the arena.
func _flash(at: Vector3, color: Color, energy: float, life: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 10.0
	add_child(light)
	light.global_position = at + Vector3.UP * 0.5
	_fades.append({"node": light, "material": null, "age": 0.0, "life": life, "alpha": energy})


func _tick_fades(delta: float) -> void:
	for i in range(_fades.size() - 1, -1, -1):
		var f := _fades[i]
		var age := float(f["age"]) + delta
		f["age"] = age
		var k := 1.0 - clampf(age / float(f["life"]), 0.0, 1.0)
		var node: Node3D = f["node"]
		if node is OmniLight3D:
			(node as OmniLight3D).light_energy = float(f["alpha"]) * k
		else:
			# Beams only fade: their transform carries their length and aim.
			var mat: StandardMaterial3D = f["material"]
			mat.albedo_color.a = float(f["alpha"]) * k
		if k <= 0.0:
			node.queue_free()
			_fades.remove_at(i)


func _shake_near(at: Vector3, amount: float) -> void:
	var d := rig.global_position.distance_to(at)
	if d < 14.0:
		rig.add_trauma(amount * (1.0 - d / 14.0))
