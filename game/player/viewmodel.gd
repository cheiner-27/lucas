class_name Viewmodel
extends Node3D
## The floating staff in the lower right.
##
## Built from primitives so the prototype has no art dependencies. It lags
## behind mouse look (sway), bobs with your steps and strikes a pose for each
## movement state. The motes orbiting the crystal are your blink charges, and
## the crystal takes the color of the spell your code would cast.
##
## The whole model is scaled down and held very close to the camera. It looks
## normal size, but stays inside the player's collision capsule, so it can
## never poke through a wall you are standing against.

@export var player: Player
@export var rig: CameraRig

const MODEL_SCALE := 0.27
const REST_POSITION := Vector3(0.19, -0.215, -0.28)
const REST_ROTATION := Vector3(0.1, 0.2, -0.05)
const CRYSTAL_HEIGHT := 0.86
const CRYSTAL_GLOW := Color("49dcff")
const CRYSTAL_BODY := Color("9ff8ff")

## Optional: set by main so the crystal shows the spell being crafted.
var crafter: SpellCrafter:
	set(value):
		crafter = value
		crafter.spell_created.connect(func(_spell: Dictionary) -> void:
			_flash = 1.0
			_cast_kick = 1.0)

var _cast_kick := 0.0
var _sway := Vector2.ZERO
var _pose_position := Vector3.ZERO
var _pose_rotation := Vector3.ZERO
var _last_yaw := 0.0
var _last_pitch := 0.0
var _time := 0.0
var _flash := 0.0
var _crystal_material: StandardMaterial3D
var _motes: Array[MeshInstance3D] = []
var _mote_materials: Array[StandardMaterial3D] = []

var _staff := Node3D.new()


func _ready() -> void:
	scale = Vector3.ONE * MODEL_SCALE
	_staff.rotation = Vector3(deg_to_rad(-28.0), 0.0, deg_to_rad(9.0))
	add_child(_staff)
	_build_staff()
	_last_yaw = player.look_yaw
	_last_pitch = player.look_pitch
	player.blink_started.connect(func(_d: Vector3) -> void: _flash = 1.0)


func _process(delta: float) -> void:
	_time += delta
	# Sway: the staff lags behind your look direction, then springs back.
	var inv_dt := 1.0 / maxf(delta, 0.001)
	var yaw_speed := wrapf(player.look_yaw - _last_yaw, -PI, PI) * inv_dt
	var pitch_speed := (player.look_pitch - _last_pitch) * inv_dt
	_last_yaw = player.look_yaw
	_last_pitch = player.look_pitch
	var target_sway := Vector2(clampf(-yaw_speed * 0.025, -0.16, 0.16), clampf(-pitch_speed * 0.025, -0.12, 0.12))
	_sway = _sway.lerp(target_sway, 1.0 - exp(-12.0 * delta))

	var pose_position := Vector3.ZERO
	var pose_rotation := Vector3.ZERO
	match player.state:
		Player.State.GROUND:
			if player.sprinting:
				pose_position = Vector3(-0.01, -0.035, 0.03)
				pose_rotation = Vector3(-0.4, 0.25, 0.18)
		Player.State.AIR:
			pose_position = Vector3(0.0, 0.012, 0.0)
			pose_rotation = Vector3(0.12, 0.0, 0.0)
		Player.State.WALL_RUN:
			pose_position = Vector3(0.0, 0.01, 0.0)
			pose_rotation = Vector3(0.0, 0.0, -0.45 * player.wall_side())
		Player.State.SLIDE:
			pose_position = Vector3(0.01, 0.035, 0.0)
			pose_rotation = Vector3(0.25, 0.0, 0.5)
		Player.State.BLINK:
			pose_position = Vector3(-0.03, 0.03, -0.07)
			pose_rotation = Vector3(-0.6, -0.1, 0.0)
		Player.State.MANTLE:
			pose_position = Vector3(0.0, -0.09, 0.02)
			pose_rotation = Vector3(0.4, 0.0, 0.0)
		Player.State.GRAPPLE:
			# Held out toward the anchor, the tether running from the crystal.
			pose_position = Vector3(-0.04, 0.05, -0.05)
			pose_rotation = Vector3(-0.75, -0.15, 0.1)
	_pose_position = _pose_position.lerp(pose_position, 1.0 - exp(-11.0 * delta))
	_pose_rotation = _pose_rotation.lerp(pose_rotation, 1.0 - exp(-11.0 * delta))

	var bob := Vector3(sin(rig.bob_phase) * 0.009, -absf(sin(rig.bob_phase)) * 0.012, 0.0) * rig.bob_weight * GameSettings.head_bob
	var dip_lag := Vector3(0.0, rig.dip * 0.25, 0.0)
	# Casting thrusts the staff forward, then it eases back.
	_cast_kick = maxf(_cast_kick - delta * 5.0, 0.0)
	var kick := _cast_kick * _cast_kick
	position = REST_POSITION + _pose_position + bob + dip_lag + Vector3(_sway.x, _sway.y, 0.0) * 0.08 + Vector3(-0.02, 0.015, -0.07) * kick
	rotation = REST_ROTATION + _pose_rotation + Vector3(_sway.y, _sway.x, _sway.x * 0.5) + Vector3(-0.55, 0.0, 0.0) * kick

	_update_crystal(delta)


