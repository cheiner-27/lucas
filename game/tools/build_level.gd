extends SceneTree
## Generates res://level/playground.tscn: a surf map in the sky. A hub plaza
## with practice pieces, then four stages joined by warp gates, timed as one
## run with the rings as splits.
##
##   godot --headless --path game --script res://tools/build_level.gd
##
## Flat pieces are CSG boxes; surf ramps and angled walls are convex prisms
## (a StaticBody3D with a convex hull and a mesh). Re-running this script
## overwrites edits made in the editor.
##
## Course (rings in order; a gate marked "warp" sends you to the next stage):
##   0 START     the hub's north edge: drop off it onto the long ramp
##   1 STAGE 2   warp at the end of the long ramp (stage 1)
##   2 STAGE 3   warp at the end of the zigzag: four ramps, each turning
##   3 CANYON    wall run a straight canyon to the first platform
##   4 LEAN      walls leaning out, on a bend
##   5 STAGE 4   a funnel of overhanging walls; warp from the last platform
##   6 FINISH    slide the big drop, hit the kicker, fly the gap
## A portal on the finish island takes you back to the hub.
##
## Surf ramps are 60° (too steep to stand on, 50° is the limit): land on a
## face, hold the strafe key toward the ramp and steer with the mouse.

const OUT_SCENE := "res://level/playground.tscn"
const MAT_DIR := "res://level/materials/"
const KILL_HEIGHT := -40.0
const HUB_Y := 100.0
const SURF_ANGLE := 60.0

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

	_build_hub()
	_build_long_ramp()
	_build_zigzag()
	_build_walls()
	_build_drop()
	_build_scenery()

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


# --- Hub ------------------------------------------------------------------------

## The spawn plaza: practice pieces, and the drop-in to stage 1 off its north edge.
func _build_hub() -> void:
	var y := HUB_Y
	_island("Hub", -40.0, 40.0, 0.0, 70.0, y)
	_marker("Spawn", Vector3(0.0, y + 0.05, 58.0), Vector3.FORWARD, _root)
	_sign("SURF PLAYGROUND\nfly through the rings in order", Vector3(0.0, y + 4.2, 46.0), 52)
	_sign("STAGE 1  LONG RAMP\nrun off the edge and land on a ramp face.\nHold A or D toward the ramp, steer with the mouse", Vector3(0.0, y + 4.0, 12.0), 40)

	# A low surf ramp to learn on: jump at a face, hold the strafe key into it.
	_wedge("PracticeRamp", Vector3(-27.0, y + 5.5, 64.0), Vector3(-27.0, y + 3.5, 14.0), 8.0)
	_sign("PRACTICE RAMP\njump at a face, hold A or D into it", Vector3(-27.0, y + 9.2, 40.0), 36)

	# Angled walls to wall run, one leaning out and one leaning over you.
	_wall("PracticeWall1", Vector2(20.0, 64.0), Vector2(36.0, 40.0), y, y + 8.0, 1.0, 0.0)
	_wall("PracticeWall2", Vector2(36.0, 34.0), Vector2(22.0, 12.0), y, y + 8.0, 1.0, 14.0)
	_wall("PracticeWall3", Vector2(10.0, 30.0), Vector2(14.0, 8.0), y, y + 7.0, 1.0, -12.0)
	_sign("ANGLED WALLS\njump at a wall, hold W", Vector3(26.0, y + 9.5, 40.0), 36)

	# A kicker: run or slide up it and it throws you, more if you jump at the lip.
	_ramp("PracticeKicker", Vector3(14.0, y, 58.0), Vector3(14.0, y + 2.6, 52.0), 5.0, "slide")
	_sign("KICKER\nrun off the top", Vector3(14.0, y + 5.0, 54.0), 32)

	_ring("START", Vector3(0.0, y + 1.8, 4.0), Vector3.FORWARD, 3.5, Vector3(0.0, y + 0.05, 12.0), Vector3.FORWARD)


# --- Stage 1: one long ramp ----------------------------------------------------------

