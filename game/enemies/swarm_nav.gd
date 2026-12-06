class_name SwarmNav
extends RefCounted
@warning_ignore_start("integer_division")
## Where the swarm can go, in 3D, and which way to head from anywhere to reach
## its goal. Built once per level from the level's solid boxes, at any angle.
##
## Fine grid (FINE m columns): each column keeps its floors, bottom to top: the
## tops of solids with at least HEADROOM of room above them, each with its
## ceiling. Enemies move on it. A floor up to STEP above you is a walk, a
## higher one is a wall to jump (jump_height) or climb (climb_height), and a
## lower one is a ledge to drop off.
##
## Coarse graph: in each coarse column (2 m in the arena) the floors you can
## walk between make one node, so a column can hold several: the ground and a
## deck top beside it, or the laps of a spiral stacked over each other. Edges
## join the nodes you can walk, drop, jump or climb between, costed in the
## time that takes.
##
## Flow field: the quickest time from every node to the goal's node, worked
## out a slice per tick with a bucket queue (all edge costs are small whole
## numbers). Each node then points down the slope of those times, or straight
## at the wall when the quickest way on is up it.

## Fine grid cell (m).
const FINE := 0.5
## Most floors one fine column keeps.
const LAYERS := 6
## Most solid spans one fine column takes while building.
const SPANS := 8
## A floor needs this much room above it.
const HEADROOM := 1.3
## The room a body needs to move along a floor.
const BODY := 1.2
## The highest step that is still a walk, up or down.
const STEP := 0.6
## A cell with no floors at all: open air.
const VOID := -2
const NONE := 1.0e9
## Edge costs are in 1/TIME_UNIT seconds, so they stay small whole numbers.
const TIME_UNIT := 20.0
## Costs must stay below this (the bucket queue wraps around).
const BUCKETS := 256
## Walking speed the costs assume (m/s).
const REF_SPEED := 5.5
const JUMP_COST := 6
const DROP_COST := 2
## Nodes searched (or twice as many aimed) per tick while building a field.
const FLOW_BUDGET := 450
## A new field starts at most this often (s).
const FLOW_INTERVAL := 0.3
## Fine neighbors looked at for edges: east, south, and the two diagonals
## below; the other four come from the cells on those sides.
const DX: Array[int] = [1, 0, 1, -1]
const DZ: Array[int] = [0, 1, 1, 1]
## The four sides of a fine cell: east, west, south, north.
const SIDE_X: Array[int] = [1, -1, 0, 0]
const SIDE_Z: Array[int] = [0, 0, 1, -1]

var jump_height := 2.2
var climb_height := 20.0
var climb_speed := 3.5

var origin := Vector2.ZERO
var cols := 0
var rows := 0
## Per fine cell: how many floors. Per floor (cell * LAYERS + k): its height,
## its ceiling and its node.
var floor_count := PackedByteArray()
var floor_y := PackedFloat32Array()
var ceil_y := PackedFloat32Array()
var floor_node := PackedInt32Array()
## Lower than anything solid: whatever falls past it is gone.
var kill_y := -50.0

var coarse := 2.0
var ratio := 4
var node_count := 0
## Node centers.
var node_x := PackedFloat32Array()
var node_y := PackedFloat32Array()
var node_z := PackedFloat32Array()
## Edges out of each node (out_start[n] .. out_start[n + 1]) and into it.
var out_start := PackedInt32Array()
var out_to := PackedInt32Array()
var out_cost := PackedInt32Array()
var out_up := PackedByteArray()
## Each edge's direction on the ground (unit, or zero between stacked nodes).
var out_dir := PackedVector2Array()
var in_start := PackedInt32Array()
var in_from := PackedInt32Array()
var in_cost := PackedInt32Array()

## Per node: the time to the goal (-1 if it can't be reached), the way to go,
## and 1 where that way is up a wall.
var dist := PackedInt32Array()
var flow := PackedVector2Array()
var flow_up := PackedByteArray()
var has_field := false
var goal_node := -1

