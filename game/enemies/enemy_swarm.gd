class_name EnemySwarm
extends Node3D
## Hundreds of enemies in one node, the way docs/ENGINE.md plans it: no physics
## body or script per enemy.
##
## - Their state lives in packed arrays; the first `count` entries are alive.
## - SwarmNav knows the level in 3D: the floors in every 0.5 m column, which
##   they walk on, step up, drop off, jump onto and climb up to, and a flow
##   field over a coarser graph of those floors that steers everyone toward
##   the player, over and around whatever is in the way.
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
## An enemy with a Parasite in it died while it fed.
signal parasite_burst(at: Vector3)
## An enemy that reached the target was knocked away instead (Diamond Skin).
signal repelled(at: Vector3)

## Damage over time, one slot of each kind per enemy (see add_dot).
enum Dot { POISON, BURN, PARASITE }
const DOT_KINDS := 3
## Tints that show what a spell did to an enemy.
const LOOK_COLORS: Array[Color] = [
	Color(0.6, 0.36, 0.9), # normal (BODY_COLOR)
	Color(0.75, 0.92, 1.0), # stunned or frozen
	Color(0.95, 0.85, 0.35), # fleeing
	Color(0.18, 0.15, 0.12), # oiled
	Color(0.45, 0.85, 0.3), # poisoned
	Color(1.0, 0.45, 0.15), # burning
	Color(0.35, 0.75, 0.55), # parasite
]

## Hard cap on live enemies; it also sizes the spatial hash keys.
const CAPACITY := 4096
const INDEX_BITS := 12
const INDEX_MASK := CAPACITY - 1
## Flow field node size for setup() and the default for setup_level().
const FLOW_CELL := 2.0
## Spatial hash cell. At least the largest spacing, so neighbors are always
## within the surrounding 3 x 3 cells.
const HASH_CELL := 1.5
const RADIUS := 0.45
const GRAVITY := 24.0
## Standing this close above a floor counts as on it.
const AIR_EPS := 0.02
## Walking off something this much lower (a ramp, stairs) keeps you on the
## ground; more and you fall.
const STEP_DOWN := 0.7
## How far ahead an enemy looks for the top of a wall it wants to go up.
const WALL_PROBE := 0.6
## A climb carries on this long after the wall was last in the way.
const CLIMB_HOLD := 0.15
## Within this distance enemies head straight for the player.
const DIRECT_RANGE := 6.0
## Bodies closer than this are pushed straight apart (half the overlap each
## step), however hard they are pressing toward the player.
const MIN_GAP := 0.8
const BODY_COLOR := Color(0.6, 0.36, 0.9)
const PUFFS := 160
## Enemies only appear on floors within this height of you.
## Enemies only appear on floors no more than this far below you, or above.
const SPAWN_BELOW := 14.0
const SPAWN_ABOVE := 5.0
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
## Seconds of climbing left (0 when not climbing).
var _climb := PackedFloat32Array()
## Seconds left stunned or frozen (no moving, no touching), running away
## from the target, and oiled.
var _stun := PackedFloat32Array()
var _flee := PackedFloat32Array()
var _oil := PackedFloat32Array()
## Damage over time: DOT_KINDS slots per enemy, damage per second and
## seconds left.
var _dot_dps := PackedFloat32Array()
var _dot_left := PackedFloat32Array()
## Crush: 1 while held up in the air, at _held_y.
var _lifted := PackedByteArray()
var _held_y := PackedFloat32Array()
## Which LOOK_COLORS entry each enemy is drawn with.
var _look := PackedByteArray()
var _slice := 0
var _groups := 4

## The level's floors, walls and flow field.
var nav := SwarmNav.new()
var _flow_usec := 0
# The parts of nav read every step, kept here: reading another object's
# properties is slower than reading your own. The flow arrays are taken
# again each time a field is finished.
var _grid_x := 0.0
var _grid_z := 0.0
var _grid_cols := 0
var _grid_rows := 0
var _floor_count := PackedByteArray()
var _floor_y := PackedFloat32Array()
var _ceil_y := PackedFloat32Array()
var _floor_node := PackedInt32Array()
var _flow := PackedVector2Array()
var _flow_up := PackedByteArray()
var _dist := PackedInt32Array()
# Settings read every step, copied at the start of each group's move.
var _speed := 0.0
var _accel := 0.0
var _push_k := 0.0
var _contact_sq := 0.0

var _hcols := 0
var _hrows := 0
var _keys := PackedInt32Array()
var _cell_start := PackedInt32Array()
var _cell_end := PackedInt32Array()
var _hash_dirty := true

