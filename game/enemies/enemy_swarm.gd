class_name EnemySwarm
extends Node3D
## Hundreds of enemies in one node, the way docs/ENGINE.md plans it: no physics
## body or script per enemy.
##
## - Their state lives in packed arrays; the first `count` entries are alive.
## - A flow field steers everyone around obstacles toward the player: a grid
##   of 2 m cells holding the walking distance to the player's cell, rebuilt a
##   slice per physics tick, with each cell's direction taken from the slope of
##   those distances.
## - A finer 0.5 m grid of solid cells keeps enemies out of obstacles.
## - A spatial hash (enemies sorted by cell) keeps them apart and answers the
##   hit tests spells make.
## - One MultiMesh draws them all in a single batch.
##
## Each enemy moves settings.sim_rate times a second (30 by default), and is
## drawn smoothly in between. With 120 physics ticks a second that is one
## move every 4 ticks, so the enemies are split into 4 groups and one group
## moves each tick: the same work as moving everyone at once, spread evenly
## instead of landing in one tick.

signal enemy_died(at: Vector3)
signal touched_player

## Hard cap on live enemies; it also sizes the spatial hash keys.
const CAPACITY := 4096
const INDEX_BITS := 12
const INDEX_MASK := CAPACITY - 1
const FLOW_CELL := 2.0
## Flow field cells handled per physics tick while a new field is being built.
const FLOW_BUDGET := 600
## The flow field is rebuilt at most this often (seconds).
const FLOW_INTERVAL := 0.3
const SOLID_CELL := 0.5
## Spatial hash cell. At least the largest spacing, so neighbors are always
## within the surrounding 3 x 3 cells.
const HASH_CELL := 1.5
const RADIUS := 0.45
const GRAVITY := 24.0
## Within this distance enemies head straight for the player.
const DIRECT_RANGE := 6.0
## Bodies closer than this are pushed straight apart (half the overlap each
## step), however hard they are pressing toward the player.
const MIN_GAP := 0.8
const BODY_COLOR := Color(0.6, 0.36, 0.9)
const PUFFS := 160
const COUNT_STEPS: Array[int] = [0, 50, 100, 200, 300, 500, 750, 1000, 1500, 2000, 3000, 4000]

## The node enemies chase: the player.
## Who they chase and can touch: the player. A target with a true
## `untouchable` property (the player while burrowed) can't be touched.
@export var target: Node3D
@export var settings: EnemySettings
## While set (see set_decoy), enemies chase this instead of the target.
var decoy: Node3D
## Keep the count at settings.target_count by spawning (and trimming). Off
## for tests and scripted waves that place enemies themselves.
@export var spawning := true

var count := 0
var kills := 0
var touches := 0
## Moving averages in milliseconds, for the sandbox readout.
var sim_ms := 0.0
var draw_ms := 0.0
var flow_ms := 0.0
## Exact totals for benchmarks: [microseconds, how many] for movement (per
## physics tick), drawn frames and flow field rebuilds. reset_stats() zeroes
## them.
var stats := {"sim": [0, 0], "draw": [0, 0], "flow": [0, 0]}

var _bounds := Rect2(-58.0, -58.0, 116.0, 116.0)
var _pos := PackedVector3Array()
var _prev := PackedVector3Array()
var _vel := PackedVector3Array()
var _hp := PackedFloat32Array()
var _flash := PackedFloat32Array()
var _touch := PackedFloat32Array()
var _cos := PackedFloat32Array()
var _sin := PackedFloat32Array()
var _slice := 0
var _groups := 4

# Flow field. The grid has a blocked border one cell wide, so neighbor
# lookups never need bounds checks.
var _cols := 0
var _rows := 0
var _flow_origin := Vector2.ZERO
var _blocked := PackedByteArray()
var _flow := PackedVector2Array()
var _next_flow := PackedVector2Array()
var _dist := PackedInt32Array()
var _queue := PackedInt32Array()
var _q_head := 0
var _q_tail := 0
var _dir_next := 0
## 0 idle, 1 searching distances, 2 working out directions.
var _phase := 0
var _flow_cell := -1
var _flow_wait := 0.0
var _flow_usec := 0
## Per neighbor: index offset, the two straight cells a diagonal step passes
## (so it can't cut a corner), and its unit direction.
var _dn := PackedInt32Array()
var _da := PackedInt32Array()
var _db := PackedInt32Array()
var _ux := PackedFloat32Array()
var _uz := PackedFloat32Array()

var _scols := 0
var _srows := 0
var _solid := PackedByteArray()

var _hcols := 0
var _hrows := 0
var _keys := PackedInt32Array()
var _cell_start := PackedInt32Array()
var _cell_end := PackedInt32Array()
var _hash_dirty := true

var _spawn_acc := 0.0
var _decoy_left := 0.0
## Slow zones (Quagmire), five floats each: x, z, radius², speed factor,
## seconds left.
var _slow := PackedFloat32Array()
var _zones := 0
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _mm := MultiMesh.new()
var _buffer := PackedFloat32Array()
var _puffs := MultiMesh.new()
var _puff_buffer := PackedFloat32Array()
var _puff_pos := PackedVector3Array()
var _puff_age := PackedFloat32Array()
var _puff_next := 0


func _init() -> void:
	_rng.seed = 2026
	# Packed arrays are values (copied on write), so each is resized by name.
	_pos.resize(CAPACITY)
	_prev.resize(CAPACITY)
	_vel.resize(CAPACITY)
	_hp.resize(CAPACITY)
	_flash.resize(CAPACITY)
	_touch.resize(CAPACITY)
	_cos.resize(CAPACITY)
	_sin.resize(CAPACITY)
	_puff_pos.resize(PUFFS)
	_puff_age.resize(PUFFS)
	_puff_age.fill(99.0)