func _build_long_ramp() -> void:
	# It starts just past the hub edge (z = 0, y = 100): walk off onto either face.
	_wedge("LongRamp", Vector3(0.0, 98.0, -2.0), Vector3(0.0, 50.0, -240.0), 11.0)
	# The gate sits just past the end, wide enough for any line down a face.
	_ring("STAGE 2", Vector3(0.0, 39.0, -246.0), Vector3.FORWARD, 11.0,
		Vector3(300.0, 110.05, 12.0), Vector3.FORWARD, true)


# --- Stage 2: zigzag ---------------------------------------------------------------

## Four ramps, each lower than the last and turned a little: fly off the end
## of one and land on the next.
func _build_zigzag() -> void:
	_island("ZigzagStart", 285.0, 315.0, -16.0, 20.0, 110.0)
	_sign("STAGE 2  ZIGZAG\ndrop from ramp to ramp; each one turns", Vector3(300.0, 114.0, 2.0), 40)
	var p := Vector3(300.0, 102.0, -24.0)
	var heading := 0.0
	var dir := Vector3.FORWARD
	var end := p
	for i in 4:
		heading += [0.0, 14.0, -14.0, 10.0][i]
		dir = Vector3(-sin(deg_to_rad(heading)), 0.0, -cos(deg_to_rad(heading)))
		end = p + dir * 80.0 + Vector3.DOWN * 16.0
		_wedge("Zigzag%d" % (i + 1), p, end, 10.0)
		p = end + dir * 10.0 + Vector3.DOWN * 10.0
	_ring("STAGE 3", end + dir * 6.0 + Vector3.DOWN * 10.0, dir, 11.0,
		Vector3(-300.0, 60.05, 10.0), Vector3.FORWARD, true)


# --- Stage 3: wall-run canyons ------------------------------------------------------

## Three canyons over the void, each ending on a platform: straight, then
## leaning out on a bend, then a funnel of walls leaning over you.
func _build_walls() -> void:
	_island("WallsStart", -315.0, -285.0, -12.0, 20.0, 60.0)
	_sign("STAGE 3  WALLS\nwall run, then jump to the wall across", Vector3(-300.0, 64.0, 4.0), 40)
	# Straight, faces 6 m apart like the old canyon.
	_wall("Canyon1West", Vector2(-303.5, -14.0), Vector2(-303.5, -74.0), 30.0, 66.0, 1.0, 0.0)
	_wall("Canyon1East", Vector2(-296.5, -14.0), Vector2(-296.5, -74.0), 30.0, 66.0, 1.0, 0.0)
	_island("WallsPlatform1", -312.0, -288.0, -96.0, -78.0, 54.0)
	_ring("CANYON", Vector3(-300.0, 56.2, -80.0), Vector3.FORWARD, 5.0, Vector3(-300.0, 54.05, -92.0), _heading(30.0))

	# Bending 30° left, both walls leaning 12° out (wider at the top).
	var a := Vector2(-300.0, -97.0)
	_canyon("Canyon2", a, 30.0, 52.0, 6.5, 46.0, 62.0, 12.0)
	var b := a + _heading2(30.0) * 52.0
	var c2 := Vector3(b.x, 48.0, b.y) + _heading(30.0) * 12.0
	_island("WallsPlatform2", c2.x - 12.0, c2.x + 12.0, c2.z - 9.0, c2.z + 9.0, 48.0)
	_ring("LEAN", Vector3(b.x, 50.2, b.y) + _heading(30.0) * 3.0, _heading(30.0), 5.0,
		c2 + Vector3(0.0, 0.05, 0.0), _heading(-20.0))

	# Bending back 20° right, the walls leaning 10° over you and closing in.
	var d := Vector2(c2.x, c2.z) + _heading2(-20.0) * 9.5
	_funnel("Canyon3", d, -20.0, 56.0, 11.0, 42.0, 56.0)
	var e := d + _heading2(-20.0) * 56.0
	var c3 := Vector3(e.x, 42.0, e.y) + _heading(-20.0) * 12.0
	_island("WallsPlatform3", c3.x - 12.0, c3.x + 12.0, c3.z - 9.0, c3.z + 9.0, 42.0)
	_ring("STAGE 4", c3 + Vector3(0.0, 1.9, 0.0) + _heading(-20.0) * 4.0, _heading(-20.0), 3.0,
		Vector3(0.0, 130.05, -404.0), Vector3.FORWARD, true)