var _spans := PackedFloat32Array()
## Floors waiting to be flooded into the node being built.
var _stack := PackedInt32Array()
var _stack_size := 0
## Per coarse column: 1 if it holds more than one node.
var _split := PackedByteArray()
var _span_count := PackedByteArray()
var _work := PackedInt32Array()
var _next_flow := PackedVector2Array()
var _next_up := PackedByteArray()
var _bucket_head := PackedInt32Array()
var _bucket_tail := PackedInt32Array()
var _entry_node := PackedInt32Array()
var _entry_next := PackedInt32Array()
var _entries := 0
var _live := 0
var _at := 0
## 0 idle, 1 searching, 2 aiming.
var _phase := 0
var _aim_next := 0
var _wait := 0.0


## Build everything for the area `walk` (XZ, m) from solid boxes: each a
## transform (its center and turn) and half its size. Columns are covered by
## a box if their center is, after its sideways faces are moved out by
## `radius` so bodies keep clear of them. `coarse_cell` is the node size.
func build(walk: Rect2, xforms: Array[Transform3D], halves: PackedVector3Array, coarse_cell: float, radius: float) -> void:
	coarse = coarse_cell
	ratio = maxi(1, roundi(coarse / FINE))
	cols = ceili(walk.size.x / coarse) * ratio
	rows = ceili(walk.size.y / coarse) * ratio
	origin = walk.position
	_spans.resize(cols * rows * SPANS * 2)
	_span_count.resize(cols * rows)
	_span_count.fill(0)
	var bottom := NONE
	for s in xforms.size():
		bottom = minf(bottom, _raster(xforms[s], halves[s], radius))
	kill_y = (bottom if bottom < NONE else 0.0) - 20.0
	_make_floors()
	_spans = PackedFloat32Array()
	_span_count = PackedByteArray()
	_make_nodes()
	_make_edges()
	reset_field()


# --- Queries ------------------------------------------------------------------

## The fine cell at (x, z), or -1 outside the grid.
func cell_of(x: float, z: float) -> int:
	var cx := floori((x - origin.x) / FINE)
	var cz := floori((z - origin.y) / FINE)
	if cx < 0 or cz < 0 or cx >= cols or cz >= rows:
		return -1
	return cz * cols + cx


## The floor in `cell` that something at height y stands on or falls to: the
## highest one no more than `up` above y. -1 if none.
func support(cell: int, y: float, up := 0.05) -> int:
	if cell < 0:
		return -1
	var base := cell * LAYERS
	var found := -1
	for k in floor_count[cell]:
		if floor_y[base + k] > y + up:
			break
		found = base + k
	return found


## The floor something at height y can move onto in `cell` (a step up of
## STEP at most, with room for its body), -1 if a wall is in the way, or VOID
## where there is no floor at all.
func enter(cell: int, y: float) -> int:
	if cell < 0:
		return -1
	if floor_count[cell] == 0:
		return VOID
	var f := support(cell, y, STEP)
	if f < 0 or ceil_y[f] < maxf(y, floor_y[f]) + BODY:
		return -1
	return f


## The lowest floor in `cell` more than STEP above y: the top of the wall in
## the way. -1 if none.
func ledge(cell: int, y: float) -> int:
	if cell < 0:
		return -1
	var base := cell * LAYERS
	for k in floor_count[cell]:
		if floor_y[base + k] > y + STEP:
			return base + k
	return -1


## The node of the floor under p (allowing `up` above it), or -1.
func node_at(p: Vector3, up := 0.3) -> int:
	var f := support(cell_of(p.x, p.z), p.y, up)
	return floor_node[f] if f >= 0 else -1


## The floor at (x, z) closest in height to y that can reach the goal (any
## floor before the first field is ready), or -1.
func floor_near(x: float, z: float, y: float) -> int:
	var cell := cell_of(x, z)
	if cell < 0:
		return -1
	var found := -1
	var best := NONE
	for k in floor_count[cell]:
		var f := cell * LAYERS + k
		var d := absf(floor_y[f] - y)
		if d < best and (not has_field or dist[floor_node[f]] >= 0):
			found = f
			best = d
	return found


# --- Fine grid ------------------------------------------------------------------