func _ready() -> void:
	if settings == null:
		settings = EnemySettings.new()
	_build_drawing()
	if _cols == 0:
		setup(_bounds, [])


## Build the grids for an arena: `walk` is where enemies may walk (XZ, meters)
## and `obstacles` the footprints they go around.
func setup(walk: Rect2, obstacles: Array[Rect2]) -> void:
	_bounds = walk
	_cols = ceili(walk.size.x / FLOW_CELL) + 2
	_rows = ceili(walk.size.y / FLOW_CELL) + 2
	_flow_origin = walk.position - Vector2(FLOW_CELL, FLOW_CELL)
	var cells := _cols * _rows
	_blocked.resize(cells)
	_blocked.fill(0)
	for x in _cols:
		_blocked[x] = 1
		_blocked[(_rows - 1) * _cols + x] = 1
	for z in _rows:
		_blocked[z * _cols] = 1
		_blocked[z * _cols + _cols - 1] = 1
	_dist.resize(cells)
	_queue.resize(cells)
	_flow.resize(cells)
	_flow.fill(Vector2.ZERO)
	_next_flow.resize(cells)
	_scols = ceili(walk.size.x / SOLID_CELL)
	_srows = ceili(walk.size.y / SOLID_CELL)
	_solid.resize(_scols * _srows)
	_solid.fill(0)
	for r in obstacles:
		_solid = _mark(r.grow(RADIUS), _solid, _bounds.position, _scols, _srows, SOLID_CELL, false)
		_blocked = _mark(r.grow(RADIUS), _blocked, _flow_origin, _cols, _rows, FLOW_CELL, true)
	var c := _cols
	_dn = PackedInt32Array([1, -1, c, -c, c + 1, -c + 1, c - 1, -c - 1])
	_da = PackedInt32Array([0, 0, 0, 0, 1, 1, -1, -1])
	_db = PackedInt32Array([0, 0, 0, 0, c, -c, c, -c])
	var d := 0.70710678
	_ux = PackedFloat32Array([1.0, -1.0, 0.0, 0.0, d, d, -d, -d])
	_uz = PackedFloat32Array([0.0, 0.0, 1.0, -1.0, d, -d, d, -d])
	_hcols = ceili(walk.size.x / HASH_CELL)
	_hrows = ceili(walk.size.y / HASH_CELL)
	_cell_start.resize(_hcols * _hrows)
	_cell_end.resize(_hcols * _hrows)
	_phase = 0
	_flow_cell = -1
	_hash_dirty = true


## Mark the grid cells `r` covers, for a grid whose corner is at `origin`.
## Path cells count only if their center is inside, so a gap narrower than a
## cell stays open; solid cells count if `r` touches them at all. The grid is
## handed back because packed arrays are copied on write.
func _mark(r: Rect2, grid: PackedByteArray, origin: Vector2, cols: int, rows: int, cell: float, by_center: bool) -> PackedByteArray:
	var lo_x := (r.position.x - origin.x) / cell
	var hi_x := (r.end.x - origin.x) / cell
	var lo_z := (r.position.y - origin.y) / cell
	var hi_z := (r.end.y - origin.y) / cell
	var x0 := ceili(lo_x - 0.5) if by_center else floori(lo_x)
	var x1 := floori(hi_x - 0.5) if by_center else floori(hi_x)
	var z0 := ceili(lo_z - 0.5) if by_center else floori(lo_z)
	var z1 := floori(hi_z - 0.5) if by_center else floori(hi_z)
	for z in range(maxi(z0, 0), mini(z1, rows - 1) + 1):
		for x in range(maxi(x0, 0), mini(x1, cols - 1) + 1):
			grid[z * cols + x] = 1
	return grid


# --- Per tick -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if target == null:
		return
	_decoy_left = maxf(_decoy_left - delta, 0.0)
	if _decoy_left <= 0.0 or not is_instance_valid(decoy):
		decoy = null
	_tick_slow_zones(delta)
	_step_flow(delta)
	_spawn(delta)
	_groups = maxi(1, roundi(Engine.physics_ticks_per_second / settings.sim_rate))
	_slice = (_slice + 1) % _groups
	if _slice == 0 or _hash_dirty:
		_build_hash()
	_move_group(_slice, _groups, _groups * delta)
	_tick_puffs(delta)


func _process(delta: float) -> void:
	_time += delta
	var t0 := Time.get_ticks_usec()
	_draw_enemies()
	var used := Time.get_ticks_usec() - t0
	draw_ms = lerpf(draw_ms, used / 1000.0, 0.05)
	_count_stat("draw", used)


## Sandbox keys: = and - step the target count, K clears the arena (they
## come back up to the target).
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_EQUAL, KEY_KP_ADD:
			for n in COUNT_STEPS:
				if n > settings.target_count:
					settings.target_count = n
					break
		KEY_MINUS, KEY_KP_SUBTRACT:
			for k in range(COUNT_STEPS.size() - 1, -1, -1):
				if COUNT_STEPS[k] < settings.target_count:
					settings.target_count = COUNT_STEPS[k]
					break
		KEY_K:
			clear()
		_:
			return
	settings.emit_changed()
	get_viewport().set_input_as_handled()


