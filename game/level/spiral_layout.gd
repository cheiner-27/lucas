class_name SpiralLayout
extends RefCounted
## Stage 2's level: a square hallway that spirals down LAPS laps around a
## solid core, LAP_HEIGHT a lap, each lap the ceiling of the one below.
##
## Seen from above, the hallway runs clockwise: north side heading east, east
## side heading south, south side heading west, west side heading north,
## dropping SIDE_DROP along each side and flat at the corners. You start in
## the top north-west corner (a dead end) and leave through a gap in the north
## wall from the bottom north-west corner, out to the finish gate.
##
## Every side has a fin off the outer wall, an obstacle across the middle
## (barrier to vault, slot to slide under, blocks, pillars; the order shifts
## each lap) and a fin off the core, so no wall run lasts a whole side.

## Half the core's width, and where the outer wall's inside face is: the
## hallway is the 9 m between them.
const CORE := 11.0
const OUTER := 20.0
const WALL := 1.0
const LAPS := 4
const LAP_HEIGHT := 10.0
const SIDE_DROP := 2.5
const SLAB := 1.0
const TOP := LAPS * LAP_HEIGHT
const WALL_TOP := TOP + 10.0
## The middle of the hallway, from the center.
const MID := (CORE + OUTER) * 0.5
const HALL := OUTER - CORE
const SIDE_LENGTH := CORE * 2.0
## The obstacle across the middle of each side, in turn.
const MIDDLES: Array[String] = ["barrier", "slot", "blocks", "pillars"]
## How far the exit corridor runs north of the outer wall.
const EXIT_LENGTH := 14.0

var _level: Node3D


func build(level: Node3D) -> void:
	_level = level
	_level.add_box(-OUTER - 6.0, OUTER + 6.0, -3.0, 0.0, -OUTER - EXIT_LENGTH - 6.0, OUTER + 6.0, "ground")
	_build_walls()
	for lap in LAPS:
		for side in 4:
			_build_corner(lap, side)
			_build_side(lap, side)
	_build_exit()
	_level.add_sign("STAGE 2  RACE TO THE BOTTOM\nfour laps down: get out at the bottom", Vector3(-MID, TOP + 4.5, -MID + 2.0))


func walk_bounds() -> Rect2:
	return Rect2(-OUTER - 4.0, -OUTER - EXIT_LENGTH - 4.0, (OUTER + 4.0) * 2.0, OUTER * 2.0 + EXIT_LENGTH + 8.0)


## The top north-west corner, facing east down the first side.
func spawn() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-MID - 1.5, TOP + 0.05, -MID))


## Past the finish gate, out of the bottom.
func exit_area() -> AABB:
	return AABB(Vector3(-OUTER, -1.0, -OUTER - EXIT_LENGTH - 6.0), Vector3(HALL, 8.0, 6.0 + 3.0))


## The obstacle across the middle of side `side` of `lap`: the order shifts
## each lap.
static func middle(lap: int, side: int) -> String:
	return MIDDLES[(lap + side) % MIDDLES.size()]


## Floor height at corner `side` (0 north-west, then clockwise) of `lap`.
static func corner_y(lap: int, side: int) -> float:
	return TOP - lap * LAP_HEIGHT - side * SIDE_DROP


func _build_walls() -> void:
	var w := OUTER + WALL
	# The north wall has the exit gap at the bottom of its west end.
	_level.add_box(-CORE, w, 0.0, WALL_TOP, -w, -OUTER, "stone")
	_level.add_box(-w, -CORE, LAP_HEIGHT - SLAB, WALL_TOP, -w, -OUTER, "stone")
	_level.add_box(-w, w, 0.0, WALL_TOP, OUTER, w, "stone")
	_level.add_box(-w, -OUTER, 0.0, WALL_TOP, -OUTER, OUTER, "stone")
	_level.add_box(OUTER, w, 0.0, WALL_TOP, -OUTER, OUTER, "stone")
	_level.add_box(-CORE, CORE, 0.0, WALL_TOP, -CORE, CORE, "wallrun")
	# The start is a dead end: no dropping from it onto the end of the lap.
	_level.add_box(-OUTER, -CORE, TOP - SLAB, WALL_TOP, -CORE, -CORE + 1.0, "stone")


## The flat square at corner `side` of `lap`.
func _build_corner(lap: int, side: int) -> void:
	var y := corner_y(lap, side)
	var c := _corner_center(side)
	_level.add_box(c.x - HALL * 0.5, c.x + HALL * 0.5, y - SLAB, y, c.y - HALL * 0.5, c.y + HALL * 0.5, "ledge")