var _spawn_acc := 0.0
var _decoy_left := 0.0
## Void Form: while above 0, enemies wander instead of chasing.
var _wander_left := 0.0
## Statuses (stun, flee, oil, damage over time) can be running until this
## time; after it the per-enemy status pass is skipped.
var _status_until := 0.0
## Physics seconds since the swarm started, for statuses.
var _clock := 0.0
## Walls placed by spells (Obsidian Wall), eight floats each: x, z, axis x,
## axis z (along the wall), half length, half thickness, top y, seconds left.
var _blockers := PackedFloat32Array()
var _blocker_count := 0

## Set while a Fire spell deals damage: an oiled enemy's first Fire hit is
## multiplied by oil_bonus and washes the oil off.
var fire := false
var oil_bonus := 2.5
## Diamond Skin: above 0, an enemy reaching the target is knocked away this
## fast and takes repel_damage instead of touching it.
var repel_speed := 0.0
var repel_damage := 0.0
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
	_climb.resize(CAPACITY)
	_stun.resize(CAPACITY)
	_flee.resize(CAPACITY)
	_oil.resize(CAPACITY)
	_dot_dps.resize(CAPACITY * DOT_KINDS)
	_dot_left.resize(CAPACITY * DOT_KINDS)
	_lifted.resize(CAPACITY)
	_held_y.resize(CAPACITY)
	_look.resize(CAPACITY)
	_puff_pos.resize(PUFFS)
	_puff_age.resize(PUFFS)
	_puff_age.fill(99.0)


func _ready() -> void:
	if settings == null:
		settings = EnemySettings.new()
	_build_drawing()
	if nav.node_count == 0:
		setup(_bounds, [])


## A flat arena: ground across `walk` (XZ, meters) and `obstacles`, tall
## footprints that enemies go around (too tall to climb).
func setup(walk: Rect2, obstacles: Array[Rect2]) -> void:
	var c := walk.get_center()
	var xforms: Array[Transform3D] = [Transform3D(Basis(), Vector3(c.x, -0.5, c.y))]
	var halves := PackedVector3Array([Vector3(walk.size.x * 0.5 + 1.0, 0.5, walk.size.y * 0.5 + 1.0)])
	for r in obstacles:
		var rc := r.get_center()
		xforms.append(Transform3D(Basis(), Vector3(rc.x, 50.0, rc.y)))
		halves.append(Vector3(r.size.x * 0.5, 50.0, r.size.y * 0.5))
	setup_solids(walk, xforms, halves, FLOW_CELL)


## A level built from box colliders (at any angle) under `root`: their tops
## are floors, their sides walls. `walk` (XZ, meters) bounds where enemies go;
## `coarse` is the flow field's node size (smaller for tight halls).
func setup_level(walk: Rect2, root: Node, coarse := FLOW_CELL) -> void:
	var xforms: Array[Transform3D] = []
	var halves := PackedVector3Array()
	_collect_boxes(root, xforms, halves)
	setup_solids(walk, xforms, halves, coarse)


## Build the navigation from solid boxes: transforms and half sizes.
func setup_solids(walk: Rect2, xforms: Array[Transform3D], halves: PackedVector3Array, coarse: float) -> void:
	var built := SwarmNav.new()
	if settings:
		built.jump_height = settings.jump_height
		built.climb_height = settings.climb_height
		built.climb_speed = settings.climb_speed
	built.build(walk, xforms, halves, coarse, RADIUS)
	use_nav(built, walk)


## Switch to navigation built before (it takes a moment to build: the combat
## run keeps one per layout). Its flow field starts over.
func use_nav(built: SwarmNav, walk: Rect2) -> void:
	nav = built
	nav.reset_field()
	_bounds = walk
	_grid_x = nav.origin.x
	_grid_z = nav.origin.y
	_grid_cols = nav.cols
	_grid_rows = nav.rows
	_floor_count = nav.floor_count
	_floor_y = nav.floor_y
	_ceil_y = nav.ceil_y
	_floor_node = nav.floor_node
	_take_field()
	_hcols = ceili(walk.size.x / HASH_CELL)
	_hrows = ceili(walk.size.y / HASH_CELL)
	_cell_start.resize(_hcols * _hrows)
	_cell_end.resize(_hcols * _hrows)
	_hash_dirty = true


func _collect_boxes(node: Node, xforms: Array[Transform3D], halves: PackedVector3Array) -> void:
	for child in node.get_children():
		var cs := child as CollisionShape3D
		if cs and cs.shape is BoxShape3D and not cs.disabled:
			xforms.append(cs.global_transform)
			halves.append((cs.shape as BoxShape3D).size * 0.5)
		_collect_boxes(child, xforms, halves)


