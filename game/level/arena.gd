extends Node3D
## The swarm sandbox: a walled square arena with things to move around and up.
## A tall tower to grapple, two long walls to wall run, a ring of pillars,
## raised decks with ramps, and low walls to vault. Built in code from the
## playground's materials, so there is no generated scene to keep in step.
##
## Enemies can't climb: every footprint here goes to the swarm as an obstacle,
## so standing on a deck keeps you out of reach.

const HALF := 60.0
const WALL_HEIGHT := 12.0
const KILL_HEIGHT := -24.0

var _obstacles: Array[Rect2] = []
var _mats: Dictionary = {}


func _ready() -> void:
	set_meta("kill_height", KILL_HEIGHT)
	for id: String in ["ground", "stone", "trim", "wallrun", "ledge", "pillar", "slide"]:
		_mats[id] = load("res://level/materials/%s.tres" % id)
	_add_environment()
	_build()


## Where enemies may walk (XZ, meters): the floor inside the outer walls.
func walk_bounds() -> Rect2:
	return Rect2(-HALF + 1.0, -HALF + 1.0, HALF * 2.0 - 2.0, HALF * 2.0 - 2.0)


## Footprints (XZ, meters) enemies have to go around.
func obstacles() -> Array[Rect2]:
	return _obstacles


func _build() -> void:
	_box(-HALF - 10.0, HALF + 10.0, -3.0, 0.0, -HALF - 10.0, HALF + 10.0, "ground", false)
	# Outer walls.
	var t := 1.5
	_box(-HALF - t, HALF + t, 0.0, WALL_HEIGHT, -HALF - t, -HALF, "stone", false)
	_box(-HALF - t, HALF + t, 0.0, WALL_HEIGHT, HALF, HALF + t, "stone", false)
	_box(-HALF - t, -HALF, 0.0, WALL_HEIGHT, -HALF, HALF, "stone", false)
	_box(HALF, HALF + t, 0.0, WALL_HEIGHT, -HALF, HALF, "stone", false)
	# The tower: 16 m, the thing to grapple up.
	_box(-5.0, 5.0, 0.0, 16.0, -35.0, -25.0, "stone")
	_box(-5.6, 5.6, 15.4, 16.3, -35.6, -24.4, "trim", false)
	# A ring of pillars around the middle.
	for k in 8:
		var a := deg_to_rad(22.5 + 45.0 * k)
		var c := Vector2(cos(a), sin(a)) * 18.0
		_box(c.x - 1.2, c.x + 1.2, 0.0, 7.0, c.y - 1.2, c.y + 1.2, "pillar")
	# Two long walls to wall run.
	_box(-36.0, -35.0, 0.0, 8.0, -22.0, 22.0, "wallrun")
	_box(35.0, 36.0, 0.0, 8.0, -22.0, 22.0, "wallrun")
	# Raised decks in the corners, each with a ramp down toward the middle.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x0 := minf(38.0 * sx, 50.0 * sx)
			var z0 := minf(38.0 * sz, 50.0 * sz)
			_box(x0, x0 + 12.0, 0.0, 4.0, z0, z0 + 12.0, "ledge")
			_ramp(Vector3(38.0 * sx, 4.0, 44.0 * sz), Vector3(26.0 * sx, 0.0, 44.0 * sz), 5.0)
	# A big deck to the south with a long ramp: slide down it for speed.
	_box(-12.0, 12.0, 0.0, 5.0, 40.0, 52.0, "ledge")
	_ramp(Vector3(0.0, 5.0, 40.0), Vector3(0.0, 0.0, 26.0), 8.0)
	# Low walls to vault.
	for sx: float in [-1.0, 1.0]:
		_box(minf(11.0 * sx, 17.0 * sx), maxf(11.0 * sx, 17.0 * sx), 0.0, 1.1, -46.5, -45.5, "trim")
		_box(minf(47.5 * sx, 48.5 * sx), maxf(47.5 * sx, 48.5 * sx), 0.0, 1.1, 5.0, 11.0, "trim")
	_sign("SWARM SANDBOX\n= more enemies   - fewer   K clear\nEsc menu: back to the time trial", Vector3(0.0, 3.2, 3.0))


## An axis-aligned box from its min and max corners. `blocks` sends its
## footprint to the swarm.
func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String, blocks := true) -> void:
	var size := Vector3(x1 - x0, y1 - y0, z1 - z0)
	var body := StaticBody3D.new()
	body.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _mats[mat]
	body.add_child(mesh)
	add_child(body)
	if blocks:
		_obstacles.append(Rect2(x0, z0, x1 - x0, z1 - z0))


## A sloped box whose top face runs from `a` to `b` along its center line.
func _ramp(a: Vector3, b: Vector3, width: float) -> void:
	var dir := (b - a).normalized()
	var side := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(side).normalized()
	var thickness := 1.0
	var size := Vector3(width, thickness, a.distance_to(b))
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis(side, up, dir), (a + b) * 0.5 - up * thickness * 0.5)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _mats["slide"]
	body.add_child(mesh)
	add_child(body)
	var lo := Vector2(minf(a.x, b.x), minf(a.z, b.z)) - Vector2(absf(side.x), absf(side.z)) * width * 0.5
	var hi := Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) + Vector2(absf(side.x), absf(side.z)) * width * 0.5
	_obstacles.append(Rect2(lo, hi - lo))


func _sign(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = 64
	label.pixel_size = 0.006
	label.outline_size = 14
	label.modulate = Color(1.0, 0.92, 0.75)
	label.outline_modulate = Color(0.08, 0.05, 0.16)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(label)


## The same sky, light and fog as the playground (tools/build_level.gd).
func _add_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://fx/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.96, 0.8, 0.7)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.15
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -128.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.25
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