func _corner_center(side: int) -> Vector2:
	var sx := [-1.0, 1.0, 1.0, -1.0][side] as float
	var sz := [-1.0, -1.0, 1.0, 1.0][side] as float
	return Vector2(sx, sz) * MID


## The way along side `side`, and the way out toward the outer wall.
func _side_axes(side: int) -> Array[Vector3]:
	var along: Vector3 = [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD][side]
	var out: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][side]
	return [along, out]


## The middle of side `side` at its start (where it leaves its corner), at height 0.
func _side_start(side: int) -> Vector3:
	var axes := _side_axes(side)
	return axes[1] * MID - axes[0] * CORE


func _build_side(lap: int, side: int) -> void:
	var axes := _side_axes(side)
	var y0 := corner_y(lap, side)
	var a := _side_start(side) + Vector3.UP * y0
	var b := a + axes[0] * SIDE_LENGTH + Vector3.DOWN * SIDE_DROP
	_level.add_ramp(a, b, HALL, "slide")
	var k := lap * 4 + side
	_fin(a, axes, 0.22, 1.0, k)
	_middle(a, axes, middle(lap, side))
	_fin(a, axes, 0.78, -1.0, k)
	_level.add_light(a + axes[0] * SIDE_LENGTH * 0.5 + Vector3.UP * (6.5 - SIDE_DROP * 0.5), 14.0)


## Floor height and position on the side starting at `a`, `t` of the way along.
func _at(a: Vector3, axes: Array[Vector3], t: float, across := 0.0) -> Vector3:
	return a + axes[0] * SIDE_LENGTH * t + axes[1] * across + Vector3.DOWN * SIDE_DROP * t


## A wall standing out from the outer wall (wall > 0) or the core (< 0),
## floor to ceiling, 3.5 m into the hallway. Every other side swaps them.
func _fin(a: Vector3, axes: Array[Vector3], t: float, wall: float, k: int) -> void:
	var w := wall if k % 2 == 0 else -wall
	var depth := 3.5
	var base := _at(a, axes, t, w * (HALL * 0.5 - depth * 0.5))
	_hall_box(base, axes, 0.6, depth, -0.6, LAP_HEIGHT - SLAB - 0.4, "pillar")


func _middle(a: Vector3, axes: Array[Vector3], kind: String) -> void:
	var base := _at(a, axes, 0.5)
	match kind:
		"barrier": # vault it
			_hall_box(base, axes, 0.6, HALL, -0.6, 1.1, "trim")
		"slot": # slide under it
			_hall_box(base, axes, 0.8, HALL, 1.4, LAP_HEIGHT - SLAB - 0.2, "trim")
		"blocks": # hop them or weave through
			for across: float in [-2.6, 2.6]:
				_hall_box(_at(a, axes, 0.42, across), axes, 2.0, 2.0, -0.6, 2.0, "ledge")
			_hall_box(_at(a, axes, 0.58, 0.0), axes, 2.0, 2.0, -0.6, 2.0, "ledge")
		_: # pillars to weave through
			for across: float in [-3.0, 0.0, 3.0]:
				_hall_box(_at(a, axes, 0.5 + across * 0.02, across), axes, 1.2, 1.2, -0.6, LAP_HEIGHT - SLAB - 0.4, "pillar")


## A box at `base` (on the floor), `length` along the side and `width`
## across it, from y0 to y1 above the floor there.
func _hall_box(base: Vector3, axes: Array[Vector3], length: float, width: float, y0: float, y1: float, mat: String) -> void:
	var half := (axes[0] * length + axes[1] * width).abs() * 0.5
	_level.add_box(base.x - half.x, base.x + half.x, base.y + y0, base.y + y1, base.z - half.z, base.z + half.z, mat)


## Out through the gap in the north wall: a short walled corridor to the
## finish gate.
func _build_exit() -> void:
	var z0 := -OUTER - WALL
	var z1 := -OUTER - EXIT_LENGTH
	_level.add_box(-OUTER - WALL, -OUTER, 0.0, 6.0, z1, z0, "stone")
	_level.add_box(-CORE, -CORE + WALL, 0.0, 6.0, z1, z0, "stone")
	var gate_z := z1 + 3.0
	_level.add_box(-OUTER, -OUTER + 0.6, 0.0, 6.0, gate_z - 0.3, gate_z + 0.3, "trim", false)
	_level.add_box(-CORE - 0.6, -CORE, 0.0, 6.0, gate_z - 0.3, gate_z + 0.3, "trim", false)
	_level.add_box(-OUTER, -CORE, 5.4, 6.0, gate_z - 0.3, gate_z + 0.3, "trim", false)
	_level.add_light(Vector3(-MID, 4.5, -OUTER - 4.0), 12.0)
	_level.add_sign("FINISH", Vector3(-MID, 7.6, gate_z))
