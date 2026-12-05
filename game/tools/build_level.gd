extends SceneTree
## Generates res://level/playground.tscn: floating islands with a movement
## time trial that uses every move in order.
##
##   godot --headless --path game --script res://tools/build_level.gd
##
## The level is plain CSG boxes, so it is easy to edit in the editor after
## generating. Re-running this script overwrites those edits.
##
## Course (rings in order):
##   0 START      spawn island, sprint north
##   1 SLIDE      slide under the gate, then down the ramp for speed
##   2 WALL RUN   run the blue wall across the pit
##   3 CANYON     chain wall runs left and right through the canyon
##   4 MANTLE     climb three ledges to the mesa
##   5 PILLARS    double jump between pillars
##   6 BLINK      the gap is too wide without a blink
##   7 TOWER      climb the tower
##   8 FINISH     slide down the big ramp and fly through the last ring
## A portal past the finish takes you back to the start.

const OUT_SCENE := "res://level/playground.tscn"
const MAT_DIR := "res://level/materials/"
const KILL_HEIGHT := -24.0
const VOID_BOTTOM := -30.0

var _root: Node3D
var _geometry: Node3D
var _decor: Node3D
var _signs: Node3D
var _course: Node3D
var _mats: Dictionary = {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	_root = Node3D.new()
	_root.name = "Playground"
	_root.set_script(load("res://level/playground.gd"))
	_root.set_meta("kill_height", KILL_HEIGHT)
	_make_materials()
	_add_environment()
	_geometry = _group("Geometry")
	_decor = _group("Decor")
	_signs = _group("Signs")
	_course = _group("Course")

	_build_spawn_island()
	_build_north_leg()
	_build_canyon()
	_build_south_leg()
	_build_east_leg()
	_build_scenery()
	_build_course()

	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err != OK:
		push_error("pack failed: %s" % err)
		quit(1)
		return
	err = ResourceSaver.save(packed, OUT_SCENE)
	print("saved %s (%s)" % [OUT_SCENE, error_string(err)])
	_root.free()
	quit(0 if err == OK else 1)


# --- Sections -----------------------------------------------------------------

func _build_spawn_island() -> void:
	_island("SpawnIsland", -20.0, 20.0, -20.0, 50.0, 0.0)
	_marker("Spawn", Vector3(0.0, 0.05, 14.0), Vector3.FORWARD, _root)

	# The slide gate: a slot 1.3 m tall that you can only slide or crawl through.
	_slab("GateFenceWest", -20.0, -7.0, 0.0, 6.5, -17.5, -16.5, "stone")
	_slab("GateFenceEast", 7.0, 20.0, 0.0, 6.5, -17.5, -16.5, "stone")
	_slab("GatePillarWest", -7.0, -4.0, 0.0, 7.0, -18.0, -16.0, "trim")
	_slab("GatePillarEast", 4.0, 7.0, 0.0, 7.0, -18.0, -16.0, "trim")
	_slab("GateLintel", -4.0, 4.0, 1.3, 6.5, -17.5, -16.5, "slide")

	# Practice corner on the east side, away from the course.
	_slab("PracticeVault", 9.0, 14.0, 0.0, 1.0, 30.0, 31.2, "ledge")
	_slab("PracticeVault2", 9.0, 14.0, 0.0, 1.0, 36.0, 37.2, "ledge")
	_slab("PracticeMantle", 8.0, 14.0, 0.0, 2.2, 18.0, 21.0, "ledge")
	_slab("PracticeMantleHigh", 8.0, 14.0, 0.0, 3.6, 8.0, 11.0, "ledge")
	_slab("PracticeWall", 19.0, 20.0, 0.0, 7.0, -12.0, 46.0, "wallrun")
	_slab("PracticeCurb1", -14.0, -6.0, 0.0, 0.3, 22.0, 26.0, "stone")
	_slab("PracticeCurb2", -14.0, -6.0, 0.0, 0.6, 26.0, 30.0, "stone")
	_slab("PracticeCurb3", -14.0, -6.0, 0.0, 0.9, 30.0, 34.0, "stone")
	_ramp("PracticeSlope", Vector3(-12.0, 3.0, 44.0), Vector3(-12.0, 0.0, 36.0), 6.0, "slide")
	_slab("PracticeSlopeTop", -15.0, -9.0, 0.0, 3.0, 44.0, 48.0, "stone")

	_sign("TIME TRIAL\nfly through the rings in order", Vector3(-7.5, 4.2, -1.0), 44)
	_sign("SLIDE\nsprint, then crouch (Ctrl / C)", Vector3(0.0, 3.7, -16.4), 44, Vector3.BACK, false)
	_sign("PRACTICE\nvault   mantle   wall run", Vector3(12.0, 4.6, 26.0), 36)


func _build_north_leg() -> void:
	# Slide ramp from the gate down to the run-up island.
	_ramp("SlideRamp", Vector3(0.0, 0.0, -20.0), Vector3(0.0, -7.0, -40.0), 10.0, "slide")
	_ramp("SlideRailWest", Vector3(-5.15, 0.6, -20.0), Vector3(-5.15, -6.4, -40.0), 0.3, "trim", 1.2)
	_ramp("SlideRailEast", Vector3(5.15, 0.6, -20.0), Vector3(5.15, -6.4, -40.0), 0.3, "trim", 1.2)
	_island("RunUp", -8.0, 8.0, -52.0, -40.0, -7.0)

	# The wall-run pit: 18 m of nothing with a runnable wall on the right.
	_slab("PitWall", 4.5, 5.5, VOID_BOTTOM, 1.0, -73.0, -49.0, "wallrun")
	_slab("PitWallCap", 4.3, 5.7, 1.0, 1.4, -73.2, -48.8, "trim")
	_sign("WALL RUN\njump at the blue wall and hold forward", Vector3(-6.5, -2.6, -47.0), 40)

	_island("Corner", -16.0, 8.0, -90.0, -70.0, -7.0)
	_sign("CHAIN WALL RUNS\njump from wall to wall", Vector3(-8.0, -3.2, -86.0), 40)


func _build_canyon() -> void:
	# Two blue walls 6 m apart over the void. Hop between them.
	_slab("CanyonNorth", -72.0, -16.0, VOID_BOTTOM, 2.0, -84.0, -83.0, "wallrun")
	_slab("CanyonSouth", -72.0, -16.0, VOID_BOTTOM, 2.0, -77.0, -76.0, "wallrun")
	_slab("CanyonNorthCap", -72.2, -15.8, 2.0, 2.4, -84.2, -82.8, "trim")
	_slab("CanyonSouthCap", -72.2, -15.8, 2.0, 2.4, -77.2, -75.8, "trim")


func _build_south_leg() -> void:
	# Lower than the canyon entrance so a slightly sinking chain still lands.
	_island("Ledges", -96.0, -72.0, -92.0, -64.0, -10.0)
	_sign("MANTLE\njump at a ledge and hold forward", Vector3(-84.0, -6.4, -72.0), 40)
	_slab("Ledge1", -92.0, -76.0, VOID_BOTTOM, -7.5, -64.0, -56.0, "ledge")
	_slab("Ledge2", -92.0, -76.0, VOID_BOTTOM, -5.0, -56.0, -48.0, "ledge")
	_slab("Mesa", -92.0, -76.0, VOID_BOTTOM, -2.5, -48.0, -36.0, "ledge")
	_sign("DOUBLE JUMP\njump again in the air", Vector3(-84.0, 1.4, -38.5), 40)

	_slab("Pillar1", -86.0, -82.0, VOID_BOTTOM, -2.5, -28.0, -24.0, "pillar")
	_slab("Pillar2", -86.0, -82.0, VOID_BOTTOM, -2.5, -14.0, -10.0, "pillar")
	_slab("Pillar3", -86.0, -82.0, VOID_BOTTOM, -2.5, 0.0, 4.0, "pillar")
	_sign("BLINK\nE or right mouse. Two charges", Vector3(-84.0, 1.6, 5.5), 40)


func _build_east_leg() -> void:
	_island("Tower", -98.0, -60.0, 22.0, 50.0, -4.0)
	_sign("CLIMB\nthen slide down the ramp", Vector3(-90.0, -0.6, 27.0), 40)
	_slab("Tower1", -90.0, -78.0, -4.0, -1.5, 30.0, 42.0, "ledge")
	_slab("Tower2", -78.0, -70.0, -4.0, 1.0, 30.0, 42.0, "ledge")
	_slab("Tower3", -70.0, -60.0, VOID_BOTTOM, 3.5, 30.0, 42.0, "ledge")

	_ramp("FinalRamp", Vector3(-60.0, 3.5, 36.0), Vector3(-40.0, -5.5, 36.0), 8.0, "slide")
	_ramp("FinalRailNorth", Vector3(-60.0, 4.1, 31.85), Vector3(-40.0, -4.9, 31.85), 0.3, "trim", 1.2)
	_ramp("FinalRailSouth", Vector3(-60.0, 4.1, 40.15), Vector3(-40.0, -4.9, 40.15), 0.3, "trim", 1.2)
	_island("Finish", -35.0, -22.0, 28.0, 44.0, -8.0)
	_marker("Portal", Vector3(-25.5, -8.0, 36.0), Vector3.RIGHT, _root)
	_sign("PORTAL\nback to the start", Vector3(-25.5, -3.2, 36.0), 36)


func _build_scenery() -> void:
	# A distant wizard tower to steer by, and some floating rocks.
	var far := _decor_node("Landmark", Vector3(95.0, -26.0, -120.0))
	_decor_mesh(far, _cylinder(13.0, 16.0, 14.0, 8), Vector3(0.0, 0.0, 0.0), "rock")
	_decor_mesh(far, _cylinder(7.0, 7.5, 70.0, 12), Vector3(0.0, 42.0, 0.0), "far_stone")
	_decor_mesh(far, _cylinder(0.0, 11.0, 24.0, 12), Vector3(0.0, 89.0, 0.0), "far_roof")
	_decor_mesh(far, _cylinder(9.0, 9.0, 2.0, 12), Vector3(0.0, 76.0, 0.0), "far_trim")
	var glow := _glow_material(Color(1.0, 0.75, 0.35), 3.0)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(1.2, 3.0, 0.6)
		w.mesh = wm
		w.material_override = glow
		w.position = Vector3(cos(a) * 7.3, 60.0 + float(i % 2) * 8.0, sin(a) * 7.3)
		w.rotation.y = -a + PI * 0.5
		_own(far, w, "Window%d" % i)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var spots: Array[Vector3] = [
		Vector3(-170, -12, -150), Vector3(-200, 8, 40), Vector3(40, -18, -230), Vector3(160, -4, 60),
		Vector3(-60, -22, 140), Vector3(80, 14, 170), Vector3(-140, 20, -260), Vector3(220, -30, -60),
	]
	for i in spots.size():
		var rock := _decor_node("Rock%d" % i, spots[i])
		var size := rng.randf_range(10.0, 26.0)
		_decor_mesh(rock, _box_mesh(Vector3(size, size * 0.35, size * 0.8)), Vector3.ZERO, "ground_far")
		_decor_mesh(rock, _box_mesh(Vector3(size * 0.6, size * 0.4, size * 0.5)), Vector3(0.0, -size * 0.35, 0.0), "rock")
		_decor_mesh(rock, _box_mesh(Vector3(size * 0.3, size * 0.4, size * 0.25)), Vector3(0.0, -size * 0.7, 0.0), "rock")
		rock.rotation.y = rng.randf_range(0.0, TAU)

	# Glowing crystals floating near the course.
	var crystal := _glow_material(Color(0.45, 0.85, 1.0), 2.2)
	var crystal_spots: Array[Vector3] = [
		Vector3(-24.0, 6.0, -10.0), Vector3(12.0, 2.0, -60.0), Vector3(-44.0, 9.0, -92.0),
		Vector3(-100.0, 4.0, -50.0), Vector3(-70.0, 3.0, 0.0), Vector3(-100.0, 7.0, 40.0),
		Vector3(-48.0, 9.0, 48.0), Vector3(26.0, 5.0, 20.0),
	]
	for i in crystal_spots.size():
		var c := MeshInstance3D.new()
		c.mesh = _crystal_mesh()
		c.material_override = crystal
		c.position = crystal_spots[i]
		c.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_own(_decor, c, "Crystal%d" % i)

	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3200.0, 3200.0)
	sea.mesh = plane
	var sea_mat := ShaderMaterial.new()
	sea_mat.shader = load("res://fx/cloud_sea.gdshader")
	sea.material_override = sea_mat
	sea.position = Vector3(-40.0, -78.0, -20.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_own(_decor, sea, "CloudSea")


func _build_course() -> void:
	var n := Vector3.FORWARD
	var s := Vector3.BACK
	var w := Vector3.LEFT
	var e := Vector3.RIGHT
	_ring("START", Vector3(0.0, 1.6, 2.0), n, 2.6, Vector3(0.0, 0.05, -6.0), n)
	_ring("SLIDE", Vector3(0.0, 1.2, -19.6), n, 1.15, Vector3(0.0, -6.95, -42.0), n)
	_ring("WALL RUN", Vector3(2.5, -4.6, -61.0), n, 2.0, Vector3(-2.0, -6.95, -80.0), w)
	_ring("CANYON", Vector3(-74.5, -7.2, -80.0), w, 2.6, Vector3(-84.0, -9.95, -76.0), s)
	_ring("MANTLE", Vector3(-84.0, -0.9, -42.0), s, 2.2, Vector3(-84.0, -2.45, -40.0), s)
	_ring("PILLARS", Vector3(-84.0, 0.2, -5.0), s, 2.2, Vector3(-84.0, -2.45, 1.0), s)
	_ring("BLINK", Vector3(-84.0, -0.4, 13.0), s, 2.6, Vector3(-84.0, -3.95, 26.0), s)
	_ring("TOWER", Vector3(-64.0, 5.2, 36.0), e, 2.2, Vector3(-66.0, 3.55, 36.0), e)
	_ring("FINISH", Vector3(-37.5, -5.2, 36.0), e, 2.8, Vector3(-30.0, -7.95, 36.0), e)


# --- Builders -----------------------------------------------------------------

## A floating island: a grass-topped slab with stepped rock underneath.
func _island(id: String, x0: float, x1: float, z0: float, z1: float, top: float) -> void:
	_slab(id, x0, x1, top - 3.0, top, z0, z1, "ground")
	var inset := 2.5
	var y := top - 3.0
	for depth: float in [4.0, 5.0, 4.0]:
		if x1 - x0 - inset * 2.0 < 3.0 or z1 - z0 - inset * 2.0 < 3.0:
			break
		_slab(id + "Under", x0 + inset, x1 - inset, y - depth, y, z0 + inset, z1 - inset, "rock", false)
		y -= depth
		inset += 3.0


## Axis-aligned CSG box from its min and max corners.
func _slab(id: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String, collide := true) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = Vector3(x1 - x0, y1 - y0, z1 - z0)
	b.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	b.material = _mats[mat]
	b.use_collision = collide
	_own(_geometry, b, id)
	return b


## A sloped box whose top face runs from a to b (both on its center line).
func _ramp(id: String, a: Vector3, b: Vector3, width: float, mat: String, thickness := 1.0) -> CSGBox3D:
	var dir := (b - a).normalized()
	var side := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(side).normalized()
	var box := CSGBox3D.new()
	box.size = Vector3(width, thickness, a.distance_to(b))
	box.transform = Transform3D(Basis(side, up, dir), (a + b) * 0.5 - up * thickness * 0.5)
	box.material = _mats[mat]
	box.use_collision = true
	_own(_geometry, box, id)
	return box


func _ring(label: String, pos: Vector3, through: Vector3, radius: float, respawn: Vector3, respawn_facing: Vector3) -> void:
	var index := _course.get_child_count()
	var ring := Marker3D.new()
	ring.transform = Transform3D(Basis.looking_at(through, Vector3.UP), pos)
	ring.set_meta("radius", radius)
	ring.set_meta("label", label)
	_own(_course, ring, "Ring%d" % index)
	var spawn_xf := Transform3D(Basis.looking_at(respawn_facing, Vector3.UP), respawn)
	var r := Marker3D.new()
	r.transform = ring.transform.affine_inverse() * spawn_xf
	_own(ring, r, "Respawn")


func _marker(id: String, pos: Vector3, facing: Vector3, parent: Node) -> void:
	var m := Marker3D.new()
	m.transform = Transform3D(Basis.looking_at(facing, Vector3.UP), pos)
	_own(parent, m, id)


func _sign(text: String, pos: Vector3, size: int, facing := Vector3.ZERO, billboard := true) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.pixel_size = 0.0085
	l.modulate = Color(1.0, 0.98, 0.92)
	l.outline_modulate = Color(0.13, 0.1, 0.22)
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	if facing != Vector3.ZERO:
		l.basis = Basis.looking_at(-facing, Vector3.UP)
	_own(_signs, l, "Sign")


func _decor_node(id: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	_own(_decor, n, id)
	return n


func _decor_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: String) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mats[mat]
	m.position = pos
	_own(parent, m, "Mesh")


func _cylinder(top: float, bottom: float, height: float, sides: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _crystal_mesh() -> ArrayMesh:
	# An elongated octahedron with flat faces.
	var top := Vector3(0.0, 1.6, 0.0)
	var bottom := Vector3(0.0, -1.0, 0.0)
	var ring: Array[Vector3] = [Vector3(0.6, 0.0, 0.0), Vector3(0.0, 0.0, 0.6), Vector3(-0.6, 0.0, 0.0), Vector3(0.0, 0.0, -0.6)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := ring[i]
		var b := ring[(i + 1) % 4]
		for tri: Array in [[top, a, b], [bottom, b, a]]:
			var n := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
			for v: Vector3 in tri:
				st.set_normal(-n)
				st.add_vertex(v)
	return st.commit()


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _group(id: String) -> Node3D:
	var n := Node3D.new()
	_own(_root, n, id)
	return n


## Adds a node with a readable name, unique among its siblings, and makes
## the scene own it.
func _own(parent: Node, node: Node, id: String) -> void:
	var unique := id
	var n := 2
	while parent.has_node(NodePath(unique)):
		unique = "%s%d" % [id, n]
		n += 1
	node.name = unique
	parent.add_child(node)
	node.owner = _root


# --- Look ---------------------------------------------------------------------

func _make_materials() -> void:
	var toon: Shader = load("res://fx/world_toon.gdshader")
	_toon("ground", toon, {"albedo": Color(0.82, 0.7, 0.56), "top_albedo": Color(0.55, 0.76, 0.44), "top_blend": 1.0})
	_toon("ground_far", toon, {"albedo": Color(0.82, 0.7, 0.56), "top_albedo": Color(0.55, 0.76, 0.44), "top_blend": 1.0,
		"grid_minor_strength": 0.0, "grid_major_strength": 0.0, "ink_width": 0.0})
	_toon("rock", toon, {"albedo": Color(0.5, 0.45, 0.62), "grid_minor_strength": 0.0, "grid_major_strength": 0.05})
	_toon("stone", toon, {"albedo": Color(0.78, 0.75, 0.84)})
	_toon("trim", toon, {"albedo": Color(0.34, 0.29, 0.46), "grid_minor_strength": 0.0})
	_toon("wallrun", toon, {"albedo": Color(0.36, 0.45, 0.8), "rune_strength": 2.6, "rune_color": Color(0.4, 0.95, 1.0),
		"grid_minor_strength": 0.05})
	_toon("ledge", toon, {"albedo": Color(0.9, 0.56, 0.42), "top_albedo": Color(0.99, 0.82, 0.6), "top_blend": 1.0})
	_toon("pillar", toon, {"albedo": Color(0.36, 0.66, 0.64), "top_albedo": Color(0.7, 0.92, 0.82), "top_blend": 1.0})
	_toon("slide", toon, {"albedo": Color(0.98, 0.76, 0.34), "grid_major": 2.0, "grid_major_strength": 0.22})
	_toon("far_stone", toon, {"albedo": Color(0.86, 0.82, 0.9), "grid_minor_strength": 0.0, "grid_major_strength": 0.0, "ink_width": 0.0})
	_toon("far_roof", toon, {"albedo": Color(0.4, 0.32, 0.66), "grid_minor_strength": 0.0, "grid_major_strength": 0.0, "ink_width": 0.0})
	_toon("far_trim", toon, {"albedo": Color(0.98, 0.78, 0.4), "grid_minor_strength": 0.0, "grid_major_strength": 0.0, "ink_width": 0.0})


func _toon(id: String, shader: Shader, params: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = shader
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	var path := MAT_DIR + id + ".tres"
	var err := ResourceSaver.save(m, path, ResourceSaver.FLAG_CHANGE_PATH)
	if err != OK:
		push_error("could not save %s" % path)
	_mats[id] = m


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
	env.fog_height = -14.0
	env.fog_height_density = 0.045
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04

	var world := WorldEnvironment.new()
	world.environment = env
	_own(_root, world, "WorldEnvironment")

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -128.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_blend_splits = true
	_own(_root, sun, "Sun")