## The crystal's position in the world: where spells leave the staff.
func crystal_position() -> Vector3:
	return _staff.to_global(Vector3(0.0, CRYSTAL_HEIGHT, 0.0))


func _update_crystal(delta: float) -> void:
	_flash = maxf(_flash - delta * 3.0, 0.0)
	var max_charges := player.settings.blink_charges
	var glow := 2.2 + sin(_time * 3.0) * 0.4 + _flash * 6.0
	var tint := CRYSTAL_GLOW
	var body := CRYSTAL_BODY
	var ready_spell := crafter.preview() if crafter else {}
	if not ready_spell.is_empty():
		# A dimmer, faster pulse, so the spell's color shows instead of
		# washing out to white.
		tint = SpellBook.color_of(ready_spell)
		body = tint.lightened(0.2)
		glow = 1.3 + sin(_time * 9.0) * 0.45 + _flash * 6.0
	var follow := 1.0 - exp(-12.0 * delta)
	_crystal_material.emission = _crystal_material.emission.lerp(tint, follow)
	_crystal_material.albedo_color = _crystal_material.albedo_color.lerp(body, follow)
	_crystal_material.emission_energy_multiplier = glow
	for i in _motes.size():
		var mote := _motes[i]
		mote.visible = i < max_charges
		var fill := clampf(player.blink_charges - i, 0.0, 1.0)
		var angle := _time * 2.4 + TAU * float(i) / float(maxi(max_charges, 1))
		mote.position = Vector3(cos(angle) * 0.17, CRYSTAL_HEIGHT + sin(angle * 2.0) * 0.04, sin(angle) * 0.17)
		var is_full := fill >= 1.0
		mote.scale = Vector3.ONE * (1.0 if is_full else lerpf(0.3, 0.7, fill))
		_mote_materials[i].emission_energy_multiplier = 4.0 if is_full else 0.6


func _build_staff() -> void:
	var wood := _toon_material(Color("6b4632"))
	var gold := _toon_material(Color("e9b949"))
	gold.rim_enabled = true
	gold.rim = 0.5
	var wrap := _toon_material(Color("3a2a4a"))
	_crystal_material = _toon_material(CRYSTAL_BODY)
	_crystal_material.emission_enabled = true
	_crystal_material.emission = CRYSTAL_GLOW

	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.026
	shaft.bottom_radius = 0.034
	shaft.height = 1.15
	shaft.radial_segments = 10
	_part(shaft, wood, Vector3(0.0, 0.15, 0.0))

	var pommel := SphereMesh.new()
	pommel.radius = 0.048
	pommel.height = 0.096
	pommel.radial_segments = 8
	pommel.rings = 4
	_part(pommel, gold, Vector3(0.0, -0.43, 0.0))

	for y: float in [-0.02, 0.06, 0.5]:
		var band := TorusMesh.new()
		band.inner_radius = 0.026
		band.outer_radius = 0.045
		band.rings = 12
		band.ring_segments = 6
		_part(band, wrap if y < 0.3 else gold, Vector3(0.0, y, 0.0))

	for spin: float in [0.0, PI * 0.5]:
		var cage := TorusMesh.new()
		cage.inner_radius = 0.1
		cage.outer_radius = 0.118
		cage.rings = 16
		cage.ring_segments = 6
		var c := _part(cage, gold, Vector3(0.0, CRYSTAL_HEIGHT, 0.0))
		c.rotation = Vector3(PI * 0.5, spin, 0.0)

	var crystal := SphereMesh.new()
	crystal.radius = 0.075
	crystal.height = 0.24
	crystal.radial_segments = 5
	crystal.rings = 2
	_part(crystal, _crystal_material, Vector3(0.0, CRYSTAL_HEIGHT, 0.0))

	for i in 5:
		var mote_mesh := SphereMesh.new()
		mote_mesh.radius = 0.024
		mote_mesh.height = 0.048
		mote_mesh.radial_segments = 6
		mote_mesh.rings = 3
		var mat := _toon_material(Color("e7fbff"))
		mat.emission_enabled = true
		mat.emission = Color("7fe9ff")
		_mote_materials.append(mat)
		_motes.append(_part(mote_mesh, mat, Vector3.ZERO))


func _part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_staff.add_child(mi)
	return mi


static func _toon_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.55
	return m