## Add one box's span to every column whose center it covers. Returns its
## lowest point.
func _raster(xf: Transform3D, half: Vector3, radius: float) -> float:
	var b := xf.basis.orthonormalized()
	var g := half * xf.basis.get_scale()
	var axes: Array[Vector3] = [b.x, b.y, b.z]
	for a in 3:
		# Grow the sides, not the top: a ramp's surface stays where it is.
		if absf(axes[a].y) < 0.7:
			g[a] += radius * Vector2(axes[a].x, axes[a].z).length()
	var box := Transform3D(b, xf.origin) * AABB(-g, g * 2.0)
	var x0 := maxi(ceili((box.position.x - origin.x) / FINE - 0.5), 0)
	var x1 := mini(floori((box.end.x - origin.x) / FINE - 0.5), cols - 1)
	var z0 := maxi(ceili((box.position.z - origin.y) / FINE - 0.5), 0)
	var z1 := mini(floori((box.end.z - origin.y) / FINE - 0.5), rows - 1)
	# The world's up, in the box's own axes.
	var up := Vector3(b.x.y, b.y.y, b.z.y)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var rel := Vector3(origin.x + (cx + 0.5) * FINE, 0.0, origin.y + (cz + 0.5) * FINE) - xf.origin
			var span := _column_span(Vector3(b.x.dot(rel), b.y.dot(rel), b.z.dot(rel)), up, g)
			if span.x < span.y:
				_add_span(cz * cols + cx, span.x, span.y)
	return box.position.y


## Where the vertical line through local point `l0` (at world height 0) is
## inside a box of half size `g`, as (bottom, top); bottom > top if nowhere.
## `up` is the world's up in box axes.
func _column_span(l0: Vector3, up: Vector3, g: Vector3) -> Vector2:
	var lo := -NONE
	var hi := NONE
	for a in 3:
		if absf(up[a]) < 0.000001:
			if absf(l0[a]) > g[a]:
				return Vector2(1.0, 0.0)
			continue
		var t0 := (-g[a] - l0[a]) / up[a]
		var t1 := (g[a] - l0[a]) / up[a]
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
	return Vector2(lo, hi)


func _add_span(cell: int, y0: float, y1: float) -> void:
	var n := _span_count[cell]
	var o := (cell * SPANS + mini(n, SPANS - 1)) * 2
	if n >= SPANS: # full (never in practice): widen the last one
		_spans[o] = minf(_spans[o], y0)
		_spans[o + 1] = maxf(_spans[o + 1], y1)
		return
	_spans[o] = y0
	_spans[o + 1] = y1
	_span_count[cell] = n + 1


func _make_floors() -> void:
	var cells := cols * rows
	floor_count.resize(cells)
	floor_count.fill(0)
	floor_y.resize(cells * LAYERS)
	ceil_y.resize(cells * LAYERS)
	for c in cells:
		if _span_count[c] > 0:
			_cell_floors(c)


## A column's floors: the top of each run of solid with HEADROOM above it.
func _cell_floors(c: int) -> void:
	var runs := _merged_spans(c)
	var n := 0
	for j in runs.size():
		var top := runs[j].y
		var ceiling := runs[j + 1].x if j + 1 < runs.size() else NONE
		if ceiling - top >= HEADROOM and n < LAYERS:
			floor_y[c * LAYERS + n] = top
			ceil_y[c * LAYERS + n] = ceiling
			n += 1
	floor_count[c] = n


## A column's solid spans, bottom up, with touching ones joined.
func _merged_spans(c: int) -> PackedVector2Array:
	var spans := PackedVector2Array()
	for k in _span_count[c]:
		var o := (c * SPANS + k) * 2
		spans.append(Vector2(_spans[o], _spans[o + 1]))
	spans.sort()
	var runs := PackedVector2Array([spans[0]])
	for k in range(1, spans.size()):
		var last := runs[runs.size() - 1]
		if spans[k].x <= last.y + 0.05:
			runs[runs.size() - 1] = Vector2(last.x, maxf(last.y, spans[k].y))
		else:
			runs.append(spans[k])
	return runs


# --- Nodes and edges ------------------------------------------------------------

## True if a body can walk between floors fa and fb (side by side).
func _walkable(fa: int, fb: int) -> bool:
	var ya := floor_y[fa]
	var yb := floor_y[fb]
	return absf(yb - ya) <= STEP and minf(ceil_y[fa], ceil_y[fb]) >= maxf(ya, yb) + BODY