## Add up to `n` enemies around the target right away (tests, benchmarks).
func spawn_now(n: int) -> int:
	var added := 0
	for i in n:
		if not _spawn_one():
			break
		added += 1
	return added


## Add one enemy at a given spot (tests, scripted waves). False if full or
## the spot is inside an obstacle.
func add_at(at: Vector3) -> bool:
	if count >= CAPACITY or _is_solid(at.x, at.z):
		return false
	var i := count
	count += 1
	_pos[i] = Vector3(at.x, maxf(at.y, 0.0), at.z)
	_prev[i] = _pos[i]
	_vel[i] = Vector3.ZERO
	_hp[i] = settings.health
	_flash[i] = 0.0
	_touch[i] = 0.0
	_cos[i] = 1.0
	_sin[i] = 0.0
	_hash_dirty = true
	return true


## Where enemy `i` is (tests).
func position_of(i: int) -> Vector3:
	return _pos[i]


## Enemy `i`'s health (tests).
func health_of(i: int) -> float:
	return _hp[i]


## Where the enemies are heading: the decoy while there is one, else the target.
func goal_position() -> Vector3:
	return decoy.global_position if decoy else target.global_position


## Chase `node` instead of the target for `seconds` (Mirage's decoys).
func set_decoy(node: Node3D, seconds: float) -> void:
	decoy = node
	_decoy_left = seconds


## Enemies inside `radius` of `center` move at `factor` times their speed
## for `seconds` (Quagmire's mud). Overlapping zones multiply.
func add_slow_zone(center: Vector3, radius: float, factor: float, seconds: float) -> void:
	_slow.append_array(PackedFloat32Array([center.x, center.z, radius * radius, factor, seconds]))
	_zones += 1


func slow_zone_count() -> int:
	return _zones


func _tick_slow_zones(delta: float) -> void:
	for k in range(_zones - 1, -1, -1):
		_slow[k * 5 + 4] -= delta
		if _slow[k * 5 + 4] <= 0.0:
			for n in 5:
				_slow.remove_at(k * 5)
			_zones -= 1


func clear() -> void:
	count = 0
	_hash_dirty = true


func reset_stats() -> void:
	stats = {"sim": [0, 0], "draw": [0, 0], "flow": [0, 0]}


## Average milliseconds per physics tick of movement, per drawn frame, or per
## flow field rebuild.
func average_ms(stat: String) -> float:
	var s: Array = stats[stat]
	return 0.0 if int(s[1]) == 0 else int(s[0]) / 1000.0 / int(s[1])


func _count_stat(stat: String, usec: int) -> void:
	var s: Array = stats[stat]
	s[0] = int(s[0]) + usec
	s[1] = int(s[1]) + 1


func _spawn(delta: float) -> void:
	if not spawning:
		return
	if count >= settings.target_count:
		_spawn_acc = 0.0
		while count > settings.target_count:
			_remove(count - 1, false)
		return
	_spawn_acc += settings.spawn_rate * delta
	while _spawn_acc >= 1.0 and count < settings.target_count:
		_spawn_acc -= 1.0
		if not _spawn_one():
			break


func _spawn_one() -> bool:
	if count >= CAPACITY or target == null:
		return false
	var c := target.global_position
	for attempt in 10:
		var angle := _rng.randf() * TAU
		var d := _rng.randf_range(settings.spawn_distance_min, settings.spawn_distance_max)
		var x := c.x + cos(angle) * d
		var z := c.z + sin(angle) * d
		if not _bounds.has_point(Vector2(x, z)) or _is_solid(x, z):
			continue
		var i := count
		count += 1
		_pos[i] = Vector3(x, 0.0, z)
		_prev[i] = _pos[i]
		_vel[i] = Vector3.ZERO
		_hp[i] = settings.health
		_flash[i] = 0.0
		_touch[i] = 0.0
		_cos[i] = 1.0
		_sin[i] = 0.0
		_hash_dirty = true
		return true
	return false


