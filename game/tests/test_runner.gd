extends Node
## Headless movement tests. Each test builds a tiny arena, drives the wizard
## with scripted input one physics tick at a time, and checks the outcome.
##
## Run from the repo root:
##   godot --headless --path game --fixed-fps 120 res://tests/test_runner.tscn
## Add -- --only=wall to run tests whose name contains "wall".

const PLAYER_SCENE := preload("res://player/player.tscn")
const TICK := 1.0 / 120.0

var world: Node3D
var player: Player
var input: ScriptedInput
var s: MovementSettings
var _failures: Array[String] = []
var _passed := 0
var _current := ""


func _ready() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var tests: Array[Callable] = [
		test_run_speed, test_sprint_speed, test_jump_height, test_double_jump,
		test_coyote_time, test_jump_buffer, test_bunny_hop_keeps_momentum,
		test_wall_run, test_wall_jump, test_same_wall_blocked, test_wall_run_chain,
		test_blink_distance, test_blink_stops_at_wall, test_blink_recharge, test_blink_upward,
		test_mantle, test_vault, test_step_up, test_slide, test_slide_downhill,
		test_slide_jump_keeps_speed, test_crouch_under_ceiling, test_fuzz_no_escape,
	]
	for t in tests:
		_current = t.get_method()
		if only != "" and not _current.contains(only):
			continue
		_setup()
		await _tick(2)
		var before := _failures.size()
		await t.call()
		if _failures.size() == before:
			_passed += 1
			print("  PASS  ", _current)
		_teardown()
		await _tick(1)
	print("\n%d passed, %d failed" % [_passed, _failures.size()])
	for f in _failures:
		print("  FAIL  ", f)
	get_tree().quit(1 if _failures.size() > 0 else 0)


# --- Harness ------------------------------------------------------------------

func _setup() -> void:
	world = Node3D.new()
	add_child(world)
	input = ScriptedInput.new()
	player = PLAYER_SCENE.instantiate()
	player.settings = MovementSettings.new() # fresh defaults, untouched by tuning
	s = player.settings
	player.input_provider = input.next_frame
	world.add_child(player)


func _teardown() -> void:
	world.queue_free()
	world = null
	player = null


func _tick(n: int = 1) -> void:
	for i in n:
		await get_tree().physics_frame


func _seconds(t: float) -> void:
	await _tick(roundi(t / TICK))


func _box(center: Vector3, size: Vector3, rot_x_deg: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	body.rotation.x = deg_to_rad(rot_x_deg)
	world.add_child(body)
	return body


func _floor(y: float = 0.0, size: float = 200.0) -> void:
	_box(Vector3(0, y - 0.5, 0), Vector3(size, 1, size))


func _place(pos: Vector3, yaw_deg: float = 0.0) -> void:
	input.yaw = deg_to_rad(yaw_deg)
	player.teleport(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos))


func _settle() -> void:
	await _tick(12)


func check(condition: bool, message: String) -> bool:
	if not condition:
		_failures.append("%s: %s" % [_current, message])
	return condition


func near(value: float, expected: float, tolerance: float, label: String) -> bool:
	return check(absf(value - expected) <= tolerance, "%s = %.3f, expected %.3f ± %.3f" % [label, value, expected, tolerance])


func hspeed() -> float:
	return player.horizontal_velocity().length()


# --- Ground and air -------------------------------------------------------------

func test_run_speed() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	await _seconds(0.12)
	check(hspeed() > s.run_speed * 0.9, "should reach 90%% of run speed in 0.12 s, got %.2f" % hspeed())
	await _seconds(0.5)
	near(hspeed(), s.run_speed, 0.05, "run speed")
	check(player.state == Player.State.GROUND, "should be grounded")
	input.move = Vector2.ZERO
	await _seconds(0.25)
	check(hspeed() < 0.05, "should stop within 0.25 s, got %.2f" % hspeed())


func test_sprint_speed() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.6)
	near(hspeed(), s.sprint_speed, 0.05, "sprint speed")
	input.move = Vector2(1, 0) # sideways input can't sprint
	await _seconds(0.6)
	near(hspeed(), s.run_speed, 0.3, "strafe speed while holding sprint")