func _make_nodes() -> void:
	floor_node.resize(cols * rows * LAYERS)
	floor_node.fill(-1)
	node_count = 0
	node_x.clear()
	node_y.clear()
	node_z.clear()
	_split.resize((rows / ratio) * (cols / ratio))
	for cz in rows / ratio:
		for cx in cols / ratio:
			var first := node_count
			_column_nodes(cx * ratio, cz * ratio)
			_split[cz * (cols / ratio) + cx] = 1 if node_count - first > 1 else 0


## Split the floors of the coarse column whose first fine cell is (x0, z0)
## into nodes: the groups you can walk between without leaving it.
func _column_nodes(x0: int, z0: int) -> void:
	for fz in range(z0, z0 + ratio):
		for fx in range(x0, x0 + ratio):
			var c := fz * cols + fx
			for k in floor_count[c]:
				if floor_node[c * LAYERS + k] < 0:
					_fill_node(c * LAYERS + k, x0, z0)


## Flood a new node out from floor `start`, within its coarse column.
func _fill_node(start: int, x0: int, z0: int) -> void:
	var id := node_count
	node_count += 1
	floor_node[start] = id
	_stack.resize(ratio * ratio * LAYERS)
	_stack[0] = start
	_stack_size = 1
	var sum := Vector3.ZERO
	var n := 0
	while _stack_size > 0:
		_stack_size -= 1
		var f := _stack[_stack_size]
		var c := f / LAYERS
		sum += Vector3(origin.x + (c % cols + 0.5) * FINE, floor_y[f], origin.y + (c / cols + 0.5) * FINE)
		n += 1
		_claim_around(f, c, x0, z0, id)
	node_x.append(sum.x / n)
	node_y.append(sum.y / n)
	node_z.append(sum.z / n)


## Give node `id` the unclaimed floors beside floor f (in cell c) that you
## can walk to without leaving the coarse column at (x0, z0), and stack
## them to flood on from.
func _claim_around(f: int, c: int, x0: int, z0: int, id: int) -> void:
	var cx := c % cols
	var cz := c / cols
	for d in 4:
		var x := cx + SIDE_X[d]
		var z := cz + SIDE_Z[d]
		if x < x0 or z < z0 or x >= x0 + ratio or z >= z0 + ratio:
			continue
		var nc := z * cols + x
		for k in floor_count[nc]:
			var g := nc * LAYERS + k
			if floor_node[g] < 0 and _walkable(f, g):
				floor_node[g] = id
				_stack[_stack_size] = g
				_stack_size += 1


func _make_edges() -> void:
	# Cheapest way between each pair of nodes: key a * node_count + b, value
	# extra cost * 2 + 1 if it is up a wall.
	var best := {}
	var ccols := cols / ratio
	for c in cols * rows:
		# Inside a coarse column of one node there is nothing to join.
		var x := c % cols
		var z := c / cols
		var inside := x % ratio != ratio - 1 and z % ratio != ratio - 1 and not _split[(z / ratio) * ccols + x / ratio]
		if floor_count[c] > 0 and not inside:
			_cell_edges(c, best)
	_pack_edges(best)


## Offer the moves between the floors of cell c and those of the cells east
## and south of it, and at the south corners of its coarse column, the cells
## diagonally past them. Most neighbors are one floor on the same node:
## nothing to offer.
func _cell_edges(c: int, best: Dictionary) -> void:
	var cx := c % cols
	var cz := c / cols
	var last_row := cz % ratio == ratio - 1
	for d in 4:
		var nx := cx + DX[d]
		var nz := cz + DZ[d]
		if nx < 0 or nx >= cols or nz >= rows:
			continue
		# Diagonals only matter where they cross into a diagonal column.
		if d >= 2 and not (last_row and cx % ratio == (ratio - 1 if d == 2 else 0)):
			continue
		var nc := nz * cols + nx
		var count := floor_count[nc]
		if count == 0 or (count == 1 and floor_count[c] == 1 and floor_node[c * LAYERS] == floor_node[nc * LAYERS]):
			continue
		_pair_edges(c, nc, cz * cols + nx, nz * cols + cx, d >= 2, best)


