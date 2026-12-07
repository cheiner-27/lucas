class_name SpellFx
extends Node3D
## Spell visuals that follow the player: Void Tether's line from the staff to
## the anchor, Eclipse Step's bursts, Updraft's column of wind, Meteor Dive's
## trail of fire, and the dirt Burrow throws up. SpellCombat and SpellPassives
## draw what spells leave in the world; the bursts here are shared with them.
##
## While your code makes an aimed spell, a marker shows where it would go: an
## orb where the tether would latch, a ring and a body-height column where
## the teleport would put you, a ring the size of the blast or pool where
## Meteor Dive, Quagmire or Undertow would land, and where Burrow comes up.

## The staff's crystal, in camera space (see Viewmodel).
const STAFF_TIP := Vector3(0.16, -0.03, -0.45)
## Seconds for the tether to shoot out to the anchor.
const TETHER_SHOOT_TIME := 0.07

var player: Player
var rig: CameraRig
var crafter: SpellCrafter
## Optional: where spells leave the staff. Without it, STAFF_TIP is used.
var staff: Viewmodel

## Each burst: {"node", "material", "age", "life", "from", "to"}.
var _bursts: Array[Dictionary] = []
var _tether: MeshInstance3D
var _anchor_orb: MeshInstance3D
var _tether_marker: MeshInstance3D
var _eclipse_ring: MeshInstance3D
var _eclipse_column: MeshInstance3D
var _eclipse_beam: MeshInstance3D
## The ground ring for Meteor Dive, Quagmire, Undertow and Burrow.
var _area_ring: MeshInstance3D
var _area_mat: StandardMaterial3D
var _trail := 0.0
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
	var area := TorusMesh.new()
	area.inner_radius = 0.94
	area.outer_radius = 1.0
	area.rings = 48
	area.ring_segments = 4
	_area_mat = glow(Color.WHITE, 0.7)
	_area_ring = _overlay_mesh(area, _area_mat)
	player.grapple_started.connect(func(anchor: Vector3) -> void:
		_tether_out = 0.0
		_burst(_sphere(), anchor, tether_color, 0.1, 0.9, 0.25))
	player.eclipse_stepped.connect(func(from: Vector3, to: Vector3) -> void:
		_burst(_sphere(), from + Vector3.UP * 0.9, eclipse_color, 0.5, 1.7, 0.45)
		_burst(_ring(), to + Vector3.UP * 0.05, eclipse_color.lightened(0.3), 0.3, 2.4, 0.4))
	var wind := SpellBook.color_of(SpellBook.by_id(Player.UPDRAFT))
	player.updraft_cast.connect(func(at: Vector3) -> void:
		for k in 4:
			_burst(_ring(), at + Vector3.UP * (0.1 + 1.4 * k), wind.lightened(0.2 * k), 0.4, 1.6 + 0.3 * k, 0.35 + 0.08 * k))
	var earth := SpellBook.ELEMENT_COLORS[SpellBook.Element.GROUND]
	player.burrow_started.connect(func(from: Vector3, _to: Vector3) -> void:
		_burst(_ring(), from + Vector3.UP * 0.06, earth, 0.3, 2.2, 0.4)
		_burst(_sphere(), from + Vector3.UP * 0.4, earth.darkened(0.25), 0.3, 1.3, 0.4))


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
	_area_ring.visible = false
	if crafter == null or player.state == Player.State.GRAPPLE:
		return
	var spell := crafter.aim_spell()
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
		Player.METEOR_DIVE:
			var ss := player.spell_settings
			_show_area(player.ground_target(ss.meteor_range), ss.meteor_radius, spell, pulse)
		Player.QUAGMIRE:
			var ss := player.spell_settings
			_show_area(player.ground_target(ss.quag_range), ss.quag_radius, spell, pulse)
		Player.UNDERTOW:
			var ss := player.spell_settings
			_show_area(player.ground_target(ss.undertow_range), ss.undertow_radius, spell, pulse)
		Player.BURROW:
			if player.can_cast_spell(Player.BURROW):
				_show_area(player.burrow_exit(), player.spell_settings.burrow_radius, spell, pulse)


func _show_area(at: Vector3, radius: float, spell: Dictionary, pulse: float) -> void:
	if not at.is_finite():
		return
	_area_ring.visible = true
	_area_ring.global_position = at + Vector3.UP * 0.06
	_area_ring.scale = Vector3(radius, 1.0, radius) * lerpf(1.0, pulse, 0.3)
	_area_mat.albedo_color = Color(SpellBook.color_of(spell).lightened(0.3), 0.75)


func _physics_process(delta: float) -> void:
	if player.is_diving():
		_trail -= delta
		if _trail <= 0.0:
			_trail = 0.03
			_burst(_sphere(), player.global_position + Vector3.UP * 0.9, Color(1.0, 0.5, 0.2), 0.5, 0.9, 0.3)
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