func test_jump_height() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var start_y := player.global_position.y
	input.press(&"jump")
	var peak := start_y
	for i in 90:
		await _tick()
		peak = maxf(peak, player.global_position.y)
	near(peak - start_y, s.jump_height, 0.06, "jump apex")
	check(player.state == Player.State.GROUND, "should land again")


func test_double_jump() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.press(&"jump")
	await _seconds(0.3)
	check(player.air_jumps_left == 1, "air jump should still be available")
	input.move = Vector2(1, 0) # redirect sideways
	input.press(&"jump")
	await _tick()
	check(player.air_jumps_left == 0, "air jump should be spent")
	var lateral := player.velocity.dot(player.global_basis.x)
	check(lateral > s.air_speed * 0.6, "double jump should redirect toward input, lateral speed %.2f" % lateral)
	var peak := 0.0
	input.press(&"jump") # no jumps left: must do nothing
	var vy_before := player.velocity.y
	await _tick()
	check(player.velocity.y <= vy_before, "a third jump must not fire")
	for i in 120:
		await _tick()
		peak = maxf(peak, player.global_position.y)
	check(peak > s.jump_height + s.double_jump_height * 0.85, "double jump apex %.2f too low" % peak)


func test_coyote_time() -> void:
	_box(Vector3(0, -0.5, -5), Vector3(4, 1, 10)) # platform ends at z = -10
	_floor(-6.0)
	_place(Vector3(0, 0, -7))
	await _settle()
	input.move = Vector2(0, 1)
	while player.state == Player.State.GROUND:
		await _tick()
	await _seconds(0.07)
	input.press(&"jump")
	await _tick()
	check(player.velocity.y > 5.0, "coyote jump should fire, vy %.2f" % player.velocity.y)
	check(player.air_jumps_left == 1, "coyote jump must not use the air jump")


func test_jump_buffer() -> void:
	_floor()
	_place(Vector3(0, 3, 0))
	# Lambdas capture locals by value, so shared state lives in a dictionary.
	var rec := {"tick": 0, "landed": -1, "jumped": -1}
	player.landed.connect(func(_v: float) -> void: rec["landed"] = rec["tick"])
	player.jumped.connect(func(kind: StringName) -> void:
		if kind == &"ground":
			rec["jumped"] = rec["tick"])
	# Press jump ~0.08 s before touching down (fall from 3 m takes ~0.46 s).
	while player.global_position.y > 0.75:
		await _tick()
		rec["tick"] += 1
	input.press(&"jump")
	for i in 60:
		await _tick()
		rec["tick"] += 1
	var landed_tick: int = rec["landed"]
	var jumped_tick: int = rec["jumped"]
	check(landed_tick >= 0, "should have landed")
	check(jumped_tick >= 0 and jumped_tick - landed_tick <= 1, "buffered jump should fire on landing (landed %d, jumped %d)" % [landed_tick, jumped_tick])


func test_bunny_hop_keeps_momentum() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.press(&"blink")
	await _seconds(0.2)
	var after_blink := hspeed()
	check(after_blink > s.sprint_speed, "blink should leave you fast, got %.2f" % after_blink)
	var rec := {"hops": 0}
	player.jumped.connect(func(kind: StringName) -> void:
		if kind == &"ground":
			rec["hops"] += 1)
	input.press(&"jump")
	for i in 240:
		await _tick()
		if player.global_position.y < 0.6 and player.velocity.y < 0.0:
			input.press(&"jump") # mash jump just before each landing
	check(int(rec["hops"]) >= 3, "should have chained ground hops, got %d" % rec["hops"])
	check(player.air_jumps_left == 1, "pressing early must not burn the double jump")
	check(hspeed() > after_blink - 0.5, "buffered hops should keep momentum: %.2f -> %.2f" % [after_blink, hspeed()])


# --- Wall run -------------------------------------------------------------------