## Move one group of enemies (every `groups`-th, starting at `first`) by one
## step of `dt` seconds.
func _move_group(first: int, groups: int, dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var tp := target.global_position
	var goal := goal_position()
	var px := goal.x
	var pz := goal.z
	var can_touch := _can_touch_target()
	var speed := settings.speed
	var accel := settings.accel * dt
	var spacing := settings.spacing
	var push_k := settings.separation
	var contact_sq := settings.contact_range * settings.contact_range
	var direct_sq := DIRECT_RANGE * DIRECT_RANGE
	var ox := _bounds.position.x
	var oz := _bounds.position.y
	var ex := _bounds.end.x
	var ez := _bounds.end.y
	var fox := _flow_origin.x
	var foz := _flow_origin.y
	var inv_flow := 1.0 / FLOW_CELL
	var inv_solid := 1.0 / SOLID_CELL
	var flow := _flow
	var solid := _solid
	var cols := _cols
	var scols := _scols
	var srows := _srows
	for i in range(first, count, groups):
		var p := _pos[i]
		_prev[i] = p
		var dx := px - p.x
		var dz := pz - p.z
		var d2 := dx * dx + dz * dz
		var want_x := 0.0
		var want_z := 0.0
		if d2 < contact_sq * 0.6:
			pass # close enough: hold position
		elif d2 < direct_sq:
			var inv := 1.0 / sqrt(d2)
			want_x = dx * inv
			want_z = dz * inv
		else:
			var f := flow[int((p.z - foz) * inv_flow) * cols + int((p.x - fox) * inv_flow)]
			want_x = f.x
			want_z = f.y
		var sep := _separation(p, spacing, ox, oz)
		var nv := _new_velocity(p, _vel[i], want_x, want_z, sep, push_k, speed, accel, dt)
		var vx := nv.x
		var vz := nv.z
		var nx := clampf(p.x + vx * dt + sep.z, ox, ex)
		var nz := clampf(p.z + vz * dt + sep.w, oz, ez)
		if solid[clampi(int((nz - oz) * inv_solid), 0, srows - 1) * scols + clampi(int((nx - ox) * inv_solid), 0, scols - 1)]:
			var slid := _slide_off_solid(p, nx, nz, vx, vz)
			nx = slid.x
			nz = slid.y
			vx = slid.z
			vz = slid.w
		_pos[i] = Vector3(nx, nv.w, nz)
		_vel[i] = Vector3(vx, nv.y, vz)
		# Face the way they walk, or the player when standing still.
		var fx := vx
		var fz := vz
		if fx * fx + fz * fz < 0.25:
			fx = dx
			fz = dz
		var fl := sqrt(fx * fx + fz * fz)
		if fl > 0.0001:
			_cos[i] = -fz / fl
			_sin[i] = -fx / fl
		_flash[i] = maxf(_flash[i] - dt * 6.0, 0.0)
		var touch := _touch[i] - dt
		var tx := tp.x - p.x
		var tz := tp.z - p.z
		if can_touch and touch <= 0.0 and tx * tx + tz * tz < contact_sq and absf(p.y - tp.y) < 1.6:
			touch = 1.0
			touches += 1
			touched_player.emit()
		_touch[i] = touch
	var used := Time.get_ticks_usec() - t0
	sim_ms = lerpf(sim_ms, used / 1000.0, 0.05)
	_count_stat("sim", used)


## True unless the target says it can't be touched (a burrowing wizard).
func _can_touch_target() -> bool:
	var untouchable: Variant = target.get("untouchable")
	return not (untouchable is bool and bool(untouchable))


## How the neighbors of an enemy at p push it: (push x, push z, fix x, fix z).
## The push, from every neighbor closer than `spacing`, steers it away. The
## fix moves it straight out of overlaps closer than MIN_GAP, at most 0.3 m.
## (ox, oz) is the corner of the walkable area.
func _separation(p: Vector3, spacing: float, ox: float, oz: float) -> Vector4:
	var spacing_sq := spacing * spacing
	var gap_sq := MIN_GAP * MIN_GAP
	var inv_hash := 1.0 / HASH_CELL
	var keys := _keys
	var starts := _cell_start
	var ends := _cell_end
	var hcols := _hcols
	var hrows := _hrows
	var hx := clampi(int((p.x - ox) * inv_hash), 0, hcols - 1)
	var hz := clampi(int((p.z - oz) * inv_hash), 0, hrows - 1)
	var push_x := 0.0
	var push_z := 0.0
	var fix_x := 0.0
	var fix_z := 0.0
	for cz in range(maxi(hz - 1, 0), mini(hz + 2, hrows)):
		for cx in range(maxi(hx - 1, 0), mini(hx + 2, hcols)):
			var c := cz * hcols + cx
			# An empty cell's range is (-1, -1). The enemy itself fails the
			# distance test below (q2 is 0).
			for k in range(starts[c], ends[c]):
				var q := _pos[keys[k] & INDEX_MASK]
				var qx := p.x - q.x
				var qz := p.z - q.z
				var q2 := qx * qx + qz * qz
				if q2 < spacing_sq and q2 > 0.000001:
					var qd := sqrt(q2)
					var fpush := (spacing - qd) / (spacing * qd)
					push_x += qx * fpush
					push_z += qz * fpush
					if q2 < gap_sq:
						var fix := (MIN_GAP - qd) * 0.5 / qd
						fix_x += qx * fix
						fix_z += qz * fix
	var fix_len := sqrt(fix_x * fix_x + fix_z * fix_z)
	if fix_len > 0.3:
		fix_x *= 0.3 / fix_len
		fix_z *= 0.3 / fix_len
	return Vector4(push_x, push_z, fix_x, fix_z)


## An enemy's velocity after one step, as (x, y, z, new height). Knocked into
## the air, it falls without steering until it lands. On the ground it steers
## toward (want_x, want_z) at `speed`, slower inside slow zones, plus the push
## from `sep` (see _separation), its velocity changing by at most `accel`.
func _new_velocity(p: Vector3, v: Vector3, want_x: float, want_z: float, sep: Vector4,
		push_k: float, speed: float, accel: float, dt: float) -> Vector4:
	var vx := v.x
	var vz := v.z
	var vy := v.y
	var y := p.y
	if y > 0.0 or vy > 0.0:
		vy -= GRAVITY * dt
		y += vy * dt
		if y <= 0.0:
			y = 0.0
			vy = 0.0
		return Vector4(vx, vy, vz, y)
	var spd := speed
	for k in _zones:
		var sx := p.x - _slow[k * 5]
		var sz := p.z - _slow[k * 5 + 1]
		if sx * sx + sz * sz < _slow[k * 5 + 2]:
			spd *= _slow[k * 5 + 3]
	var gx := want_x * spd + sep.x * push_k - vx
	var gz := want_z * spd + sep.y * push_k - vz
	var g2 := gx * gx + gz * gz
	if g2 > accel * accel:
		var gs := accel / sqrt(g2)
		gx *= gs
		gz *= gs
	return Vector4(vx + gx, vy, vz + gz, y)


## A step from p to (nx, nz) that ended in a solid cell slides along
## whichever axis is free instead, or stops. Returns (nx, nz, vx, vz) with
## the blocked moves taken out.
func _slide_off_solid(p: Vector3, nx: float, nz: float, vx: float, vz: float) -> Vector4:
	var ox := _bounds.position.x
	var oz := _bounds.position.y
	var inv := 1.0 / SOLID_CELL
	if not _solid[clampi(int((p.z - oz) * inv), 0, _srows - 1) * _scols + clampi(int((nx - ox) * inv), 0, _scols - 1)]:
		return Vector4(nx, p.z, vx, 0.0)
	if not _solid[clampi(int((nz - oz) * inv), 0, _srows - 1) * _scols + clampi(int((p.x - ox) * inv), 0, _scols - 1)]:
		return Vector4(p.x, nz, 0.0, vz)
	return Vector4(p.x, p.z, 0.0, 0.0)


## Sort enemies by hash cell, so neighbors and hit tests only look nearby.
func _build_hash() -> void:
	_hash_dirty = false
	_keys.resize(count)
	var ox := _bounds.position.x
	var oz := _bounds.position.y
	var inv := 1.0 / HASH_CELL
	for i in count:
		var p := _pos[i]
		var c := clampi(int((p.z - oz) * inv), 0, _hrows - 1) * _hcols + clampi(int((p.x - ox) * inv), 0, _hcols - 1)
		_keys[i] = (c << INDEX_BITS) | i
	_keys.sort()
	# Each cell's enemies are _keys[_cell_start[c] .. _cell_end[c]). An empty
	# cell gets (-1, -1), an empty range, so a loop over it needs no check.
	_cell_start.fill(-1)
	_cell_end.fill(-1)
	var last := -1
	for k in count:
		var c := _keys[k] >> INDEX_BITS
		if c != last:
			_cell_start[c] = k
			if last >= 0:
				_cell_end[last] = k
			last = c
	if last >= 0:
		_cell_end[last] = count


# --- Flow field -----------------------------------------------------------------

## Rebuild the flow field a slice at a time whenever the player reaches a new
## cell (at most every FLOW_INTERVAL). Enemies use the last finished field
## meanwhile.
func _step_flow(delta: float) -> void:
	_flow_wait = maxf(_flow_wait - delta, 0.0)
	var t0 := Time.get_ticks_usec()
	if _phase == 0 and not _start_flow():
		return
	var budget := FLOW_BUDGET
	if _phase == 1:
		budget = _spread_flow(budget)
	if _phase == 2:
		_aim_flow(budget)
	_flow_usec += Time.get_ticks_usec() - t0
	if _phase == 0:
		flow_ms = lerpf(flow_ms, _flow_usec / 1000.0, 0.3)
		_count_stat("flow", _flow_usec)


## Start a new field from the goal's cell, unless the goal is still in the
## last field's cell or FLOW_INTERVAL has not passed. True if it started.
func _start_flow() -> bool:
	var pc := _flow_cell_of(goal_position())
	if pc == _flow_cell or _flow_wait > 0.0:
		return false
	_flow_cell = pc
	_flow_wait = FLOW_INTERVAL
	_flow_usec = 0
	_dist.fill(-1)
	_dist[pc] = 0
	_queue[0] = pc
	_q_head = 0
	_q_tail = 1
	_phase = 1
	return true


## Phase 1: walking distances spread out from the goal's cell, breadth first,
## for up to `budget` cells. Returns the budget left.
func _spread_flow(budget: int) -> int:
	var dn := _dn
	var da := _da
	var db := _db
	while budget > 0 and _q_head < _q_tail:
		budget -= 1
		var c := _queue[_q_head]
		_q_head += 1
		var nd := _dist[c] + 1
		for k in 8:
			var n := c + dn[k]
			if _blocked[n] or _dist[n] >= 0:
				continue
			# No cutting corners past an obstacle.
			if k >= 4 and (_blocked[c + da[k]] or _blocked[c + db[k]]):
				continue
			_dist[n] = nd
			_queue[_q_tail] = n
			_q_tail += 1
	if _q_head >= _q_tail:
		_phase = 2
		_dir_next = 0
	return budget


## Phase 2: point up to 2 x `budget` cells downhill, then swap the finished
## field in.
func _aim_flow(budget: int) -> void:
	var dn := _dn
	var da := _da
	var db := _db
	var end := mini(_dir_next + budget * 2, _cols * _rows)
	var ux := _ux
	var uz := _uz
	for c in range(_dir_next, end):
		var d := _dist[c]
		if d <= 0:
			_next_flow[c] = Vector2.ZERO
			continue
		# Downhill: the slope of the distances, so paths come out smooth
		# rather than in eight fixed directions.
		var gx := 0.0
		var gz := 0.0
		for k in 8:
			var nd := _dist[c + dn[k]]
			if nd < 0 or nd >= d:
				continue
			if k >= 4 and (_blocked[c + da[k]] or _blocked[c + db[k]]):
				continue
			var w := float(d - nd)
			gx += ux[k] * w
			gz += uz[k] * w
		var g := Vector2(gx, gz)
		_next_flow[c] = g.normalized() if g.length_squared() > 0.0 else Vector2.ZERO
	_dir_next = end
	if _dir_next >= _cols * _rows:
		var swap := _flow
		_flow = _next_flow
		_next_flow = swap
		_phase = 0


func _flow_cell_of(p: Vector3) -> int:
	var cx := clampi(int((p.x - _flow_origin.x) / FLOW_CELL), 1, _cols - 2)
	var cz := clampi(int((p.z - _flow_origin.y) / FLOW_CELL), 1, _rows - 2)
	var c := cz * _cols + cx
	if not _blocked[c]:
		return c
	# Standing on an obstacle (a deck): start from the nearest open cell.
	for radius in range(1, 8):
		for z in range(cz - radius, cz + radius + 1):
			for x in range(cx - radius, cx + radius + 1):
				if x >= 1 and z >= 1 and x < _cols - 1 and z < _rows - 1 and not _blocked[z * _cols + x]:
					return z * _cols + x
	return c


func _is_solid(x: float, z: float) -> bool:
	var cx := int((x - _bounds.position.x) / SOLID_CELL)
	var cz := int((z - _bounds.position.y) / SOLID_CELL)
	if cx < 0 or cz < 0 or cx >= _scols or cz >= _srows:
		return true
	return _solid[cz * _scols + cx] != 0


# --- Hits from spells ---------------------------------------------------------

## Damage every enemy within `radius` of `center` (falling off to half at the
## edge), knocking them away from it and up. Returns how many were hit.
func damage_sphere(center: Vector3, radius: float, amount: float, knockback := 0.0, lift := 0.0) -> int:
	if _hash_dirty:
		_build_hash()
	var hits := 0
	var dead := PackedInt32Array()
	var r2 := radius * radius
	for i in _indices_near(center, radius):
		var p := _pos[i]
		var dx := p.x - center.x
		var dz := p.z - center.z
		var dy := (p.y + 0.6 - center.y) * 0.5
		var d2 := dx * dx + dz * dz + dy * dy
		if d2 > r2:
			continue
		hits += 1
		var d := sqrt(d2)
		_hit(i, amount * (1.0 - 0.5 * d / radius))
		if knockback > 0.0 or lift > 0.0:
			_knock(i, dx, dz, d, knockback, lift)
		if _hp[i] <= 0.0:
			dead.append(i)
	_remove_all(dead)
	return hits


## Every enemy in the hash cells that a circle of `radius` around `center`
## overlaps: a square of cells, so some are farther away than `radius`.
func _indices_near(center: Vector3, radius: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var x0 := clampi(int((center.x - radius - _bounds.position.x) / HASH_CELL), 0, _hcols - 1)
	var x1 := clampi(int((center.x + radius - _bounds.position.x) / HASH_CELL), 0, _hcols - 1)
	var z0 := clampi(int((center.z - radius - _bounds.position.y) / HASH_CELL), 0, _hrows - 1)
	var z1 := clampi(int((center.z + radius - _bounds.position.y) / HASH_CELL), 0, _hrows - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * _hcols + cx
			for k in range(_cell_start[c], _cell_end[c]): # (-1, -1) when empty
				found.append(_keys[k] & INDEX_MASK)
	return found


## Knock enemy i, (dx, dz) and `d` from a blast, away from it and up by `lift`.
func _knock(i: int, dx: float, dz: float, d: float, knockback: float, lift: float) -> void:
	var out := Vector2(dx, dz).normalized() if d > 0.01 else Vector2.RIGHT
	_vel[i] = Vector3(out.x * knockback, lift, out.y * knockback)
	if lift > 0.0:
		var lifted := _pos[i]
		lifted.y = maxf(lifted.y, 0.01)
		_pos[i] = lifted


## Damage every enemy within `width` of the segment from `a` to `b`.
func damage_segment(a: Vector3, b: Vector3, width: float, amount: float) -> int:
	var hits := 0
	var dead := PackedInt32Array()
	var ab := b - a
	var len_sq := maxf(ab.length_squared(), 0.0001)
	var w2 := width * width
	for i in count:
		var p := _pos[i] + Vector3.UP * 0.6
		var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		if p.distance_squared_to(a + ab * t) > w2:
			continue
		hits += 1
		_hit(i, amount)
		if _hp[i] <= 0.0:
			dead.append(i)
	_remove_all(dead)
	return hits


## Drag enemies within `radius` toward `center` at `speed` for `delta`
## seconds, and hurt the ones close in by `dps` per second.
func pull(center: Vector3, radius: float, speed: float, dps: float, delta: float) -> void:
	var dead := PackedInt32Array()
	var r2 := radius * radius
	var core2 := r2 * 0.0625
	for i in count:
		var p := _pos[i]
		var dx := center.x - p.x
		var dz := center.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 > r2 or d2 < 0.01:
			continue
		var d := sqrt(d2)
		var step := minf(speed * delta, d - 0.3)
		var nx := p.x + dx / d * step
		var nz := p.z + dz / d * step
		if not _is_solid(nx, nz):
			_pos[i] = Vector3(nx, p.y, nz)
			_prev[i] = _pos[i]
		if d2 < core2 and dps > 0.0:
			_hp[i] -= dps * delta
			_flash[i] = maxf(_flash[i], 0.4)
			if _hp[i] <= 0.0:
				dead.append(i)
	_hash_dirty = true
	_remove_all(dead)


## Hurt every enemy within `radius` of `center` by `dps` per second for
## `delta` seconds, with no push (auras, steam, whirlpools). Returns how many
## were in reach.
func burn(center: Vector3, radius: float, dps: float, delta: float) -> int:
	if _hash_dirty:
		_build_hash()
	var hits := 0
	var dead := PackedInt32Array()
	var r2 := radius * radius
	var amount := dps * delta
	var x0 := clampi(int((center.x - radius - _bounds.position.x) / HASH_CELL), 0, _hcols - 1)
	var x1 := clampi(int((center.x + radius - _bounds.position.x) / HASH_CELL), 0, _hcols - 1)
	var z0 := clampi(int((center.z - radius - _bounds.position.y) / HASH_CELL), 0, _hrows - 1)
	var z1 := clampi(int((center.z + radius - _bounds.position.y) / HASH_CELL), 0, _hrows - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * _hcols + cx
			var s := _cell_start[c]
			if s < 0:
				continue
			for k in range(s, _cell_end[c]):
				var i := _keys[k] & INDEX_MASK
				var p := _pos[i]
				var dx := p.x - center.x
				var dz := p.z - center.z
				var dy := (p.y + 0.6 - center.y) * 0.5
				if dx * dx + dz * dz + dy * dy > r2:
					continue
				hits += 1
				_hp[i] -= amount
				_flash[i] = maxf(_flash[i], 0.35)
				if _hp[i] <= 0.0:
					dead.append(i)
	_remove_all(dead)
	return hits


## A moving wall (Tidal Wave): enemies in the band `depth` meters behind
## `front`, within `half_width` of its middle, are carried just ahead of it
## at `push_speed` along `dir`, lifted off their feet, and hurt by `dps`.
## Returns how many it is carrying.
func sweep(front: Vector3, dir: Vector3, half_width: float, depth: float, push_speed: float, lift: float, dps: float, delta: float) -> int:
	var carried := 0
	var dead := PackedInt32Array()
	var side := Vector3(-dir.z, 0.0, dir.x)
	var amount := dps * delta
	for i in count:
		var p := _pos[i]
		var rel := Vector3(p.x - front.x, 0.0, p.z - front.z)
		var along := rel.dot(dir)
		if along > 0.4 or along < -depth or absf(rel.dot(side)) > half_width:
			continue
		carried += 1
		var ahead := p + dir * (0.4 - along)
		if not _is_solid(ahead.x, ahead.z):
			_pos[i] = Vector3(ahead.x, maxf(p.y, 0.01), ahead.z)
			_prev[i] = _pos[i]
		_vel[i] = Vector3(dir.x * push_speed, lift, dir.z * push_speed)
		_hp[i] -= amount
		_flash[i] = maxf(_flash[i], 0.35)
		if _hp[i] <= 0.0:
			dead.append(i)
	_hash_dirty = true
	_remove_all(dead)
	return carried


## The closest enemy within `radius` of `point` (where its body is, 0.6 m
## up), or Vector3.INF if there is none (Crystal Sentry's aim).
func nearest(point: Vector3, radius: float) -> Vector3:
	var best := radius * radius
	var found := Vector3.INF
	for i in count:
		var p := _pos[i] + Vector3.UP * 0.6
		var d2 := p.distance_squared_to(point)
		if d2 < best:
			best = d2
			found = p
	return found


## True if any enemy's body is within `radius` of `point`.
func hit_test(point: Vector3, radius: float) -> bool:
	if _hash_dirty:
		_build_hash()
	var reach := radius + RADIUS
	var r2 := reach * reach
	var hx := clampi(int((point.x - _bounds.position.x) / HASH_CELL), 0, _hcols - 1)
	var hz := clampi(int((point.z - _bounds.position.y) / HASH_CELL), 0, _hrows - 1)
	for cz in range(maxi(hz - 1, 0), mini(hz + 2, _hrows)):
		for cx in range(maxi(hx - 1, 0), mini(hx + 2, _hcols)):
			var c := cz * _hcols + cx
			var s := _cell_start[c]
			if s < 0:
				continue
			for k in range(s, _cell_end[c]):
				var p := _pos[_keys[k] & INDEX_MASK] + Vector3.UP * 0.6
				if p.distance_squared_to(point) < r2:
					return true
	return false


func _hit(i: int, amount: float) -> void:
	_hp[i] -= amount
	_flash[i] = 1.0


## Remove the listed enemies. Removing swaps the last enemy into the gap, so
## work from the highest index down.
func _remove_all(dead: PackedInt32Array) -> void:
	if dead.is_empty():
		return
	dead.sort()
	var last := -1
	for k in range(dead.size() - 1, -1, -1):
		var i := dead[k]
		if i != last and i < count:
			_remove(i, true)
		last = i


func _remove(i: int, died: bool) -> void:
	var at := _pos[i]
	var j := count - 1
	_pos[i] = _pos[j]
	_prev[i] = _prev[j]
	_vel[i] = _vel[j]
	_hp[i] = _hp[j]
	_flash[i] = _flash[j]
	_touch[i] = _touch[j]
	_cos[i] = _cos[j]
	_sin[i] = _sin[j]
	count = j
	_hash_dirty = true
	if died:
		kills += 1
		_puff(at)
		enemy_died.emit(at)


# --- Drawing ----------------------------------------------------------------------

func _build_drawing() -> void:
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = _make_enemy_mesh()
	_mm.instance_count = CAPACITY
	_mm.visible_instance_count = 0
	_buffer.resize(CAPACITY * 16)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Positions are blended by hand below, every rendered frame.
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The swarm spans the arena, so skip per-frame bounds work.
	mmi.custom_aabb = AABB(Vector3(-200.0, -20.0, -200.0), Vector3(400.0, 60.0, 400.0))
	add_child(mmi)

	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.use_colors = true
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	puff_mat.vertex_color_use_as_albedo = true
	sphere.material = puff_mat
	_puffs.mesh = sphere
	_puffs.instance_count = PUFFS
	_puffs.visible_instance_count = PUFFS
	_puff_buffer.resize(PUFFS * 16)
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = _puffs
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pmi.custom_aabb = mmi.custom_aabb
	add_child(pmi)


## Fill the instance buffer: each enemy blended between the start and end of
## its current step (groups move on different ticks, so each has its own
## point in that step), turned to face its way, bobbing as it walks, flashing
## white when hit.
func _draw_enemies() -> void:
	var groups := _groups
	var frac := Engine.get_physics_interpolation_fraction()
	var slice := _slice
	# Take the buffer out of the member while filling it, so writes don't copy it.
	var buf := _buffer
	_buffer = PackedFloat32Array()
	var t := _time * 9.0
	var base := BODY_COLOR
	for i in count:
		var alpha := (float((slice - i % groups + groups) % groups) + frac) / groups
		var a := _prev[i]
		var b := _pos[i]
		var x := a.x + (b.x - a.x) * alpha
		var y := a.y + (b.y - a.y) * alpha
		var z := a.z + (b.z - a.z) * alpha
		var bob := absf(sin(t + i * 1.7)) * 0.12
		var fl := _flash[i]
		var s := 1.0 + fl * 0.18
		var cs := _cos[i] * s
		var sn := _sin[i] * s
		var o := i * 16
		buf[o] = cs
		buf[o + 1] = 0.0
		buf[o + 2] = sn
		buf[o + 3] = x
		buf[o + 4] = 0.0
		buf[o + 5] = s * (1.0 - fl * 0.12)
		buf[o + 6] = 0.0
		buf[o + 7] = y + bob
		buf[o + 8] = -sn
		buf[o + 9] = 0.0
		buf[o + 10] = cs
		buf[o + 11] = z
		buf[o + 12] = base.r + (1.0 - base.r) * fl
		buf[o + 13] = base.g + (1.0 - base.g) * fl
		buf[o + 14] = base.b + (1.0 - base.b) * fl
		buf[o + 15] = 1.0
	_buffer = buf
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buffer)
	_mm.visible_instance_count = count


func _puff(at: Vector3) -> void:
	_puff_pos[_puff_next] = at + Vector3.UP * 0.6
	_puff_age[_puff_next] = 0.0
	_puff_next = (_puff_next + 1) % PUFFS


## Death puffs grow and fade. They are additive, so a big kill right beside
## the camera could add up to a white screen: near the camera they fade out.
func _tick_puffs(delta: float) -> void:
	var buf := _puff_buffer
	_puff_buffer = PackedFloat32Array()
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.INF
	for i in PUFFS:
		var age := _puff_age[i] + delta
		_puff_age[i] = age
		var o := i * 16
		var k := clampf(age / 0.35, 0.0, 1.0)
		var s := 0.0 if k >= 1.0 else 0.3 + 1.1 * (1.0 - (1.0 - k) * (1.0 - k))
		var p := _puff_pos[i]
		var near := clampf((p.distance_to(eye) - 1.5) / 4.0, 0.1, 1.0) if eye.is_finite() else 1.0
		buf[o] = s
		buf[o + 1] = 0.0
		buf[o + 2] = 0.0
		buf[o + 3] = p.x
		buf[o + 4] = 0.0
		buf[o + 5] = s
		buf[o + 6] = 0.0
		buf[o + 7] = p.y
		buf[o + 8] = 0.0
		buf[o + 9] = 0.0
		buf[o + 10] = s
		buf[o + 11] = p.z
		buf[o + 12] = 0.85
		buf[o + 13] = 0.6
		buf[o + 14] = 1.0
		buf[o + 15] = 0.4 * (1.0 - k) * near
	_puff_buffer = buf
	RenderingServer.multimesh_set_buffer(_puffs.get_rid(), _puff_buffer)


## A squat imp: a toon body tinted per enemy, two glowing eyes and two horns.
## It faces -Z like everything else.
func _make_enemy_mesh() -> ArrayMesh:
	var body_mat := StandardMaterial3D.new()
	body_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	body_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	body_mat.vertex_color_use_as_albedo = true
	body_mat.rim_enabled = true
	body_mat.rim = 0.4
	body_mat.roughness = 0.6
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.92, 0.45)
	var horn_mat := StandardMaterial3D.new()
	horn_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	horn_mat.albedo_color = Color(0.2, 0.12, 0.3)
	var mesh := ArrayMesh.new()
	var body := SphereMesh.new()
	body.radius = 0.48
	body.height = 1.15
	body.radial_segments = 12
	body.rings = 6
	_add_part(mesh, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), body_mat)
	var eye := SphereMesh.new()
	eye.radius = 0.085
	eye.height = 0.17
	eye.radial_segments = 6
	eye.rings = 3
	for side: float in [-1.0, 1.0]:
		_add_part(mesh, eye, Transform3D(Basis.IDENTITY, Vector3(0.15 * side, 0.78, -0.4)), eye_mat)
	var horn := CylinderMesh.new()
	horn.top_radius = 0.0
	horn.bottom_radius = 0.07
	horn.height = 0.3
	horn.radial_segments = 6
	horn.rings = 1
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, -0.45 * side)
		_add_part(mesh, horn, Transform3D(tilt, Vector3(0.22 * side, 1.18, -0.05)), horn_mat)
	return mesh


## Bake a primitive into `mesh` as its own surface, moved by `xf`. The vertex
## color is set to white so the per-enemy color shows through unchanged.
func _add_part(mesh: ArrayMesh, primitive: PrimitiveMesh, xf: Transform3D, material: Material) -> void:
	var arrays := primitive.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for v in verts.size():
		verts[v] = xf * verts[v]
		normals[v] = (xf.basis * normals[v]).normalized()
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