# --- Per tick -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if target == null:
		return
	_decoy_left = maxf(_decoy_left - delta, 0.0)
	if _decoy_left <= 0.0 or not is_instance_valid(decoy):
		decoy = null
	_wander_left = maxf(_wander_left - delta, 0.0)
	_tick_slow_zones(delta)
	_tick_blockers(delta)
	_tick_status(delta)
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
	var f := nav.support(nav.cell_of(at.x, at.z), at.y, SwarmNav.STEP)
	if count >= CAPACITY or f < 0:
		return false
	_place(Vector3(at.x, maxf(at.y, nav.floor_y[f]), at.z))
	return true


func _place(at: Vector3) -> void:
	var i := count
	count += 1
	_pos[i] = at
	_prev[i] = at
	_vel[i] = Vector3.ZERO
	_hp[i] = settings.health
	_flash[i] = 0.0
	_touch[i] = 0.0
	_climb[i] = 0.0
	_cos[i] = 1.0
	_sin[i] = 0.0
	_stun[i] = 0.0
	_flee[i] = 0.0
	_oil[i] = 0.0
	for k in DOT_KINDS:
		_dot_dps[i * DOT_KINDS + k] = 0.0
		_dot_left[i * DOT_KINDS + k] = 0.0
	_lifted[i] = 0
	_look[i] = 0
	_hash_dirty = true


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


## Remove every enemy, each with a puff of smoke if `puff` (as many as the
## puffs go round).
func clear(puff := false) -> void:
	if puff:
		for i in mini(count, PUFFS):
			_puff(_pos[i])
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
		# On the floor there nearest your height, if it leads to you.
		var f := nav.floor_near(x, z, c.y) if _bounds.has_point(Vector2(x, z)) else -1
		if f < 0 or nav.floor_y[f] < c.y - SPAWN_BELOW or nav.floor_y[f] > c.y + SPAWN_ABOVE:
			continue
		_place(Vector3(x, nav.floor_y[f], z))
		return true
	return false