## A long wall on the right: its face is the plane x = 1.6.
func _wall_arena() -> void:
	_floor()
	_box(Vector3(2.1, 4, -30), Vector3(1, 8, 70))


func _start_wall_run() -> bool:
	_place(Vector3(0, 0, 0))
	await _settle()
	input.move = Vector2(0.35, 1) # forward, drifting toward the wall
	input.sprint = true
	await _seconds(0.35)
	input.press(&"jump")
	for i in 60:
		await _tick()
		if player.state == Player.State.WALL_RUN:
			return true
	return false


func test_wall_run() -> void:
	_wall_arena()
	var started := await _start_wall_run()
	if not check(started, "wall run should start"):
		return
	check(player.wall_side() == 1, "wall should be on the right")
	var start_y := player.global_position.y
	var min_y := start_y
	var max_y := start_y
	var duration := 0.0
	while player.state == Player.State.WALL_RUN and duration < 5.0:
		await _tick()
		duration += TICK
		min_y = minf(min_y, player.global_position.y)
		max_y = maxf(max_y, player.global_position.y)
	check(duration > s.wallrun_duration * 0.8, "wall run lasted only %.2f s" % duration)
	check(max_y - start_y < 1.3, "wall run should not climb much, rose %.2f m" % (max_y - start_y))
	check(start_y - min_y < 1.6, "wall run should hold height, sank %.2f m" % (start_y - min_y))
	check(hspeed() > s.wallrun_speed * 0.75, "should keep wall run speed, got %.2f" % hspeed())


func test_wall_jump() -> void:
	_wall_arena()
	if not check(await _start_wall_run(), "wall run should start"):
		return
	await _seconds(0.3)
	input.press(&"jump")
	await _tick()
	check(player.state == Player.State.AIR, "wall jump should launch into the air")
	check(player.velocity.x < -s.walljump_push * 0.6, "should push away from the wall, vx %.2f" % player.velocity.x)
	check(player.velocity.y > s.walljump_up * 0.9, "should launch upward, vy %.2f" % player.velocity.y)
	check(player.air_jumps_left == 1, "wall run should refill the air jump")


func test_same_wall_blocked() -> void:
	_wall_arena()
	if not check(await _start_wall_run(), "wall run should start"):
		return
	input.press(&"jump")
	await _seconds(0.25)
	input.move = Vector2(1, 1) # steer straight back into the same wall
	var reattached := false
	for i in 120:
		await _tick()
		if player.state == Player.State.WALL_RUN:
			reattached = true
		if player.state == Player.State.GROUND:
			break
	check(not reattached, "must not wall run the same wall again before landing")


func test_wall_run_chain() -> void:
	_floor()
	_box(Vector3(3.5, 5, -40), Vector3(1, 10, 90)) # right wall, face at x = 3
	_box(Vector3(-3.5, 5, -40), Vector3(1, 10, 90)) # left wall, face at x = -3
	_place(Vector3(1.0, 0, 0))
	await _settle()
	input.move = Vector2(0.3, 1)
	input.sprint = true
	await _seconds(0.3)
	input.press(&"jump")
	var runs := 0
	var was_running := false
	for i in 600:
		await _tick()
		var running := player.state == Player.State.WALL_RUN
		if running and not was_running:
			runs += 1
			input.move = Vector2(0.0, 1)
		if running and player.state_time > 0.45:
			input.press(&"jump") # kick off toward the opposite wall
			input.move = Vector2(-0.6 * player.wall_side(), 1)
		was_running = running
		if player.state == Player.State.GROUND:
			break
	check(runs >= 3, "should chain at least 3 wall runs across the corridor, got %d" % runs)


# --- Blink ----------------------------------------------------------------------

