class_name SpellNode
extends Node3D
## What SpellCombat, SpellAreas and SpellPassives share: the references they
## are wired with, how hard and how wide a spell hits right now (SpellMods),
## hits on the swarm that know whether they are Fire damage (for Oil Spray),
## and small helpers for meshes, beams and flashes that fade.

const FIRE := Color(1.0, 0.5, 0.2)
const SUN := Color(1.0, 0.88, 0.45)
const VOID := Color(0.62, 0.35, 1.0)
const EARTH := Color(0.9, 0.7, 0.42)
const WATER := Color(0.3, 0.62, 1.0)
const MUD := Color(0.36, 0.25, 0.14)
const ICE := Color(0.75, 0.92, 1.0)
const POISON := Color(0.5, 0.9, 0.3)
const FLASH := Color(0.85, 1.0, 0.9)
const STEAM := Color(0.92, 0.95, 1.0)
const LAVA := Color(1.0, 0.35, 0.1)

var player: Player
var rig: CameraRig
var fx: SpellFx
## Optional: without a swarm, spells only show.
var swarm: EnemySwarm
var settings: SpellSettings
## Forge, Ripple and Steadfast. Made here if nobody shares one.
var mods: SpellMods
## Optional (only the combat run has health): Life Drain and Healing Spring
## heal it.
var health: PlayerHealth

## Each: {"node", "material", "age", "life", "alpha"} for beams and flashes.
var _fades: Array[Dictionary] = []


func _ready() -> void:
	if mods == null:
		mods = SpellMods.new()
		mods.player = player
		mods.settings = settings


func _physics_process(delta: float) -> void:
	_tick_fades(delta)


# --- Hits on the swarm -------------------------------------------------------------
#
# Every hit names the spell it comes from, so Fire spells wash oil off.

func _is_fire(id: StringName) -> bool:
	return SpellBook.has_element(id, SpellBook.Element.FIRE)


func _hit_sphere(id: StringName, center: Vector3, radius: float, damage: float, knockback := 0.0, lift := 0.0) -> int:
	if swarm == null:
		return 0
	swarm.fire = _is_fire(id)
	var hits := swarm.damage_sphere(center, radius, damage, knockback, lift)
	swarm.fire = false
	return hits


func _hit_segment(id: StringName, a: Vector3, b: Vector3, width: float, damage: float) -> int:
	if swarm == null:
		return 0
	swarm.fire = _is_fire(id)
	var hits := swarm.damage_segment(a, b, width, damage)
	swarm.fire = false
	return hits


func _burn(id: StringName, center: Vector3, radius: float, dps: float, delta: float) -> int:
	if swarm == null:
		return 0
	swarm.fire = _is_fire(id)
	var hits := swarm.burn(center, radius, dps, delta)
	swarm.fire = false
	return hits


## Hurt each listed enemy by `amount`, then remove the dead.
func _hurt_each(id: StringName, indices: PackedInt32Array, amount: float) -> void:
	if swarm == null:
		return
	swarm.fire = _is_fire(id)
	for i in indices:
		swarm.hurt(i, amount)
	swarm.fire = false
	swarm.reap()


## Throw each listed enemy away from `from` (flat) at `speed`, `lift` up.
func _knock_away(indices: PackedInt32Array, from: Vector3, speed: float, lift: float) -> void:
	for i in indices:
		var p := swarm.body_of(i)
		var out := Vector3(p.x - from.x, 0.0, p.z - from.z)
		out = out.normalized() if out.length_squared() > 0.0001 else Vector3.RIGHT
		swarm.knock(i, out * speed + Vector3.UP * lift)


# --- Helpers -----------------------------------------------------------------------

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, Player.WORLD_MASK, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


## The floor under `from`, within `reach`, or Vector3.INF.
func _floor_below(from: Vector3, reach: float) -> Vector3:
	var hit := _ray(from, from + Vector3.DOWN * reach)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return hit["position"]


## The wizard's body, a little under chest height.
func _body() -> Vector3:
	return player.global_position + Vector3.UP * 0.9


## Is the wizard standing (or about) within `radius` of `center` on the
## ground there?
func _player_in(center: Vector3, radius: float, height := 2.0) -> bool:
	var p := player.global_position
	return Vector2(p.x - center.x, p.z - center.z).length() <= radius and absf(p.y - center.y) <= height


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


## A node holding `mesh`, added to the scene at `at`.
func _place(mesh: MeshInstance3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.add_child(mesh)
	add_child(node)
	node.global_position = at
	node.reset_physics_interpolation()
	return node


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
	if rig == null:
		return
	var d := rig.global_position.distance_to(at)
	if d < 14.0:
		rig.add_trauma(amount * (1.0 - d / 14.0))