## Two parallel walls `width` apart along a line from `a`, heading `heading`
## degrees (left of north), leaning `lean` degrees outward.
func _canyon(id: String, a: Vector2, heading: float, length: float, width: float, y0: float, y1: float, lean: float) -> void:
	var dir := _heading2(heading)
	var side := Vector2(-dir.y, dir.x) # to the right of the direction of travel
	var half := width * 0.5 + 0.5
	var pivot := y1 - 6.0 # the faces are `width` apart at running height
	_wall(id + "Left", a - side * half, a - side * half + dir * length, y0, y1, 1.0, -lean, pivot)
	_wall(id + "Right", a + side * half, a + side * half + dir * length, y0, y1, 1.0, lean, pivot)


## Two walls closing from `wide` to `narrow` apart, leaning 10° in over you.
func _funnel(id: String, a: Vector2, heading: float, length: float, wide: float, y0: float, y1: float) -> void:
	var dir := _heading2(heading)
	var side := Vector2(-dir.y, dir.x)
	var narrow := 6.0
	var pivot := y1 - 6.0
	_wall(id + "Left", a - side * (wide * 0.5 + 0.5), a - side * (narrow * 0.5 + 0.5) + dir * length, y0, y1 + 4.0, 1.0, 10.0, pivot)
	_wall(id + "Right", a + side * (wide * 0.5 + 0.5), a + side * (narrow * 0.5 + 0.5) + dir * length, y0, y1 + 4.0, 1.0, -10.0, pivot)


# --- Stage 4: the drop ---------------------------------------------------------------

## A 40° slide (just shallow enough to stand on) into a kicker over a gap.
func _build_drop() -> void:
	var top := 130.0
	_island("DropStart", -16.0, 16.0, -420.0, -392.0, top)
	_sign("STAGE 4  THE DROP\nslide down (hold C), jump at the kicker", Vector3(0.0, top + 4.0, -408.0), 40)
	var run := 80.0
	var low := top - run * sin(deg_to_rad(40.0))
	var foot := -420.0 - run * cos(deg_to_rad(40.0))
	_ramp("DropRamp", Vector3(0.0, top, -420.0), Vector3(0.0, low, foot), 12.0, "slide")
	_ramp("DropRailWest", Vector3(-6.15, top + 0.6, -420.0), Vector3(-6.15, low + 0.6, foot), 0.3, "trim", 1.2)
	_ramp("DropRailEast", Vector3(6.15, top + 0.6, -420.0), Vector3(6.15, low + 0.6, foot), 0.3, "trim", 1.2)
	_island("DropRunout", -8.0, 8.0, foot - 18.0, foot, low)
	var lip := foot - 18.0 - 10.0 * cos(deg_to_rad(22.0))
	var lip_y := low + 10.0 * sin(deg_to_rad(22.0))
	_ramp("DropKicker", Vector3(0.0, low, foot - 18.0), Vector3(0.0, lip_y, lip), 8.0, "slide")
	var land := lip - 22.0
	var finish_y := low - 12.0
	_island("Finish", -22.0, 22.0, land - 50.0, land, finish_y)
	_ring("FINISH", Vector3(0.0, lip_y + 3.0, lip - 11.0), Vector3.FORWARD, 5.5,
		Vector3(0.0, finish_y + 0.05, land - 14.0), Vector3.FORWARD)
	_marker("Portal", Vector3(0.0, finish_y, land - 42.0), Vector3.FORWARD, _root)
	_sign("PORTAL\nback to the hub", Vector3(0.0, finish_y + 5.2, land - 42.0), 36)


# --- Scenery ---------------------------------------------------------------------