func test_blink_distance() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var start := player.global_position
	var rec := {"end": Vector3.ZERO, "ended": false, "speed": 0.0}
	player.blink_ended.connect(func() -> void:
		rec["end"] = player.global_position
		rec["speed"] = player.velocity.length()
		rec["ended"] = true)
	input.press(&"blink")
	await _tick(2)
	check(player.state == Player.State.BLINK, "should be blinking")
	await _seconds(s.blink_duration + 0.05)
	if not check(rec["ended"], "blink should have ended"):
		return
	var traveled: Vector3 = rec["end"] - start
	near(-traveled.z, s.blink_distance, 0.05, "blink distance")
	near(absf(traveled.x) + absf(traveled.y), 0.0, 0.05, "blink drift")
	check(player.blink_charges < s.blink_charges - 0.8, "a charge should be spent, have %.2f" % player.blink_charges)
	near(rec["speed"], s.blink_exit_speed, 0.05, "blink exit speed")


func test_blink_stops_at_wall() -> void:
	_floor()
	_box(Vector3(0, 3, -4.5), Vector3(10, 6, 1)) # wall face at z = -4
	_place(Vector3.ZERO)
	await _settle()
	input.press(&"blink")
	await _seconds(0.3)
	check(player.global_position.z > -4.0 + Player.RADIUS - 0.05, "blink must not pass through walls, z = %.2f" % player.global_position.z)
	check(player.state != Player.State.BLINK, "blink should end when blocked")


func test_blink_recharge() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.press(&"blink")
	await _seconds(s.blink_cooldown + 0.05)
	input.press(&"blink")
	await _seconds(s.blink_cooldown + 0.05)
	check(player.blink_charges < 1.0, "two blinks should drain both charges, have %.2f" % player.blink_charges)
	input.press(&"blink")
	await _tick(2)
	check(player.state != Player.State.BLINK, "no charges: blink must not fire")
	await _seconds(s.blink_recharge_time)
	check(player.can_blink(), "a charge should be back after %.1f s" % s.blink_recharge_time)


func test_blink_upward() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.press(&"jump")
	await _seconds(0.1)
	input.pitch = deg_to_rad(60.0) # looking up past the clamp
	input.press(&"blink")
	await _seconds(s.blink_duration + 0.03)
	var up := player.global_position.y
	var expected_min := sin(deg_to_rad(s.blink_max_up_angle)) * s.blink_distance * 0.85
	check(up > expected_min, "upward blink should gain height, at %.2f m" % up)


# --- Mantle, vault, step ----------------------------------------------------------

func test_mantle() -> void:
	_floor()
	_box(Vector3(0, 1.0, -12), Vector3(6, 2.0, 20)) # 2 m ledge, face at z = -2
	_place(Vector3(0, 0, 1))
	await _settle()
	input.move = Vector2(0, 1)
	await _seconds(0.25)
	input.press(&"jump")
	var rec := {"mantled": false}
	player.mantle_started.connect(func(_h: float) -> void: rec["mantled"] = true)
	await _seconds(1.0)
	check(rec["mantled"], "should mantle the 2 m ledge")
	check(player.global_position.y > 1.9, "should end on top of the ledge, y = %.2f" % player.global_position.y)


func test_vault() -> void:
	_floor()
	_box(Vector3(0, 0.5, -14), Vector3(6, 1.0, 20)) # 1 m block, face at z = -4
	_place(Vector3(0, 0, 2))
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(1.2)
	check(player.global_position.y > 0.9, "should vault onto the 1 m block without jumping, y = %.2f" % player.global_position.y)
	check(hspeed() > s.run_speed * 0.8, "vault should keep most of the speed, got %.2f" % hspeed())


func test_step_up() -> void:
	_floor()
	_box(Vector3(0, 0.15, -10), Vector3(6, 0.3, 10)) # 30 cm curb, face at z = -5
	_place(Vector3(0, 0, 0))
	await _settle()
	input.move = Vector2(0, 1)
	var min_speed := 99.0
	await _seconds(0.3)
	for i in 72:
		await _tick()
		min_speed = minf(min_speed, hspeed())
	check(player.global_position.y > 0.25, "should step onto the curb, y = %.2f" % player.global_position.y)
	check(min_speed > s.run_speed * 0.8, "stepping should not stop you, min speed %.2f" % min_speed)


# --- Slide ------------------------------------------------------------------------