## The moves between every floor of cell c and every floor of its neighbor
## nc. A diagonal step also needs floor at about that height in both cells
## it squeezes past (side_a, side_b): no cutting corners.
func _pair_edges(c: int, nc: int, side_a: int, side_b: int, diagonal: bool, best: Dictionary) -> void:
	for k in floor_count[c]:
		var f := c * LAYERS + k
		if diagonal and not (_floor_close(side_a, floor_y[f]) and _floor_close(side_b, floor_y[f])):
			continue
		for kb in floor_count[nc]:
			var g := nc * LAYERS + kb
			# Any move between them needs the space between them open.
			if floor_node[f] != floor_node[g] and minf(ceil_y[f], ceil_y[g]) >= maxf(floor_y[f], floor_y[g]) + BODY:
				_link(f, g, diagonal, best)


## True if cell c has a floor within STEP of height y.
func _floor_close(c: int, y: float) -> bool:
	for k in floor_count[c]:
		if absf(floor_y[c * LAYERS + k] - y) <= STEP:
			return true
	return false


## Offer the moves both ways between floors fa and fb (on different nodes).
func _link(fa: int, fb: int, diagonal: bool, best: Dictionary) -> void:
	var a := floor_node[fa]
	var b := floor_node[fb]
	var there := _move_kind(fa, fb, diagonal)
	# A walk is the same both ways round.
	var back := there if there == 0 else _move_kind(fb, fa, diagonal)
	var key := a * node_count + b
	if there >= 0 and there < int(best.get(key, 1 << 30)):
		best[key] = there
	key = b * node_count + a
	if back >= 0 and back < int(best.get(key, 1 << 30)):
		best[key] = back


## How a body gets from floor fa to the floor fb next to it, as extra cost * 2
## plus 1 if it goes up a wall, or -1 if it can't. Walls are only jumped or
## climbed straight on, and drops only straight off.
func _move_kind(fa: int, fb: int, diagonal: bool) -> int:
	var ya := floor_y[fa]
	var yb := floor_y[fb]
	var dy := yb - ya
	if dy > STEP:
		if diagonal or dy > climb_height or ceil_y[fa] < yb + BODY:
			return -1
		var cost := JUMP_COST if dy <= jump_height else ceili(dy / climb_speed * TIME_UNIT)
		return cost * 2 + 1
	if dy < -STEP:
		return -1 if diagonal or ceil_y[fb] < ya + BODY else DROP_COST * 2
	return 0 if _walkable(fa, fb) else -1


## Lay the edges out by node, both ways round, with their full costs.
func _pack_edges(best: Dictionary) -> void:
	var n := node_count
	out_start = _starts(best, true)
	in_start = _starts(best, false)
	var edges := best.size()
	out_to.resize(edges)
	out_cost.resize(edges)
	out_up.resize(edges)
	out_dir.resize(edges)
	in_from.resize(edges)
	in_cost.resize(edges)
	var next_out := out_start.duplicate()
	var next_in := in_start.duplicate()
	for key: int in best:
		var a := key / n
		var b := key % n
		var kind: int = best[key]
		var reach := Vector2(node_x[b] - node_x[a], node_z[b] - node_z[a])
		var cost := clampi(roundi(reach.length() / REF_SPEED * TIME_UNIT) + (kind >> 1), 1, BUCKETS - 1)
		var e := next_out[a]
		next_out[a] = e + 1
		out_to[e] = b
		out_cost[e] = cost
		out_up[e] = kind & 1
		out_dir[e] = reach.normalized()
		var r := next_in[b]
		next_in[b] = r + 1
		in_from[r] = a
		in_cost[r] = cost


## Where each node's edges start, out of it or into it.
func _starts(best: Dictionary, outgoing: bool) -> PackedInt32Array:
	var n := node_count
	var starts := PackedInt32Array()
	starts.resize(n + 1)
	starts.fill(0)
	for key: int in best:
		var node := key / n if outgoing else key % n
		starts[node + 1] += 1
	for i in n:
		starts[i + 1] += starts[i]
	return starts


# --- Flow field -----------------------------------------------------------------

## Forget the flow field: the next step starts a new one.
func reset_field() -> void:
	dist.resize(node_count)
	dist.fill(-1)
	_work.resize(node_count)
	flow.resize(node_count)
	flow.fill(Vector2.ZERO)
	_next_flow.resize(node_count)
	flow_up.resize(node_count)
	flow_up.fill(0)
	_next_up.resize(node_count)
	_bucket_head.resize(BUCKETS)
	_bucket_tail.resize(BUCKETS)
	_entry_node.resize(node_count * 4 + 64)
	_entry_next.resize(node_count * 4 + 64)
	has_field = false
	goal_node = -1
	_phase = 0
	_wait = 0.0