func _build_scenery() -> void:
	# A distant wizard tower to steer by, and some floating rocks.
	var far := _decor_node("Landmark", Vector3(160.0, 20.0, -380.0))
	_decor_mesh(far, _cylinder(16.0, 20.0, 18.0, 8), Vector3(0.0, 0.0, 0.0), "rock")
	_decor_mesh(far, _cylinder(9.0, 9.5, 90.0, 12), Vector3(0.0, 54.0, 0.0), "far_stone")
	_decor_mesh(far, _cylinder(0.0, 14.0, 30.0, 12), Vector3(0.0, 114.0, 0.0), "far_roof")
	_decor_mesh(far, _cylinder(11.5, 11.5, 2.5, 12), Vector3(0.0, 98.0, 0.0), "far_trim")
	var glow := _glow_material(Color(1.0, 0.75, 0.35), 3.0)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(1.5, 3.8, 0.8)
		w.mesh = wm
		w.material_override = glow
		w.position = Vector3(cos(a) * 9.3, 78.0 + float(i % 2) * 10.0, sin(a) * 9.3)
		w.rotation.y = -a + PI * 0.5
		_own(far, w, "Window%d" % i)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var spots: Array[Vector3] = [
		Vector3(-140, 70, 80), Vector3(120, 90, 120), Vector3(170, 40, -130), Vector3(-160, 30, -240),
		Vector3(-420, 50, -60), Vector3(420, 60, -150), Vector3(-80, 20, -520), Vector3(150, 100, -560),
		Vector3(-260, 90, 140), Vector3(260, 30, 120),
	]
	for i in spots.size():
		var rock := _decor_node("Rock%d" % i, spots[i])
		var size := rng.randf_range(14.0, 34.0)
		_decor_mesh(rock, _box_mesh(Vector3(size, size * 0.35, size * 0.8)), Vector3.ZERO, "ground_far")
		_decor_mesh(rock, _box_mesh(Vector3(size * 0.6, size * 0.4, size * 0.5)), Vector3(0.0, -size * 0.35, 0.0), "rock")
		_decor_mesh(rock, _box_mesh(Vector3(size * 0.3, size * 0.4, size * 0.25)), Vector3(0.0, -size * 0.7, 0.0), "rock")
		rock.rotation.y = rng.randf_range(0.0, TAU)

	# Glowing crystals floating along the stages.
	var crystal := _glow_material(Color(0.45, 0.85, 1.0), 2.2)
	var crystal_spots: Array[Vector3] = [
		Vector3(-24.0, 108.0, -6.0), Vector3(24.0, 90.0, -80.0), Vector3(-26.0, 70.0, -170.0),
		Vector3(330.0, 100.0, -60.0), Vector3(270.0, 70.0, -170.0), Vector3(-330.0, 64.0, -40.0),
		Vector3(-340.0, 58.0, -140.0), Vector3(24.0, 134.0, -430.0), Vector3(-26.0, 86.0, -520.0),
	]
	for i in crystal_spots.size():
		var c := MeshInstance3D.new()
		c.mesh = _crystal_mesh()
		c.material_override = crystal
		c.position = crystal_spots[i]
		c.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))
		c.scale = Vector3.ONE * 2.0
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_own(_decor, c, "Crystal%d" % i)

	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5000.0, 5000.0)
	sea.mesh = plane
	var sea_mat := ShaderMaterial.new()
	sea_mat.shader = load("res://fx/cloud_sea.gdshader")
	sea.material_override = sea_mat
	sea.position = Vector3(0.0, -90.0, -200.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_own(_decor, sea, "CloudSea")


# --- Builders -----------------------------------------------------------------

## Unit direction `heading` degrees left of north (-z), flat.
func _heading(heading: float) -> Vector3:
	return Vector3(-sin(deg_to_rad(heading)), 0.0, -cos(deg_to_rad(heading)))


## The same direction in the XZ plane.
func _heading2(heading: float) -> Vector2:
	return Vector2(-sin(deg_to_rad(heading)), -cos(deg_to_rad(heading)))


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


## A surf ramp: a ridge from `a` to `b` with a face falling SURF_ANGLE to each
## side, `half_width` out. `faces` 1 keeps only the left face (looking from a
## to b), 2 only the right; the other side is then a sheer wall.
func _wedge(id: String, a: Vector3, b: Vector3, half_width: float, faces := 3) -> void:
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var drop := Vector3.DOWN * half_width * tan(deg_to_rad(SURF_ANGLE))
	var l := -right * half_width if faces & 1 else Vector3.ZERO
	var r := right * half_width if faces & 2 else Vector3.ZERO
	var front := PackedVector3Array([a, a + r + drop, a + l + drop])
	var back := PackedVector3Array([b, b + r + drop, b + l + drop])
	_prism(id, front, back, "surf")


## A wall from p0 to p1 (XZ, its middle line) between heights y0 and y1,
## leaning `lean` degrees toward its right (seen from p0 to p1); the middle
## line is exact at height `pivot` (default y0) and slides sideways above and
## below it. Any lean up to 20° can still be wall run.
func _wall(id: String, p0: Vector2, p1: Vector2, y0: float, y1: float, thickness: float, lean: float, pivot := NAN) -> void:
	if is_nan(pivot):
		pivot = y0
	var a := Vector3(p0.x, 0.0, p0.y)
	var b := Vector3(p1.x, 0.0, p1.y)
	var dir := (b - a).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	var half := right * thickness * 0.5
	var t := tan(deg_to_rad(lean))
	var outline := func(p: Vector3) -> PackedVector3Array:
		var low := p + right * (y0 - pivot) * t + Vector3.UP * y0
		var high := p + right * (y1 - pivot) * t + Vector3.UP * y1
		return PackedVector3Array([low - half, low + half, high + half, high - half])
	_prism(id, outline.call(a), outline.call(b), "wallrun")


## A convex prism between two matching outlines (same count, same order):
## a cap at each end and a quad down each side. Collides as a convex hull.
func _prism(id: String, front: PackedVector3Array, back: PackedVector3Array, mat: String) -> void:
	var body := StaticBody3D.new()
	_own(_geometry, body, id)
	var points := front.duplicate()
	points.append_array(back)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var shape := CollisionShape3D.new()
	shape.shape = hull
	_own(body, shape, "Collision")
	var center := Vector3.ZERO
	for p in points:
		center += p / points.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back_cap := back.duplicate()
	back_cap.reverse()
	_face(st, front, center)
	_face(st, back_cap, center)
	var n := front.size()
	for i in n:
		var j := (i + 1) % n
		_face(st, PackedVector3Array([front[i], front[j], back[j], back[i]]), center)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = _mats[mat]
	_own(body, mesh, "Mesh")


## One flat face as a triangle fan, wound so it faces away from `center`, with
## UVs running 0..1 to its edges (the toon shader draws ink lines there).
func _face(st: SurfaceTool, poly: PackedVector3Array, center: Vector3) -> void:
	var normal := (poly[1] - poly[0]).cross(poly[2] - poly[0]).normalized()
	var mid := Vector3.ZERO
	for p in poly:
		mid += p / poly.size()
	if normal.dot(mid - center) < 0.0:
		poly.reverse()
		normal = -normal
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	if poly.size() == 3:
		uvs = [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)]
	# Godot draws clockwise triangles as front faces.
	for i in range(1, poly.size() - 1):
		for k: int in [0, i + 1, i]:
			st.set_normal(normal)
			st.set_uv(uvs[k])
			st.add_vertex(poly[k])


## A ring to fly through. `warp` rings send you on to `respawn` (the next
## stage) as you pass; every ring's `respawn` is where a fall takes you after it.
func _ring(label: String, pos: Vector3, through: Vector3, radius: float, respawn: Vector3, respawn_facing: Vector3, warp := false) -> void:
	var index := _course.get_child_count()
	var ring := Marker3D.new()
	ring.transform = Transform3D(Basis.looking_at(through, Vector3.UP), pos)
	ring.set_meta("radius", radius)
	ring.set_meta("label", label)
	if warp:
		ring.set_meta("warp", true)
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
	_toon("surf", toon, {"albedo": Color(0.86, 0.45, 0.7), "grid_major": 4.0, "grid_major_strength": 0.28,
		"grid_minor_strength": 0.1})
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
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.fog_height = -30.0
	env.fog_height_density = 0.035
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
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_blend_splits = true
	_own(_root, sun, "Sun")
