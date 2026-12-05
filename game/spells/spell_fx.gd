class_name SpellFx
extends Node3D
## Spell visuals.
##
## Built spells: Void Tether draws a tether from the staff to the anchor, and
## Eclipse Step leaves a burst where you were and where you land. While your
## code makes one of them, a marker shows where it would go: an orb where the
## tether would latch, a ring and a body-height column where you would arrive.
##
## Spells not built yet play stand-ins that only show a spell went off: an
## attack fires a glowing bolt toward the crosshair, a movement spell pops a
## ring at your feet, a passive pulses around you.

const BOLT_SPEED := 45.0
const BOLT_LIFE := 2.0
## How far the crosshair is traced to find what a bolt should fly at.
const AIM_RANGE := 90.0
## The staff's crystal, in camera space (see Viewmodel).
const STAFF_TIP := Vector3(0.16, -0.03, -0.45)
## Seconds for the tether to shoot out to the anchor.
const TETHER_SHOOT_TIME := 0.07

var player: Player
var rig: CameraRig
var crafter: SpellCrafter
## Optional: where spells leave the staff. Without it, STAFF_TIP is used.
var staff: Viewmodel

## Each bolt: {"node", "dir", "life", "color"}.
var _bolts: Array[Dictionary] = []
## Each burst: {"node", "material", "age", "life", "from", "to"}.
var _bursts: Array[Dictionary] = []
var _tether: MeshInstance3D
var _anchor_orb: MeshInstance3D
var _tether_marker: MeshInstance3D
var _eclipse_ring: MeshInstance3D
var _eclipse_column: MeshInstance3D
var _eclipse_beam: MeshInstance3D
var _tether_out := 0.0
var _time := 0.0


func _ready() -> void:
	var tether_color := SpellBook.color_of(SpellBook.by_id(Player.TETHER))
	var eclipse_color := SpellBook.color_of(SpellBook.by_id(Player.ECLIPSE))
	# Thin at the staff, wider at the anchor, so it reads as a line at both ends.
	var line := CylinderMesh.new()
	line.top_radius = 0.05
	line.bottom_radius = 0.004
	line.height = 1.0
	line.radial_segments = 6
	line.rings = 1
	_tether = _overlay_mesh(line, glow(tether_color.lightened(0.3), 0.9))
	_anchor_orb = _overlay_mesh(sphere_mesh(0.16), glow(tether_color.lightened(0.4), 0.9))
	_tether_marker = _overlay_mesh(sphere_mesh(0.12), glow(tether_color.lightened(0.3), 0.8))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.5
	ring.rings = 32
	ring.ring_segments = 6
	_eclipse_ring = _overlay_mesh(ring, glow(eclipse_color.lightened(0.3), 0.85))
	var column := CylinderMesh.new()
	column.top_radius = Player.RADIUS
	column.bottom_radius = Player.RADIUS
	column.height = Player.STAND_HEIGHT
	column.radial_segments = 16
	_eclipse_column = _overlay_mesh(column, glow(eclipse_color, 0.28))
	var beam := CylinderMesh.new()
	beam.top_radius = 0.03
	beam.bottom_radius = 0.03
	beam.height = 6.0
	beam.radial_segments = 6
	_eclipse_beam = _overlay_mesh(beam, glow(eclipse_color.lightened(0.4), 0.6))
	player.grapple_started.connect(func(anchor: Vector3) -> void:
		_tether_out = 0.0
		_burst(_sphere(), anchor, tether_color, 0.1, 0.9, 0.25))
	player.eclipse_stepped.connect(func(from: Vector3, to: Vector3) -> void:
		_burst(_sphere(), from + Vector3.UP * 0.9, eclipse_color, 0.5, 1.7, 0.45)
		_burst(_ring(), to + Vector3.UP * 0.05, eclipse_color.lightened(0.3), 0.3, 2.4, 0.4))


func on_spell_created(spell: Dictionary) -> void:
	if SpellBook.is_built(spell):
		return # the player carries it out; the signals above draw it
	var color := SpellBook.color_of(spell)
	if SpellBook.is_passive(spell):
		_burst(_sphere(), player.global_position + Vector3.UP * 0.9, color, 0.5, 2.6, 0.6)
	elif spell["role"] == SpellBook.Role.MOVEMENT:
		_burst(_ring(), player.global_position + Vector3.UP * 0.06, color, 0.4, 3.4, 0.5)
		_burst(_ring(), player.global_position + Vector3.UP * 0.06, color.lightened(0.4), 0.2, 2.0, 0.35)
	else:
		_fire_bolt(color)


## Tether and markers follow the camera, so they update every rendered frame.
func _process(delta: float) -> void:
	_time += delta
	var grappling := player.state == Player.State.GRAPPLE
	_tether.visible = grappling
	_anchor_orb.visible = grappling
	if grappling:
		_tether_out = minf(_tether_out + delta / TETHER_SHOOT_TIME, 1.0)
		var from := staff_tip()
		stretch(_tether, from, from.lerp(player.grapple_anchor, _tether_out))
		_anchor_orb.global_position = player.grapple_anchor
		_anchor_orb.scale = Vector3.ONE * (1.0 + 0.25 * sin(_time * 18.0))
	_update_markers()