## Move one group of enemies (every `groups`-th, starting at `first`) by one
## step of `dt` seconds.
func _move_group(first: int, groups: int, dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var tp := target.global_position
	var goal := goal_position()
	var can_touch := _can_touch_target()
	var fallen := PackedInt32Array()
	var ox := _bounds.position.x
	var oz := _bounds.position.y
	var spacing := settings.spacing
	var kill_y := nav.kill_y
	var cull_y := tp.y + settings.cull_above if settings.cull_above > 0.0 else INF
	_speed = settings.speed
	_accel = settings.accel * dt
	_push_k = settings.separation
	_contact_sq = settings.contact_range * settings.contact_range
	for i in range(first, count, groups):
		var p := _pos[i]
		_prev[i] = p
		if _lifted[i] == 1:
			_hold(i, p, dt)
			continue
		var f := _floor_under(p.x, p.y, p.z)
		var want := _intent(i, p, f, goal, tp)
		var sep := _separation(p, spacing, ox, oz)
		var np := _advance(i, p, f, want, sep, dt)
		if np.y < kill_y or np.y > cull_y:
			fallen.append(i)
			continue
		_pos[i] = np
		_face(i, goal.x - np.x, goal.z - np.z)
		_flash[i] = maxf(_flash[i] - dt * 6.0, 0.0)
		_check_touch(i, np, tp, can_touch and _stun[i] <= 0.0 and _flee[i] <= 0.0, dt)
	for k in range(fallen.size() - 1, -1, -1):
		_remove(fallen[k], false)
	if repel_speed > 0.0:
		reap() # enemies Diamond Skin killed
	var used := Time.get_ticks_usec() - t0
	sim_ms = lerpf(sim_ms, used / 1000.0, 0.05)
	_count_stat("sim", used)


## The floor (see SwarmNav) at (x, z) under height y, standing on it
## included, or -1.
func _floor_under(x: float, y: float, z: float) -> int:
	var cx := floori((x - _grid_x) * 2.0) # 1 / SwarmNav.FINE
	var cz := floori((z - _grid_z) * 2.0)
	if cx < 0 or cz < 0 or cx >= _grid_cols or cz >= _grid_rows:
		return -1
	var base := (cz * _grid_cols + cx) * SwarmNav.LAYERS
	var found := -1
	for k in _floor_count[cz * _grid_cols + cx]:
		if _floor_y[base + k] > y + AIR_EPS:
			break
		found = base + k
	return found


## Which way enemy i wants to go: nowhere while stunned (and it stops dead),
## straight away from the target (at tp) while fleeing, a wandering way of
## its own during Void Form, else toward the goal (see _want).
func _intent(i: int, p: Vector3, f: int, goal: Vector3, tp: Vector3) -> Vector3:
	if _stun[i] > 0.0:
		_vel[i] = Vector3(0.0, _vel[i].y, 0.0)
		return Vector3.ZERO
	if _flee[i] > 0.0:
		var away := Vector2(p.x - tp.x, p.z - tp.z).normalized()
		return Vector3(away.x, away.y, 0.0)
	if _wander_left > 0.0:
		var a := float(i) * 2.39996 + sin(_time * 0.6 + float(i) * 1.3) * 2.0
		return Vector3(cos(a), sin(a), 0.0)
	return _want(p, f, goal)


## Crush: a lifted enemy rises to its hold height and hangs there.
func _hold(i: int, p: Vector3, dt: float) -> void:
	_pos[i] = Vector3(p.x, move_toward(p.y, _held_y[i], 14.0 * dt), p.z)
	_vel[i] = Vector3.ZERO
	_climb[i] = 0.0


## Which way an enemy at p, above floor f, wants to go, as (x, z, up):
## straight at the goal when close and about level with it, else along the
## flow field; nowhere once touching. `up` is 1 when the way on is up a wall
## (jump or climb).
func _want(p: Vector3, f: int, goal: Vector3) -> Vector3:
	var dx := goal.x - p.x
	var dz := goal.z - p.z
	var dy := goal.y - p.y
	var d2 := dx * dx + dz * dz
	if d2 < _contact_sq * 0.6 and absf(dy) < 1.5:
		return Vector3.ZERO
	var node := -1
	if f >= 0 and (d2 > DIRECT_RANGE * DIRECT_RANGE or dy > 2.5 or dy < -1.5):
		node = _floor_node[f]
	if node < 0 or _dist[node] <= 0:
		var inv := 1.0 / sqrt(maxf(d2, 0.0001))
		return Vector3(dx * inv, dz * inv, 1.0 if dy > SwarmNav.STEP else 0.0)
	var dir := _flow[node]
	return Vector3(dir.x, dir.y, _flow_up[node])


## Move enemy i one step from p (above floor f): steer on the ground, walk
## (up steps, down slopes, along walls), jump or climb where it wants to go
## up a wall, fall through the air. Returns where it ends up; keeps its new
## velocity.
func _advance(i: int, p: Vector3, f: int, want: Vector3, sep: Vector4, dt: float) -> Vector3:
	var v := _vel[i]
	var grounded := f >= 0 and _climb[i] <= 0.0 and v.y <= 0.0 and p.y <= _floor_y[f] + AIR_EPS
	if grounded:
		v = _steer(p, v, want, sep, dt)
	var moved := _walk(p, v, sep, dt, grounded)
	var flags := int(moved.w)
	var np := Vector3(moved.x, moved.y, moved.z)
	# Walls stop you on the ground; in the air you keep pushing at them.
	if grounded and flags & 1:
		v.x = 0.0
	if grounded and flags & 2:
		v.z = 0.0
	if flags & 3 == 0:
		_climb[i] = 0.0
	elif want.z > 0.0 and (grounded or _climb[i] > 0.0):
		v = _go_up(i, p, f, want, v, grounded)
	if _climb[i] > 0.0:
		_climb[i] -= dt
		np.y += settings.climb_speed * dt
		v.y = 0.0
	elif not (grounded and flags & 4) or v.y > 0.0:
		var vertical := _fall(np, v.y, dt)
		np.y += vertical.x
		v.y = vertical.y
	_vel[i] = v
	return np


## Steer toward `want` at full speed (slower in slow zones), plus the push
## from the neighbors in `sep`, changing velocity by at most settings.accel.
func _steer(p: Vector3, v: Vector3, want: Vector3, sep: Vector4, dt: float) -> Vector3:
	var spd := _speed
	for k in _zones:
		var sx := p.x - _slow[k * 5]
		var sz := p.z - _slow[k * 5 + 1]
		if sx * sx + sz * sz < _slow[k * 5 + 2]:
			spd *= _slow[k * 5 + 3]
	var accel := _accel
	var gx := want.x * spd + sep.x * _push_k - v.x
	var gz := want.y * spd + sep.y * _push_k - v.z
	var g2 := gx * gx + gz * gz
	if g2 > accel * accel:
		var gs := accel / sqrt(g2)
		gx *= gs
		gz *= gs
	return Vector3(v.x + gx, v.y, v.z + gz)


## Step from p by velocity v (plus the overlap fix in sep), as (x, y, z,
## flags): 1 if a wall stopped the x move, 2 if it stopped the z move, 4 if
## it ends standing on a floor. A blocked step slides along whichever axis is
## free.
func _walk(p: Vector3, v: Vector3, sep: Vector4, dt: float, grounded: bool) -> Vector4:
	var nx := clampf(p.x + v.x * dt + sep.z, _bounds.position.x, _bounds.end.x - 0.01)
	var nz := clampf(p.z + v.z * dt + sep.w, _bounds.position.y, _bounds.end.y - 0.01)
	var y := _enter_y(nx, nz, p.y, grounded)
	if y.y >= 0.0:
		return Vector4(nx, y.x, nz, y.y)
	y = _enter_y(nx, p.z, p.y, grounded)
	if y.y >= 0.0:
		return Vector4(nx, y.x, p.z, y.y + 2.0)
	y = _enter_y(p.x, nz, p.y, grounded)
	if y.y >= 0.0:
		return Vector4(p.x, y.x, nz, y.y + 1.0)
	return Vector4(p.x, p.y, p.z, 3.0 + (4.0 if grounded else 0.0))


## Moving to (x, z) from height y, as (new height, 4 if on a floor there else
## 0): up onto a step, down a slope when on the ground, or the same height in
## the air or stepping off a ledge. (y, -1) if a wall is in the way: no floor
## within a step up with room for the body.
func _enter_y(x: float, z: float, y: float, grounded: bool) -> Vector2:
	var cx := floori((x - _grid_x) * 2.0)
	var cz := floori((z - _grid_z) * 2.0)
	if cx < 0 or cz < 0 or cx >= _grid_cols or cz >= _grid_rows:
		return Vector2(y, -1.0)
	var cell := cz * _grid_cols + cx
	var base := cell * SwarmNav.LAYERS
	var f := -1
	for k in _floor_count[cell]:
		if _floor_y[base + k] > y + SwarmNav.STEP:
			break
		f = base + k
	if f < 0:
		return Vector2(y, 0.0 if _floor_count[cell] == 0 else -1.0)
	var fy := _floor_y[f]
	if _ceil_y[f] < maxf(y, fy) + SwarmNav.BODY:
		return Vector2(y, -1.0)
	if _blocker_count > 0 and _blocked(x, z, maxf(y, fy)):
		return Vector2(y, -1.0)
	if fy > y or (grounded and fy >= y - STEP_DOWN):
		return Vector2(fy, 4.0)
	return Vector2(y, 0.0)


## Blocked by a wall it wants to get over: jump it from the ground if low
## enough, else climb it if it can. Returns the new velocity.
func _go_up(i: int, p: Vector3, f: int, want: Vector3, v: Vector3, grounded: bool) -> Vector3:
	var top := nav.ledge(nav.cell_of(p.x + want.x * WALL_PROBE, p.z + want.y * WALL_PROBE), p.y)
	if top < 0 or f < 0 or nav.ceil_y[f] < nav.floor_y[top] + SwarmNav.BODY:
		return v
	var h := nav.floor_y[top] - p.y
	if grounded and h <= settings.jump_height:
		var spd := settings.speed
		return Vector3(want.x * spd, sqrt(2.0 * GRAVITY * (h + 0.4)), want.y * spd)
	if h > settings.climb_height:
		return v
	_climb[i] = CLIMB_HOLD
	return Vector3(want.x, 0.0, want.y)


## Gravity, landing and ceilings for a body at p moving up at vy, as (change
## in height, new vy). On the ground it stays put.
func _fall(p: Vector3, vy: float, dt: float) -> Vector2:
	var f := _floor_under(p.x, p.y, p.z)
	var floor_y := _floor_y[f] if f >= 0 else -SwarmNav.NONE
	if vy <= 0.0 and p.y <= floor_y + AIR_EPS:
		return Vector2(floor_y - p.y, 0.0)
	vy -= GRAVITY * dt
	var y := p.y + vy * dt
	if y <= floor_y:
		return Vector2(floor_y - p.y, 0.0)
	if f >= 0 and y + SwarmNav.BODY > _ceil_y[f]:
		return Vector2(_ceil_y[f] - SwarmNav.BODY - p.y, minf(vy, 0.0))
	return Vector2(y - p.y, vy)


## Face the way it walks, or (dx, dz) toward the goal when standing still.
func _face(i: int, dx: float, dz: float) -> void:
	var v := _vel[i]
	var fx := v.x
	var fz := v.z
	if fx * fx + fz * fz < 0.25:
		fx = dx
		fz = dz
	var fl := sqrt(fx * fx + fz * fz)
	if fl > 0.0001:
		_cos[i] = -fz / fl
		_sin[i] = -fx / fl


## Touching the target (at tp) counts once a second per enemy.
func _check_touch(i: int, p: Vector3, tp: Vector3, can_touch: bool, dt: float) -> void:
	var touch := _touch[i] - dt
	var tx := tp.x - p.x
	var tz := tp.z - p.z
	if can_touch and touch <= 0.0 and tx * tx + tz * tz < _contact_sq and absf(p.y - tp.y) < 1.6:
		if repel_speed > 0.0:
			_repel(i, -tx, -tz)
		else:
			touch = 1.0
			touches += 1
			touched_player.emit()
	_touch[i] = touch


## Diamond Skin: knock enemy i away along (dx, dz) and hurt it. Deaths are
## removed after the group's move (reap), so indices stay put meanwhile.
func _repel(i: int, dx: float, dz: float) -> void:
	_knock(i, dx, dz, sqrt(dx * dx + dz * dz), repel_speed, 3.0)
	_hurt(i, repel_damage)
	repelled.emit(_pos[i])


## True unless the target says it can't be touched (a burrowing wizard).
func _can_touch_target() -> bool:
	var untouchable: Variant = target.get("untouchable")
	return not (untouchable is bool and bool(untouchable))


## How the neighbors of an enemy at p push it: (push x, push z, fix x, fix z).
## The push, from every neighbor closer than `spacing`, steers it away. The
## fix moves it straight out of overlaps closer than MIN_GAP, at most 0.3 m.
## Neighbors more than a body's height above or below don't count.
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
	var push := Vector4.ZERO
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
				if q2 < spacing_sq and q2 > 0.000001 and absf(p.y - q.y) < 1.2:
					var qd := sqrt(q2)
					var fpush := (spacing - qd) / (spacing * qd)
					var fix := (MIN_GAP - qd) * 0.5 / qd if q2 < gap_sq else 0.0
					push += Vector4(qx * fpush, qz * fpush, qx * fix, qz * fix)
	var fix_len := sqrt(push.z * push.z + push.w * push.w)
	if fix_len > 0.3:
		push.z *= 0.3 / fix_len
		push.w *= 0.3 / fix_len
	return push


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

func _take_field() -> void:
	_flow = nav.flow
	_flow_up = nav.flow_up
	_dist = nav.dist


## Rebuild the flow field a slice at a time whenever the goal reaches a new
## node (at most every SwarmNav.FLOW_INTERVAL). Enemies use the last finished
## field meanwhile.
func _step_flow(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var was_busy := nav.busy()
	var done := nav.step(delta, goal_position())
	if not (was_busy or nav.busy() or done):
		return
	_flow_usec += Time.get_ticks_usec() - t0
	if done:
		_take_field()
		flow_ms = lerpf(flow_ms, _flow_usec / 1000.0, 0.3)
		_count_stat("flow", _flow_usec)
		_flow_usec = 0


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
		_hurt(i, amount * (1.0 - 0.5 * d / radius))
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
	_climb[i] = 0.0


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
		_hurt(i, amount)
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
		if nav.enter(nav.cell_of(nx, nz), p.y) != -1:
			_pos[i] = Vector3(nx, p.y, nz)
			_prev[i] = _pos[i]
		if d2 < core2 and dps > 0.0:
			_hurt(i, dps * delta, 0.4)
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
				_hurt(i, amount, 0.35)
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
		if nav.enter(nav.cell_of(ahead.x, ahead.z), p.y) != -1:
			_pos[i] = Vector3(ahead.x, p.y, ahead.z)
			_prev[i] = _pos[i]
		_vel[i] = Vector3(dir.x * push_speed, lift, dir.z * push_speed)
		_climb[i] = 0.0
		_hurt(i, amount, 0.35)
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


## Take `amount` off enemy i's health and flash it. Fire damage (see `fire`)
## on an oiled enemy is multiplied by oil_bonus and washes the oil off.
func _hurt(i: int, amount: float, flash := 1.0) -> void:
	if fire and _oil[i] > 0.0:
		amount *= oil_bonus
		_oil[i] = 0.0
	_hp[i] -= amount
	_flash[i] = maxf(_flash[i], flash)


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
	var had_parasite := _dot_left[i * DOT_KINDS + Dot.PARASITE] > 0.0
	var j := count - 1
	_pos[i] = _pos[j]
	_prev[i] = _prev[j]
	_vel[i] = _vel[j]
	_hp[i] = _hp[j]
	_flash[i] = _flash[j]
	_touch[i] = _touch[j]
	_cos[i] = _cos[j]
	_sin[i] = _sin[j]
	_climb[i] = _climb[j]
	_move_status(i, j)
	count = j
	_hash_dirty = true
	if died:
		kills += 1
		_puff(at)
		enemy_died.emit(at)
		if had_parasite:
			parasite_burst.emit(at)


## Copy enemy j's spell statuses into slot i.
func _move_status(i: int, j: int) -> void:
	_stun[i] = _stun[j]
	_flee[i] = _flee[j]
	_oil[i] = _oil[j]
	_lifted[i] = _lifted[j]
	_held_y[i] = _held_y[j]
	_look[i] = _look[j]
	for k in DOT_KINDS:
		_dot_dps[i * DOT_KINDS + k] = _dot_dps[j * DOT_KINDS + k]
		_dot_left[i * DOT_KINDS + k] = _dot_left[j * DOT_KINDS + k]


# --- Statuses and queries for spells -----------------------------------------------
#
# Spells that do more than damage find enemies with the query_ functions,
# change them by index (hurt, knock, stun, flee, add_dot, oil, lift), then
# call reap() to remove the dead. Indices hold until something is removed.

## Every enemy within `radius` of `center` (bodies 0.6 m up, height counting
## half, as damage_sphere does).
func query_sphere(center: Vector3, radius: float) -> PackedInt32Array:
	if _hash_dirty:
		_build_hash()
	var out := PackedInt32Array()
	var r2 := radius * radius
	for i in _indices_near(center, radius):
		var p := _pos[i]
		var dx := p.x - center.x
		var dz := p.z - center.z
		var dy := (p.y + 0.6 - center.y) * 0.5
		if dx * dx + dz * dz + dy * dy <= r2:
			out.append(i)
	return out


## Every enemy in a flat cone from `origin` along `dir` (only its heading
## counts), out to `reach`, within `half_angle` degrees of its middle and
## 3 m above or below.
func query_cone(origin: Vector3, dir: Vector3, reach: float, half_angle: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var flat := Vector2(dir.x, dir.z).normalized()
	var min_cos := cos(deg_to_rad(half_angle))
	for i in query_sphere(origin, reach + 3.0):
		var p := _pos[i]
		var d := Vector2(p.x - origin.x, p.z - origin.z)
		var dist := d.length()
		if dist > reach or absf(p.y + 0.6 - origin.y) > 3.0:
			continue
		if dist < 0.6 or d.dot(flat) >= min_cos * dist:
			out.append(i)
	return out


## Every enemy within `width` of the segment from `a` to `b`.
func query_segment(a: Vector3, b: Vector3, width: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var ab := b - a
	var len_sq := maxf(ab.length_squared(), 0.0001)
	var w2 := width * width
	for i in count:
		var p := _pos[i] + Vector3.UP * 0.6
		var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		if p.distance_squared_to(a + ab * t) <= w2:
			out.append(i)
	return out


## The enemy whose body is closest to `point` within `radius`, skipping
## `skip`, or -1.
func nearest_index(point: Vector3, radius: float, skip := PackedInt32Array()) -> int:
	var best := radius * radius
	var found := -1
	for i in count:
		var d2 := (_pos[i] + Vector3.UP * 0.6).distance_squared_to(point)
		if d2 < best and not skip.has(i):
			best = d2
			found = i
	return found


## Where enemy i's body is (0.6 m above its feet).
func body_of(i: int) -> Vector3:
	return _pos[i] + Vector3.UP * 0.6


func hurt(i: int, amount: float) -> void:
	_hurt(i, amount)


## Throw enemy i at velocity (x, up, z).
func knock(i: int, velocity: Vector3) -> void:
	_vel[i] = velocity
	_climb[i] = 0.0


## Move enemy i to `to` (same height) if it can stand there.
func shove(i: int, to: Vector3) -> void:
	var p := _pos[i]
	if nav.enter(nav.cell_of(to.x, to.z), p.y) != -1:
		_pos[i] = Vector3(to.x, p.y, to.z)
		_prev[i] = _pos[i]
		_hash_dirty = true


## Stunned or frozen for `seconds`: it stops dead and can't touch you.
func stun(i: int, seconds: float) -> void:
	_stun[i] = maxf(_stun[i], seconds)
	_note_status(seconds)


## Runs straight away from the target for `seconds`, and can't touch it.
func flee(i: int, seconds: float) -> void:
	_flee[i] = maxf(_flee[i], seconds)
	_note_status(seconds)


## Oiled for `seconds` (see `fire`).
func oil(i: int, seconds: float) -> void:
	_oil[i] = maxf(_oil[i], seconds)
	_note_status(seconds)


func is_oiled(i: int) -> bool:
	return _oil[i] > 0.0


func is_stunned(i: int) -> bool:
	return _stun[i] > 0.0


func is_fleeing(i: int) -> bool:
	return _flee[i] > 0.0


## Damage over time: `dps` for `seconds`, in the slot of its kind (Dot). A
## new one of the same kind replaces the old. Burns are Fire damage.
func add_dot(i: int, kind: Dot, dps: float, seconds: float) -> void:
	_dot_dps[i * DOT_KINDS + kind] = dps
	_dot_left[i * DOT_KINDS + kind] = seconds
	_note_status(seconds)


func dot_left(i: int, kind: Dot) -> float:
	return _dot_left[i * DOT_KINDS + kind]


## Crush: hold enemy i `height` above where it is now.
func lift(i: int, height: float) -> void:
	_lifted[i] = 1
	_held_y[i] = _pos[i].y + height
	_vel[i] = Vector3.ZERO


func lifted_count() -> int:
	var n := 0
	for i in count:
		n += _lifted[i]
	return n


## Crush: drop every lifted enemy straight onto the floor under it. Returns
## where each one landed.
func smash() -> PackedVector3Array:
	var landed := PackedVector3Array()
	for i in count:
		if _lifted[i] == 0:
			continue
		_lifted[i] = 0
		var p := _pos[i]
		var f := _floor_under(p.x, p.y, p.z)
		var y := _floor_y[f] if f >= 0 else p.y
		_pos[i] = Vector3(p.x, y, p.z)
		_prev[i] = _pos[i]
		landed.append(_pos[i])
	_hash_dirty = true
	return landed


## Void Form: enemies wander about instead of chasing for `seconds`.
func wander(seconds: float) -> void:
	_wander_left = maxf(_wander_left, seconds)


func is_wandering() -> bool:
	return _wander_left > 0.0


## Throw every enemy standing within `radius` of `center` up at `speed`
## (Geyser). Returns how many.
func launch_up(center: Vector3, radius: float, speed: float) -> int:
	var n := 0
	for i in query_sphere(center, radius):
		var p := _pos[i]
		var f := _floor_under(p.x, p.y, p.z)
		if f >= 0 and p.y <= _floor_y[f] + 0.15 and _vel[i].y <= 0.0:
			_vel[i] = Vector3(_vel[i].x, speed, _vel[i].z)
			_climb[i] = 0.0
			n += 1
	return n


## Remove every enemy at or below zero health. Returns how many.
func reap() -> int:
	var dead := PackedInt32Array()
	for i in count:
		if _hp[i] <= 0.0:
			dead.append(i)
	_remove_all(dead)
	return dead.size()


## A wall enemies can't walk through: from `a` to `b` on the ground, `thick`
## meters thick and `height` tall, for `seconds` (Obsidian Wall).
func add_blocker(a: Vector3, b: Vector3, thick: float, height: float, seconds: float) -> void:
	var mid := (a + b) * 0.5
	var along := Vector2(b.x - a.x, b.z - a.z)
	var half_len := along.length() * 0.5
	along = along.normalized()
	_blockers.append_array(PackedFloat32Array([mid.x, mid.z, along.x, along.y,
		half_len + RADIUS, thick * 0.5 + RADIUS, mid.y + height, seconds]))
	_blocker_count += 1


func blocker_count() -> int:
	return _blocker_count


func _tick_blockers(delta: float) -> void:
	for k in range(_blocker_count - 1, -1, -1):
		_blockers[k * 8 + 7] -= delta
		if _blockers[k * 8 + 7] <= 0.0:
			for n in 8:
				_blockers.remove_at(k * 8)
			_blocker_count -= 1


## True if a body standing at (x, y, z) would be inside a blocker.
func _blocked(x: float, z: float, y: float) -> bool:
	for k in _blocker_count:
		var o := k * 8
		var dx := x - _blockers[o]
		var dz := z - _blockers[o + 1]
		var along := dx * _blockers[o + 2] + dz * _blockers[o + 3]
		var across := -dx * _blockers[o + 3] + dz * _blockers[o + 2]
		if absf(along) < _blockers[o + 4] and absf(across) < _blockers[o + 5] and y < _blockers[o + 6]:
			return true
	return false


func _note_status(seconds: float) -> void:
	_status_until = maxf(_status_until, _clock + seconds)


## Count down stuns, flees, oil and damage over time, and deal the damage.
## Skipped while nothing is running.
func _tick_status(delta: float) -> void:
	_clock += delta
	if _clock > _status_until + delta:
		return
	for i in count:
		_stun[i] = maxf(_stun[i] - delta, 0.0)
		_flee[i] = maxf(_flee[i] - delta, 0.0)
		_oil[i] = maxf(_oil[i] - delta, 0.0)
		_tick_dots(i, delta)
		_look[i] = _look_of(i)
	reap()


func _tick_dots(i: int, delta: float) -> void:
	for k in DOT_KINDS:
		var o := i * DOT_KINDS + k
		if _dot_left[o] <= 0.0:
			continue
		_dot_left[o] = maxf(_dot_left[o] - delta, 0.0)
		fire = k == Dot.BURN
		_hurt(i, _dot_dps[o] * delta, 0.3)
		fire = false


func _look_of(i: int) -> int:
	if _stun[i] > 0.0:
		return 1
	if _flee[i] > 0.0:
		return 2
	if _dot_left[i * DOT_KINDS + Dot.PARASITE] > 0.0:
		return 6
	if _dot_left[i * DOT_KINDS + Dot.BURN] > 0.0:
		return 5
	if _dot_left[i * DOT_KINDS + Dot.POISON] > 0.0:
		return 4
	return 3 if _oil[i] > 0.0 else 0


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
	var looks := LOOK_COLORS
	for i in count:
		var base := looks[_look[i]]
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