func test_slide() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.5)
	input.crouch = true
	await _tick(2)
	check(player.state == Player.State.SLIDE, "crouch while sprinting should slide")
	check(player.crouched, "sliding should lower the capsule")
	near(hspeed(), minf(s.sprint_speed + s.slide_boost, s.slide_boost_max_speed), 0.3, "slide boost speed")
	await _seconds(3.0)
	check(player.state == Player.State.GROUND, "slide should end on flat ground")
	input.crouch = false
	await _tick(4)
	check(not player.crouched, "should stand up after releasing crouch")


func test_slide_downhill() -> void:
	_floor(-30.0)
	# 20 degree slope going down toward -z; its surface is at y ~ 1.6 where we start.
	_box(Vector3(0, -8, -25), Vector3(8, 1, 60), -20.0)
	_place(Vector3(0, 2.2, 0))
	await _seconds(0.6)
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.4)
	input.crouch = true
	await _tick(3)
	var speed_start := hspeed()
	check(player.state == Player.State.SLIDE, "should be sliding on the slope")
	await _seconds(1.0)
	check(hspeed() > speed_start + 2.0, "slope should accelerate a slide: %.2f -> %.2f" % [speed_start, hspeed()])


func test_slide_jump_keeps_speed() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.5)
	input.crouch = true
	await _tick(3)
	var slide_speed := hspeed()
	input.press(&"jump")
	await _tick(2)
	check(player.state == Player.State.AIR, "slide jump should leave the ground")
	check(hspeed() > slide_speed - 0.3, "slide jump should keep slide speed: %.2f -> %.2f" % [slide_speed, hspeed()])


func test_crouch_under_ceiling() -> void:
	_floor()
	_box(Vector3(0, 2.2, -12), Vector3(6, 2, 10)) # underside at y = 1.2, from z = -7 to -17
	_place(Vector3(0, 0, 0))
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.4)
	input.crouch = true
	await _seconds(0.7)
	input.crouch = false # let go while under the slab
	await _tick(3)
	check(player.crouched, "must stay crouched while a ceiling is overhead")
	await _seconds(3.0)
	check(player.global_position.z < -17.5, "should crawl out the far side, z = %.2f" % player.global_position.z)
	check(not player.crouched, "should stand once clear")


# --- Robustness -----------------------------------------------------------------

func test_fuzz_no_escape() -> void:
	# A closed room full of obstacles; random inputs must never leave it.
	_floor()
	_box(Vector3(0, 10, -20.5), Vector3(42, 20, 1))
	_box(Vector3(0, 10, 20.5), Vector3(42, 20, 1))
	_box(Vector3(-20.5, 10, 0), Vector3(1, 20, 42))
	_box(Vector3(20.5, 10, 0), Vector3(1, 20, 42))
	_box(Vector3(0, 20.5, 0), Vector3(42, 1, 42))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in 18:
		var size := Vector3(rng.randf_range(1, 6), rng.randf_range(0.3, 5), rng.randf_range(1, 6))
		_box(Vector3(rng.randf_range(-15, 15), size.y * 0.5, rng.randf_range(-15, 15)), size)
	_place(Vector3(0, 1, 18))
	await _settle()
	var escaped := false
	var bad := false
	for i in 3600:
		if i % 20 == 0:
			input.move = Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1))
			input.yaw += rng.randf_range(-1.2, 1.2)
			input.pitch = rng.randf_range(-0.8, 0.9)
			input.sprint = rng.randf() < 0.6
			input.crouch = rng.randf() < 0.2
		if rng.randf() < 0.04:
			input.press(&"jump")
		if rng.randf() < 0.02:
			input.press(&"blink")
		await _tick()
		var p := player.global_position
		if not p.is_finite() or not player.velocity.is_finite():
			bad = true
			break
		if absf(p.x) > 20.2 or absf(p.z) > 20.2 or p.y < -0.5 or p.y > 20.2:
			escaped = true
			break
	check(not bad, "position or velocity became NaN/inf")
	check(not escaped, "wizard escaped the room at %s" % player.global_position)