func _update_markers() -> void:
	_tether_marker.visible = false
	_eclipse_ring.visible = false
	_eclipse_column.visible = false
	_eclipse_beam.visible = false
	if crafter == null or player.state == Player.State.GRAPPLE:
		return
	var spell := crafter.preview()
	if spell.is_empty():
		return
	var pulse := 1.0 + 0.15 * sin(_time * 8.0)
	match spell["id"]:
		Player.TETHER:
			var hit := player.grapple_target()
			if not hit.is_empty():
				var anchor: Vector3 = hit["position"]
				_tether_marker.visible = true
				_tether_marker.global_position = anchor
				_tether_marker.scale = Vector3.ONE * pulse * _screen_scale(anchor, 0.14)
		Player.ECLIPSE:
			var target := player.eclipse_target()
			if not target.is_empty():
				var feet: Vector3 = target["feet"]
				_eclipse_ring.visible = true
				_eclipse_ring.global_position = feet + Vector3.UP * 0.04
				_eclipse_ring.scale = Vector3.ONE * pulse * _screen_scale(feet, 0.08)
				_eclipse_beam.visible = true
				_eclipse_beam.global_position = feet + Vector3.UP * 3.0
				var beam_width := _screen_scale(feet, 0.1)
				_eclipse_beam.scale = Vector3(beam_width, 1.0, beam_width)
				_eclipse_column.visible = true
				var height := Player.CROUCH_HEIGHT if bool(target["crouch"]) else Player.STAND_HEIGHT
				_eclipse_column.global_position = feet + Vector3.UP * height * 0.5
				_eclipse_column.scale = Vector3(1.0, height / Player.STAND_HEIGHT, 1.0)


func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for i in range(_bolts.size() - 1, -1, -1):
		var b := _bolts[i]
		var node: Node3D = b["node"]
		var dir: Vector3 = b["dir"]
		var from := node.global_position
		var to := from + dir * BOLT_SPEED * delta
		var q := PhysicsRayQueryParameters3D.create(from, to, Player.WORLD_MASK, [player.get_rid()])
		var hit := space.intersect_ray(q)
		b["life"] = float(b["life"]) - delta
		if not hit.is_empty() or float(b["life"]) <= 0.0:
			var at: Vector3 = hit["position"] if not hit.is_empty() else from
			_burst(_sphere(), at, b["color"], 0.2, 1.8, 0.3)
			node.queue_free()
			_bolts.remove_at(i)
		else:
			node.global_position = to
	for i in range(_bursts.size() - 1, -1, -1):
		var s := _bursts[i]
		s["age"] = float(s["age"]) + delta
		var t := clampf(float(s["age"]) / float(s["life"]), 0.0, 1.0)
		var node: Node3D = s["node"]
		var radius := lerpf(s["from"], s["to"], 1.0 - pow(1.0 - t, 3.0))
		node.scale = Vector3.ONE * radius
		var mat: StandardMaterial3D = s["material"]
		# Seen from inside, a blast would wash the whole screen out.
		var inside := rig.camera.global_position.distance_to(node.global_position) < radius
		mat.albedo_color.a = 0.85 * (1.0 - t) * (0.2 if inside else 1.0)
		if t >= 1.0:
			node.queue_free()
			_bursts.remove_at(i)


## Grow a marker with distance so it stays readable far away: never below its
## real size, and about `per_meter` times its size per meter away.
func _screen_scale(point: Vector3, per_meter: float) -> float:
	return maxf(1.0, rig.camera.global_position.distance_to(point) * per_meter)


func staff_tip() -> Vector3:
	if staff:
		return staff.crystal_position()
	return rig.camera.global_transform * STAFF_TIP


func _fire_bolt(color: Color) -> void:
	var cam := rig.camera.global_transform
	var start := staff_tip()
	var aim_from := cam.origin
	var aim_to := aim_from - cam.basis.z * AIM_RANGE
	var q := PhysicsRayQueryParameters3D.create(aim_from, aim_to, Player.WORLD_MASK, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var target: Vector3 = hit["position"] if not hit.is_empty() else aim_to
	var bolt := Node3D.new()
	var core := MeshInstance3D.new()
	core.mesh = sphere_mesh(0.11)
	core.material_override = glow(color.lightened(0.55), 1.0)
	bolt.add_child(core)
	var halo := MeshInstance3D.new()
	halo.mesh = sphere_mesh(0.28)
	halo.material_override = glow(color, 0.45)
	bolt.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.5
	light.omni_range = 5.0
	bolt.add_child(light)
	add_child(bolt)
	bolt.global_position = start
	bolt.reset_physics_interpolation()
	_bolts.append({"node": bolt, "dir": (target - start).normalized(), "life": BOLT_LIFE, "color": color})


## A glowing sphere that grows from `from` to `to` meters and fades over
## `life` seconds. Used by SpellCombat too.
func burst_sphere(at: Vector3, color: Color, from: float, to: float, life: float) -> void:
	_burst(_sphere(), at, color, from, to, life)


## A flat glowing ring that grows and fades, like a shockwave on the ground.
func burst_ring(at: Vector3, color: Color, from: float, to: float, life: float) -> void:
	_burst(_ring(), at, color, from, to, life)


func _burst(mesh: Mesh, at: Vector3, color: Color, from: float, to: float, life: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := glow(color, 0.85)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at
	node.scale = Vector3.ONE * from
	node.reset_physics_interpolation()
	_bursts.append({"node": node, "material": mat, "age": 0.0, "life": life, "from": from, "to": to})


## A mesh moved every rendered frame, so physics interpolation must not smooth
## it a second time.
func _overlay_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.visible = false
	add_child(node)
	return node


## Point a unit-height cylinder from `from` to `to`.
static func stretch(node: Node3D, from: Vector3, to: Vector3) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.001:
		node.visible = false
		return
	var y := d / length
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.0001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	node.global_transform = Transform3D(Basis(x, y * length, z), (from + to) * 0.5)


func _ring() -> Mesh:
	var m := TorusMesh.new()
	m.inner_radius = 0.86
	m.outer_radius = 1.0
	m.rings = 40
	m.ring_segments = 6
	return m


func _sphere() -> Mesh:
	return sphere_mesh(1.0)


static func sphere_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


static func glow(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color, alpha)
	return m