## True while a new flow field is being worked out.
func busy() -> bool:
	return _phase != 0


## Work on the flow field for one tick: start a new one when the goal is on a
## new node, then search and aim within budget. True when a field was
## finished this tick.
func step(delta: float, goal: Vector3) -> bool:
	_wait = maxf(_wait - delta, 0.0)
	if _phase == 0 and not _start(goal):
		return false
	var budget := FLOW_BUDGET
	if _phase == 1:
		budget = _search(budget)
	if _phase == 2:
		return _aim(budget)
	return false


func _start(goal: Vector3) -> bool:
	var g := node_at(goal)
	if g < 0 or _wait > 0.0 or (g == goal_node and has_field):
		return false
	goal_node = g
	_wait = FLOW_INTERVAL
	_work.fill(-1)
	_work[g] = 0
	_bucket_head.fill(-1)
	_bucket_tail.fill(-1)
	_entries = 0
	_live = 0
	_at = 0
	_push(g, 0)
	_phase = 1
	return true


## Phase 1: settle nodes nearest first (Dijkstra with a bucket queue: one
## bucket per time step, reused round the ring). Returns the budget left.
func _search(budget: int) -> int:
	while budget > 0 and _live > 0:
		budget -= 1
		var n := _pop()
		if n < 0:
			continue
		var d := _work[n]
		for e in range(in_start[n], in_start[n + 1]):
			var m := in_from[e]
			var nd := d + in_cost[e]
			if _work[m] < 0 or nd < _work[m]:
				_work[m] = nd
				_push(m, nd)
	if _live == 0:
		_phase = 2
		_aim_next = 0
	return budget


func _push(n: int, d: int) -> void:
	if _entries >= _entry_node.size():
		_entry_node.resize(_entries * 2)
		_entry_next.resize(_entries * 2)
	var b := d & (BUCKETS - 1)
	_entry_node[_entries] = n
	_entry_next[_entries] = -1
	if _bucket_tail[b] < 0:
		_bucket_head[b] = _entries
	else:
		_entry_next[_bucket_tail[b]] = _entries
	_bucket_tail[b] = _entries
	_entries += 1
	_live += 1


## The next node at the current time, or -1 (the bucket was empty and the
## clock moved on, or the entry was stale: the node was reached sooner later).
func _pop() -> int:
	var b := _at & (BUCKETS - 1)
	var e := _bucket_head[b]
	if e < 0:
		_at += 1
		return -1
	_bucket_head[b] = _entry_next[e]
	if _bucket_head[b] < 0:
		_bucket_tail[b] = -1
	_live -= 1
	var n := _entry_node[e]
	return n if _work[n] == _at else -1


## Phase 2: point up to 2 x `budget` nodes, then swap the finished field in.
func _aim(budget: int) -> bool:
	var end := mini(_aim_next + budget * 2, node_count)
	for n in range(_aim_next, end):
		_aim_node(n)
	_aim_next = end
	if end < node_count:
		return false
	var d := dist
	dist = _work
	_work = d
	var f := flow
	flow = _next_flow
	_next_flow = f
	var u := flow_up
	flow_up = _next_up
	_next_up = u
	_phase = 0
	has_field = true
	return true


## Downhill, weighted by how much quicker each walkable neighbor is, so paths
## come out smooth; or straight at the wall when the quickest way is up it.
func _aim_node(n: int) -> void:
	var d := _work[n]
	_next_up[n] = 0
	_next_flow[n] = Vector2.ZERO
	if d <= 0:
		return
	var best := 1 << 30
	var best_e := -1
	var g := Vector2.ZERO
	for e in range(out_start[n], out_start[n + 1]):
		var dm := _work[out_to[e]]
		if dm < 0:
			continue
		if dm + out_cost[e] < best:
			best = dm + out_cost[e]
			best_e = e
		if out_up[e] == 0 and dm < d:
			g += out_dir[e] * float(d - dm)
	if best_e >= 0 and out_up[best_e] == 1:
		_next_up[n] = 1
		if out_dir[best_e] != Vector2.ZERO:
			g = out_dir[best_e]
	_next_flow[n] = g.normalized()
