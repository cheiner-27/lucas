class_name SpellCombat
extends Node3D
## Carries out the built damage spells: Fireball, Sunlance and Black Hole
## when they are cast, and Quake's blast when the player releases it (the
## player handles the slam down). Hits go to the EnemySwarm when the level
## has one; without one the spells still fly and burst against the level.

signal fireball_exploded(at: Vector3, hits: int)
signal sunlance_fired(from: Vector3, to: Vector3, hits: int)
signal black_hole_imploded(at: Vector3, hits: int)
signal quake_hit(at: Vector3, radius: float, hits: int)

const FIRE := Color(1.0, 0.5, 0.2)
const SUN := Color(1.0, 0.88, 0.45)
const VOID := Color(0.62, 0.35, 1.0)
const EARTH := Color(0.9, 0.7, 0.42)
## Fireballs that hit nothing burst after this far.
const FIREBALL_REACH := 90.0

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


func _ready() -> void:
	player.quake_released.connect(_quake)


func cast(spell: Dictionary) -> void:
	match spell["id"]:
		&"fireball":
			_fireball()
		&"sunlance":
			_sunlance()
		&"black_hole":
			_black_hole()


func _physics_process(delta: float) -> void:
	_tick_fireballs(delta)
	_tick_holes(delta)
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
	var beam := CylinderMesh.new()
	beam.bottom_radius = 0.03
	beam.top_radius = 0.22
	beam.height = 1.0
	beam.radial_segments = 8
	beam.rings = 1
	var mat := SpellFx.glow(SUN.lightened(0.3), 0.95)
	var node := _mesh(beam, mat)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	SpellFx.stretch(node, fx.staff_tip(), end)
	_fades.append({"node": node, "material": mat, "age": 0.0, "life": 0.3, "alpha": 0.95})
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
	node.add_child(_mesh(SpellFx.sphere_mesh(0.45), _dark_material()))
	node.add_child(_mesh(SpellFx.sphere_mesh(0.95), SpellFx.glow(VOID, 0.45)))
	var torus := TorusMesh.new()
	torus.inner_radius = 1.1
	torus.outer_radius = 1.3
	torus.rings = 32
	torus.ring_segments = 6
	var ring := _mesh(torus, SpellFx.glow(VOID.lightened(0.3), 0.7))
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


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _dark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.03, 0.0, 0.07)
	return m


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
