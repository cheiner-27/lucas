extends Node
## Headless movement, spell and swarm tests. Movement tests build a tiny
## arena, drive the wizard with scripted input one physics tick at a time, and
## check the outcome. Spell tests check the spell table and feed the crafter
## synthetic input events. Swarm tests put enemies in exact spots and check
## how they move and what spells do to them.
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
var sp: SpellSettings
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
		test_air_forward_adds_nothing, test_air_strafing_gains_speed, test_kicker_launches, test_surf_ramp,
		test_surf_hard_landing_sticks,
		test_wall_run, test_wall_jump, test_same_wall_blocked, test_wall_run_chain,
		test_blink_distance, test_blink_stops_at_wall, test_blink_recharge, test_blink_upward,
		test_mantle, test_vault, test_mantle_pays_for_the_climb, test_mantle_after_wall_bump,
		test_step_up, test_slide, test_slide_downhill,
		test_slide_jump_keeps_speed, test_slide_glides_before_friction,
		test_landing_slide_keeps_speed, test_landing_slide_is_boosted,
		test_crouch_under_ceiling, test_fuzz_no_escape,
		test_spell_table, test_spell_codes_ignore_order, test_spell_every_kit_is_playable,
		test_spell_menu_first, test_spell_radial, test_spell_keys_always_live, test_spell_aimed_needs_target,
		test_spell_crafter_resets, test_spell_bindings, test_spell_rebinding, test_spell_request_reaches_player,
		test_spell_two_hands, test_spell_hotbar,
		test_tether_pulls_to_anchor, test_tether_jump_release_keeps_speed, test_tether_out_of_range,
		test_eclipse_step_to_floor, test_eclipse_step_onto_ledge, test_eclipse_step_never_inside_walls,
		test_spell_stays_in_hand, test_quake_on_ground, test_quake_slam_from_air,
		test_swarm_goes_around_walls, test_swarm_keeps_spacing, test_swarm_damage,
		test_swarm_jumps_low_wall, test_swarm_climbs_to_you, test_swarm_drops_off_ledge, test_swarm_finds_way_down,
		test_health_hits_and_breaks, test_run_stages,
		test_fireball_hits_swarm, test_sunlance_pierces_a_line, test_quake_blast_hits_swarm, test_black_hole_pulls_swarm,
		test_updraft_throws_you_up, test_blast_jump_throws_and_hurts, test_steam_jet_flies_and_scalds,
		test_meteor_dive_lands_on_target, test_stone_spring_launches_and_leaves_a_pillar, test_burrow_travels_untouchable,
		test_flash_step_cuts_through, test_tidal_wave_carries_enemies, test_quagmire_slows_enemies,
		test_undertow_drags_and_hurts, test_crystal_sentry_shoots_nearest, test_radiant_aura_burns_and_grows,
		test_kindled_souls_chain, test_slipstream_keeps_slide_speed, test_mirage_extra_blink_and_decoy,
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
	player.spell_settings = SpellSettings.new()
	s = player.settings
	sp = player.spell_settings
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
	check(lateral > s.double_jump_speed * 0.6, "double jump should redirect toward input, lateral speed %.2f" % lateral)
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


func test_air_forward_adds_nothing() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	# From a standstill, holding forward in the air barely moves you.
	input.move = Vector2(0, 1)
	input.press(&"jump")
	await _seconds(0.5)
	check(not player.is_on_floor(), "should still be in the air")
	check(hspeed() <= s.air_strafe_cap + 0.01, "forward from a standstill should stop at %.2f m/s, got %.2f" % [s.air_strafe_cap, hspeed()])
	await _seconds(1.0)
	# Already running: forward in the air neither adds nor takes speed.
	var running := hspeed()
	input.press(&"jump")
	await _seconds(0.3)
	near(hspeed(), running, 0.05, "speed at the top of a running jump")


func test_air_strafing_gains_speed() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	await _seconds(0.5)
	var start := hspeed()
	# Hold strafe right and keep facing along your motion, as turning the
	# mouse with the strafe does, hopping again on each landing.
	input.move = Vector2(1, 0)
	input.press(&"jump")
	var hops := {"n": 0}
	player.jumped.connect(func(_kind: StringName) -> void: hops["n"] += 1)
	for i in 360:
		var v := player.horizontal_velocity()
		input.yaw = atan2(-v.x, -v.z)
		if player.velocity.y < 0.0 and player.global_position.y < 0.3:
			input.press(&"jump")
		await _tick()
	check(int(hops["n"]) >= 4, "should have kept hopping, got %d jumps" % hops["n"])
	check(hspeed() > start + 4.0, "strafing should build speed: %.2f -> %.2f m/s" % [start, hspeed()])


func test_kicker_launches() -> void:
	_floor()
	_box(Vector3(0, 2.0, -10), Vector3(4, 0.5, 10), 25.0) # 25° up toward -z, lip at y 4.3
	_place(Vector3(0, 0, 2))
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	var lip := 2.0 + 5.0 * sin(deg_to_rad(25.0)) + 0.25 * cos(deg_to_rad(25.0))
	var top := 0.0
	for i in roundi(2.5 / TICK):
		await _tick()
		top = maxf(top, player.global_position.y)
	check(top > lip + 0.4, "running off the top of a kicker should launch you: peak %.2f m, lip %.2f m" % [top, lip])


## A surf ramp: a ridge along z at x = 0, height 20, with faces sloping
## `angle` degrees down to either side.
func _surf_ramp(angle: float) -> void:
	var w := 12.0
	var h := w * tan(deg_to_rad(angle))
	var pts := PackedVector3Array()
	for z: float in [20.0, -300.0]:
		pts.append_array([Vector3(0, 20, z), Vector3(w, 20 - h, z), Vector3(-w, 20 - h, z)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.add_child(col)
	world.add_child(body)


## Drop onto the ramp's right face 3 m from the ridge, moving along it at
## 15 m/s with `strafe` held, and fly for `seconds`.
func _surf(strafe: float, seconds: float) -> void:
	var y := 20.0 - 3.0 * tan(deg_to_rad(60.0)) + 0.6
	_place(Vector3(3, y, 0))
	await _tick()
	player.velocity = Vector3(0, 0, -15)
	input.move = Vector2(strafe, 0)
	await _seconds(seconds)


func test_surf_ramp() -> void:
	_surf_ramp(60.0)
	var face_y := 20.0 - 3.0 * tan(deg_to_rad(60.0))
	await _surf(-1.0, 2.0) # strafe left, into the ramp
	var p := player.global_position
	check(p.z < -25.0, "should travel along the ramp, got to z %.1f" % p.z)
	check(absf(p.x - 3.0) < 1.5 and absf(p.y - face_y) < 2.0, "strafing into the ramp should hold you on it, at (%.1f, %.1f)" % [p.x, p.y])
	check(hspeed() > 14.0, "surfing should keep its speed, %.2f m/s" % hspeed())
	await _surf(0.0, 1.0) # let go: slide down the face and off it
	check(player.global_position.x > 7.0, "letting go should slide you off the side, x %.1f" % player.global_position.x)
	check(hspeed() > 18.0, "the slope should turn the fall into speed, %.2f m/s" % hspeed())


## Surf grip: landing hard on a face while holding into it still sticks.
func test_surf_hard_landing_sticks() -> void:
	_surf_ramp(60.0)
	var y := 20.0 - 3.0 * tan(deg_to_rad(60.0)) + 0.6
	_place(Vector3(3, y, 0))
	await _tick()
	player.velocity = Vector3(0, -25, -12)
	input.move = Vector2(-1, 0)
	await _seconds(1.0)
	var x := player.global_position.x
	check(x < 7.0, "holding into the ramp should catch a hard landing, slid to x %.1f" % x)
	check(player.state == Player.State.AIR, "should still be surfing, %s" % player.state_name())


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


## Sprint at a 2.2 m ledge (face at z = -2) and jump when the face is
## `jump_from` meters ahead. Returns the mantle's height, the speed going in,
## the rising speed at the grab and the speed coming out.
func _mantle_run(jump_from: float) -> Dictionary:
	_place(Vector3(0, 0, 16))
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	var out := {"height": -1.0, "approach": 0.0, "rising": 0.0, "exit": -1.0}
	player.mantle_started.connect(func(h: float) -> void: out["height"] = h, CONNECT_ONE_SHOT)
	var jumped := false
	var last_speed := 0.0
	var rising := 0.0
	for i in 400:
		var vy := player.velocity.y
		if not jumped and player.global_position.z < -2.0 + jump_from:
			input.press(&"jump")
			jumped = true
			vy = _jump_speed() # the jump starts on this tick
		var was_mantling := player.state == Player.State.MANTLE
		if not was_mantling:
			last_speed = hspeed()
			rising = maxf(vy - s.gravity * TICK, 0.0) # what a grab on this tick sees, after gravity
		await _tick()
		if player.state == Player.State.MANTLE and not was_mantling:
			out["approach"] = last_speed
			out["rising"] = rising
		if was_mantling and player.state != Player.State.MANTLE:
			out["exit"] = hspeed()
			break
	input.move = Vector2.ZERO
	input.sprint = false
	return out


func _jump_speed() -> float:
	return sqrt(2.0 * s.gravity * s.jump_height)


## The speed a mantle should hand back: rising speed pays for the climb first,
## the rest comes out of the speed going in.
func _mantle_exit(approach: float, rising: float, height: float) -> float:
	var cost := maxf(2.0 * s.gravity * height * s.mantle_climb_cost - rising * rising, 0.0)
	return sqrt(maxf(approach * approach - cost, 0.0))


func test_mantle_pays_for_the_climb() -> void:
	_floor()
	_box(Vector3(0, 1.1, -12), Vector3(6, 2.2, 20))
	var rising: Dictionary = await _mantle_run(1.6) # grabs on the way up
	var top: Dictionary = await _mantle_run(4.6) # reaches the lip near the top of the jump
	var falling: Dictionary = await _mantle_run(7.0) # jumped too early: grabs on the way down
	for run: Dictionary in [rising, top, falling]:
		if not check(float(run["exit"]) >= 0.0, "should have mantled: %s" % run):
			return
		var expected := _mantle_exit(float(run["approach"]), float(run["rising"]), float(run["height"]))
		near(float(run["exit"]), expected, 0.15, "exit speed after climbing %.2f m from %.2f m/s, rising at %.2f m/s" % [
			run["height"], run["approach"], run["rising"]])
	check(float(rising["rising"]) > 1.0, "the late jump should still be rising at the grab: %s" % rising)
	check(float(rising["exit"]) > s.sprint_speed * 0.8, "jumping into the ledge should keep most of the speed, got %.2f m/s" % rising["exit"])
	check(float(top["exit"]) > s.sprint_speed * 0.8, "a jump that reaches the lip should keep most of the speed, got %.2f m/s" % top["exit"])
	check(float(falling["exit"]) < float(top["exit"]) - 0.5, "grabbing on the way down should cost more: %.2f vs %.2f m/s" % [falling["exit"], top["exit"]])


func test_mantle_after_wall_bump() -> void:
	_floor()
	_box(Vector3(0, 1.1, -12), Vector3(6, 2.2, 20)) # too tall to vault
	_place(Vector3(0, 0, 10))
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	for i in 360:
		await _tick()
		if i > 60 and hspeed() < 1.0:
			break # ran into the wall
	check(player.global_position.z > -1.7, "should be stopped at the wall, z = %.2f" % player.global_position.z)
	var rec := {"h": -1.0, "exit": -1.0}
	player.mantle_started.connect(func(h: float) -> void: rec["h"] = h)
	input.press(&"jump")
	var vy := _jump_speed() # the jump starts on the next tick
	var rising := 0.0
	var mantling := false
	for i in 120:
		if not mantling:
			rising = maxf(vy - s.gravity * TICK, 0.0)
		await _tick()
		vy = player.velocity.y
		if player.state == Player.State.MANTLE:
			mantling = true
		elif mantling:
			rec["exit"] = hspeed() # the speed the mantle hands back, before running on
			break
	if not check(float(rec["exit"]) >= 0.0, "jumping at the wall should mantle"):
		return
	near(float(rec["exit"]), _mantle_exit(s.sprint_speed, rising, float(rec["h"])), 0.5,
		"exit speed, paid from the speed the wall took")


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
	# It glides without friction first, then friction slows it to the end speed.
	await _seconds(s.slide_glide_time + (hspeed() - s.slide_end_speed) / s.slide_friction + 0.3)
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


## No friction for slide_glide_time after a slide starts, then it slows as usual.
func test_slide_glides_before_friction() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.5)
	input.crouch = true
	await _tick(2)
	var start := hspeed()
	await _seconds(s.slide_glide_time - 0.1)
	check(player.state == Player.State.SLIDE, "should still be sliding")
	near(hspeed(), start, 0.05, "speed through the glide")
	await _seconds(0.5) # about 0.4 s of friction
	near(hspeed(), start - s.slide_friction * 0.4, 0.2, "speed once friction starts")


## Crouch within slide_land_window of landing and the slide starts from the
## speed you landed with, not what the ground has bled off since.
func test_landing_slide_keeps_speed() -> void:
	_floor()
	_place(Vector3(0, 1.5, 0))
	input.move = Vector2(0, 1)
	input.sprint = true
	player.velocity = Vector3(0, 0, -18.0) # flying in fast, above the boost's cap
	for i in 120:
		await _tick()
		if player.state == Player.State.GROUND:
			break
	var landed := hspeed()
	await _seconds(s.slide_land_window * 0.6)
	var before := hspeed()
	input.crouch = true
	await _tick()
	check(player.state == Player.State.SLIDE, "crouching just after landing should slide")
	check(before < landed - 0.4, "the ground should have bled speed first: %.2f -> %.2f" % [landed, before])
	near(hspeed(), landed, 0.1, "the slide should start from the landing speed")


## A landing slide gets the boost even inside the boost's cooldown, so
## slide-hop chains keep getting it.
func test_landing_slide_is_boosted() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1) # run, not sprint, so the boost has room under its cap
	await _seconds(0.5)
	input.crouch = true # slide: boosted, and the boost's cooldown starts
	await _tick(2)
	var sliding := hspeed()
	input.press(&"jump") # crouch stays held, so the landing slides again
	var air := 0
	var landed := -1.0
	for i in 120:
		await _tick()
		air += 1
		if i > 2 and player.state == Player.State.SLIDE:
			landed = hspeed()
			break
	if not check(landed > 0.0, "holding crouch through a slide jump should slide on landing"):
		return
	check(air * TICK < s.slide_boost_cooldown, "the landing should come inside the boost's cooldown, after %.2f s" % (air * TICK))
	near(landed, minf(sliding + s.slide_boost, maxf(sliding, s.slide_boost_max_speed)), 0.2, "the landing slide should be boosted")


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


# --- Spells: crafting ------------------------------------------------------------

const FIRE := SpellBook.Element.FIRE
const WATER := SpellBook.Element.WATER
const AIR := SpellBook.Element.AIR
const DARK := SpellBook.Element.DARK


## A crafter with the kit Air, Fire, Water, Dark: element keys 1-4 (and the
## radial's up, right, down, left) in that order.
func _crafter(scheme: SpellCrafter.Scheme, loadout := SpellCrafter.Loadout.ONE_HAND) -> SpellCrafter:
	var c := SpellCrafter.new()
	c.kit = [AIR, FIRE, WATER, DARK]
	c.scheme = scheme
	c.loadout = loadout
	c.radial_sensitivity = 0.1 # degrees per mouse count, independent of saved settings
	world.add_child(c)
	return c


func _act(c: SpellCrafter, action: StringName, pressed := true) -> bool:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return c.handle_input(e)


func _keys(c: SpellCrafter, actions: Array[StringName]) -> void:
	for a in actions:
		_act(c, a)


func _flick(c: SpellCrafter, v: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = v
	m.screen_relative = v
	c.handle_input(m)


func _id(spell: Dictionary) -> StringName:
	return spell.get("id", &"")


func test_spell_table() -> void:
	var pure := 0
	var pairs := 0
	var seen := {}
	var ids := {}
	for spell: Dictionary in SpellBook.SPELLS:
		var elements: Array = spell["elements"]
		check(SpellBook.distinct(elements) == elements, "%s: list each element once, lowest first" % spell["name"])
		check(not seen.has(str(elements)), "%s: another spell already uses %s" % [spell["name"], elements])
		check(not ids.has(spell["id"]), "duplicate id %s" % spell["id"])
		seen[str(elements)] = true
		ids[spell["id"]] = true
		if elements.size() == 1:
			pure += 1
		elif elements.size() == 2:
			pairs += 1
		else:
			check(false, "%s: a spell has one or two elements" % spell["name"])
	check(pure == SpellBook.ELEMENT_COUNT, "every element needs a pure spell, found %d" % pure)
	check(pairs == 15, "every pair of elements needs a spell, found %d" % pairs)
	# Every spell has its own cooldown on the Spells tuning page.
	var settings := SpellSettings.new()
	for spell: Dictionary in SpellBook.SPELLS:
		var prop: Variant = SpellSettings.COOLDOWNS.get(spell["id"])
		if check(prop != null and str(prop) in settings, "%s needs a cooldown setting" % spell["name"]):
			check(is_equal_approx(settings.cooldown_for(spell["id"]), float(settings.get(str(prop)))),
				"%s: cooldown_for should read %s" % [spell["name"], prop])


func test_spell_codes_ignore_order() -> void:
	check(_id(SpellBook.spell_for([FIRE, FIRE, FIRE])) == &"fireball", "Fire three times is Fireball")
	for code: Array in [[FIRE], [FIRE, FIRE], [FIRE, AIR], []]:
		check(SpellBook.spell_for(code).is_empty(), "%s: fewer than three presses make nothing" % [code])
	for code: Array in [[FIRE, AIR, AIR], [AIR, FIRE, FIRE], [FIRE, FIRE, AIR], [AIR, FIRE, AIR]]:
		check(_id(SpellBook.spell_for(code)) == &"blast_jump", "%s should make Blast Jump" % [code])
	check(SpellBook.spell_for([FIRE, WATER, AIR]).is_empty(), "three different elements make nothing yet")
	var blast := SpellBook.spell_for([FIRE, AIR, AIR])
	check(SpellBook.can_finish([FIRE, FIRE], blast), "Fire, Fire can still become Blast Jump")
	check(not SpellBook.can_finish([FIRE, WATER], blast), "Fire, Water cannot become Blast Jump")
	check(not SpellBook.can_finish([FIRE, FIRE, FIRE], blast), "a finished Fireball code is not Blast Jump")
	var kit := [AIR, FIRE, WATER, DARK]
	check(SpellBook.recipe_slots(SpellBook.by_id(&"fireball"), kit) == [1, 1, 1], "a pure recipe is one key three times")
	check(SpellBook.recipe_slots(blast, kit) == [0, 0, 1], "a pair recipe is its first key twice, then the second")


## The promise docs/SPELLS.md makes: every kit of 4 makes 10 spells, at least
## 2 of them active movement spells and at least 3 active attacks.
func test_spell_every_kit_is_playable() -> void:
	var kits := _all_kits()
	for kit: Array in kits:
		_check_kit_is_playable(kit)
	check(kits.size() == 15, "there should be 15 kits, counted %d" % kits.size())


## Every way to pick 4 of the 6 elements.
func _all_kits() -> Array:
	var kits := []
	for a in 6:
		for b in range(a + 1, 6):
			for c in range(b + 1, 6):
				for d in range(c + 1, 6):
					kits.append([a, b, c, d])
	return kits


func _check_kit_is_playable(kit: Array) -> void:
	var spells := SpellBook.spells_for_kit(kit)
	var moves := 0
	var attacks := 0
	for spell in spells:
		if SpellBook.is_passive(spell):
			continue
		if spell["role"] == SpellBook.Role.MOVEMENT:
			moves += 1
		else:
			attacks += 1
	var names := ", ".join(kit.map(func(e: int) -> String: return SpellBook.ELEMENT_NAMES[e]))
	check(spells.size() == 10, "%s makes %d spells, expected 10" % [names, spells.size()])
	check(moves >= 2, "%s has %d active movement spells" % [names, moves])
	check(attacks >= 3, "%s has %d active attacks" % [names, attacks])


func test_spell_menu_first() -> void:
	var c := _crafter(SpellCrafter.Scheme.MENU)
	var rec := {"created": [], "crafted": [], "fizzles": 0}
	c.spell_created.connect(func(spell: Dictionary) -> void: (rec["created"] as Array).append(spell["id"]))
	c.spell_crafted.connect(func(spell: Dictionary) -> void: (rec["crafted"] as Array).append(spell["id"]))
	c.fizzled.connect(func() -> void: rec["fizzles"] += 1)
	check(not _act(c, &"rune_1"), "element keys do nothing while the mix menu is closed")
	check(not _act(c, &"spell_cast"), "left click does nothing while the mix menu is closed")
	_act(c, &"spell_menu")
	check(c.menu_open, "the menu key should open the mix menu")
	_keys(c, [&"rune_2", &"rune_2"]) # Fire, Fire
	check(c.preview().is_empty(), "two keys make nothing yet")
	check(_act(c, &"spell_cast") and c.code == [1, 1] and rec["crafted"].is_empty() and rec["fizzles"] == 0,
		"a click on two keys is refused and keeps the code")
	_act(c, &"rune_1") # and Air
	check(_id(c.preview()) == &"blast_jump", "Fire, Fire, Air makes the pair spell")
	_act(c, &"spell_cast")
	check(rec["crafted"] == [&"blast_jump"] and _id(c.hands[0]) == &"blast_jump", "left click crafts Blast Jump into hand")
	check(rec["created"].is_empty(), "...without casting it")
	check(not c.menu_open and c.code.is_empty(), "crafting closes the menu and clears the code")
	_act(c, &"spell_menu")
	_keys(c, [&"rune_1", &"rune_2", &"rune_3"]) # Air, Fire, Water
	check(c.preview().is_empty(), "three different elements make nothing")
	_act(c, &"spell_cast")
	check(rec["fizzles"] == 1 and c.code.is_empty(), "...and fizzle on the click")
	check(c.menu_open, "a fizzle leaves the menu open to try again")
	_keys(c, [&"rune_1", &"rune_3", &"rune_3"]) # Air, Water: a passive
	_act(c, &"spell_cast")
	check(_id(c.passive) == &"slipstream", "a cast passive should take the passive slot")
	_act(c, &"spell_menu")
	_keys(c, [&"rune_4", &"rune_4", &"rune_4", &"rune_2"])
	check(c.code == [1], "a fourth key starts a new code, got %s" % [c.code])
	_act(c, &"spell_menu")
	check(not c.menu_open and c.code.is_empty(), "closing the menu drops the code")


func test_spell_radial() -> void:
	var c := _crafter(SpellCrafter.Scheme.RADIAL)
	var rec := {"blocked": 0, "created": []}
	c.pick_blocked.connect(func() -> void: rec["blocked"] += 1)
	c.spell_crafted.connect(func(spell: Dictionary) -> void: (rec["created"] as Array).append(spell["id"]))
	_act(c, &"spell_radial")
	check(c.menu_open and c.look_locked(), "holding Tab should open the radial and hold the view still")
	_flick(c, Vector2(80.0, 0.0)) # 8 degrees of turn: under the pick distance
	check(c.code.is_empty(), "a small mouse move should not pick")
	_flick(c, Vector2(80.0, 4.0))
	check(c.code == [1], "moves add up: right picks slot 2 (Fire), code is %s" % [c.code])
	check(c.radial_center.is_equal_approx(Vector2(SpellCrafter.RADIAL_LAYER_STEPS[0], 0.0)),
		"the next wheel opens further out to the right, at %s" % c.radial_center)
	_flick(c, Vector2(400.0, 0.0)) # the tail of the same flick
	check(c.code == [1], "the end of a flick must not pick again, code is %s" % [c.code])
	await _seconds(SpellCrafter.RADIAL_SETTLE + 0.05)
	_flick(c, Vector2(0.0, -200.0)) # up: Air
	check(c.code == [1, 0] and c.preview().is_empty(), "right then up is two picks, not a spell yet")
	check(c.spells_if_added(0).size() == 1 and _id(c.spells_if_added(0)[0]) == &"blast_jump",
		"after Fire, Air, every pick but Water leads to Blast Jump")
	await _seconds(SpellCrafter.RADIAL_SETTLE + 0.05)
	_flick(c, Vector2(0.0, 200.0)) # down: Water, which would make three different elements
	check(rec["blocked"] == 1 and c.code.size() == 2, "a direction that makes nothing cannot be picked")
	_act(c, &"spell_radial", false)
	check(not c.menu_open and not c.look_locked(), "letting go of Tab closes the wheel and frees the view")
	check(c.code == [1, 0], "...and keeps the code")
	_act(c, &"spell_radial")
	_flick(c, Vector2(0.0, -200.0))
	check(c.code == [0], "pressing Tab again starts a fresh code, code %s" % [c.code])
	await _seconds(SpellCrafter.RADIAL_SETTLE + 0.05)
	_flick(c, Vector2(200.0, 0.0))
	await _seconds(SpellCrafter.RADIAL_SETTLE + 0.05)
	_flick(c, Vector2(0.0, -200.0))
	check(c.code == [0, 1, 0] and _id(c.preview()) == &"blast_jump" and not c.menu_open,
		"Air, Fire, Air makes Blast Jump and the third pick closes the wheel")
	_act(c, &"spell_radial", false)
	check(c.code == [0, 1, 0], "...and the code is kept, so you can aim")
	check(_act(c, &"spell_cast") and rec["created"] == [&"blast_jump"], "left click crafts it")
	_act(c, &"spell_radial")
	_flick(c, Vector2(-200.0, 0.0)) # left: Dark
	_act(c, &"spell_radial", false)
	_act(c, &"spell_radial")
	_act(c, &"spell_radial", false)
	check(c.code.is_empty(), "a tap of Tab clears the code")
	_act(c, &"spell_radial")
	for slot_dir: Vector2 in [Vector2(0, -200), Vector2(0, -200), Vector2(200, 0)]:
		_flick(c, slot_dir)
		await _seconds(SpellCrafter.RADIAL_SETTLE + 0.05)
	check(c.code == [0, 0, 1] and not c.menu_open, "the third pick closes the wheel, code %s" % [c.code])


func test_spell_keys_always_live() -> void:
	var c := _crafter(SpellCrafter.Scheme.KEYS)
	check(not _act(c, &"spell_cast"), "left click with no code is left for the game")
	_act(c, &"rune_3") # Water
	check(c.code == [2], "element keys type with no menu open")
	_act(c, &"spell_menu")
	check(c.menu_open and c.code == [2], "the menu key shows the recipe list and keeps the code")
	_keys(c, [&"rune_4", &"rune_4"]) # and Dark, Dark
	check(_id(c.preview()) == &"undertow", "Water, Dark, Dark makes Undertow")
	check(_act(c, &"spell_cast") and c.code.is_empty(), "left click casts and clears the code")
	_act(c, &"spell_menu")
	check(not c.menu_open, "the menu key hides the recipe list again")
	_act(c, &"rune_1")
	await _seconds(4.0)
	check(c.code == [0], "the code waits for the click, so you can aim first")


func test_spell_aimed_needs_target() -> void:
	var c := _crafter(SpellCrafter.Scheme.KEYS)
	var rec := {"blocked": 0, "created": 0, "ok": false}
	c.can_cast = func(_spell: Dictionary) -> bool: return rec["ok"]
	c.cast_blocked.connect(func(_spell: Dictionary) -> void: rec["blocked"] += 1)
	c.spell_created.connect(func(_spell: Dictionary) -> void: rec["created"] += 1)
	_keys(c, [&"rune_1", &"rune_4", &"rune_4"]) # Air, Dark, Dark
	check(_id(c.preview()) == Player.TETHER and _id(c.aim_spell()) == Player.TETHER,
		"Air, Dark, Dark makes Void Tether, and its target shows while typing")
	_act(c, &"spell_cast")
	check(_id(c.hands[0]) == Player.TETHER and rec["blocked"] == 0, "crafting needs no target")
	check(_id(c.aim_spell()) == Player.TETHER, "the target shows for the spell in hand")
	_act(c, &"spell_cast")
	check(rec["blocked"] == 1 and rec["created"] == 0, "with nothing to aim at, the cast is refused")
	rec["ok"] = true
	_act(c, &"spell_cast")
	check(rec["created"] == 1, "with a target it casts")


func test_spell_crafter_resets() -> void:
	var c := _crafter(SpellCrafter.Scheme.MENU)
	_act(c, &"spell_menu")
	_act(c, &"rune_1")
	c.enabled = false
	check(not c.menu_open and c.code.is_empty(), "pausing closes the menu and drops the code")
	check(not _act(c, &"spell_menu"), "input is ignored while paused")
	c.enabled = true
	c.scheme = SpellCrafter.Scheme.KEYS
	_act(c, &"rune_1")
	c.scheme = SpellCrafter.Scheme.RADIAL
	check(c.code.is_empty() and not c.menu_open, "switching input starts clean")
	c.scheme = SpellCrafter.Scheme.KEYS
	_keys(c, [&"rune_2", &"rune_2", &"rune_2", &"spell_cast", &"rune_1"])
	check(_id(c.hands[0]) == &"fireball", "Fireball should be in hand")
	c.loadout = SpellCrafter.Loadout.HOTBAR
	check(c.code.is_empty() and c.hands[0].is_empty() and c.bar[0].is_empty(), "switching slots starts clean, with every slot empty")
	_keys(c, [&"rune_2", &"rune_2", &"rune_2", &"spell_cast", &"rune_1", &"rune_3", &"rune_3", &"spell_cast", &"rune_1"])
	check(_id(c.bar[0]) == &"fireball" and c.passives_on() == [&"slipstream"], "Fireball and Slipstream should be on the bar")
	var rec := {"passives": [&"x"]}
	c.passives_changed.connect(func(ids: Array[StringName]) -> void: rec["passives"] = ids)
	c.kit = [FIRE, WATER, AIR, DARK]
	check(c.code.is_empty(), "changing the kit drops the code, since the keys moved")
	check(c.bar[0].is_empty() and c.bar[1].is_empty() and rec["passives"].is_empty(),
		"...and empties every slot, passives included")


## Right click is both blink and the right hand's cast by default; only with
## two hands does it stop blinking.
func test_spell_bindings() -> void:
	var before := GameSettings.spell_loadout
	# Set the field directly: set_value would save over the player's settings.
	GameSettings.spell_loadout = SpellCrafter.Loadout.ONE_HAND
	GameSettings.apply_bindings()
	check(_bound_mouse(&"blink", MOUSE_BUTTON_RIGHT), "one hand: right click blinks")
	GameSettings.spell_loadout = SpellCrafter.Loadout.TWO_HANDS
	GameSettings.apply_bindings()
	check(not _bound_mouse(&"blink", MOUSE_BUTTON_RIGHT), "two hands: right click must not blink")
	check(_bound_mouse(&"spell_cast_2", MOUSE_BUTTON_RIGHT), "two hands: right click casts the right hand")
	check(_bound_key(&"blink", KEY_E), "two hands: E still blinks")
	GameSettings.spell_loadout = SpellCrafter.Loadout.HOTBAR
	GameSettings.apply_bindings()
	check(_bound_mouse(&"blink", MOUSE_BUTTON_RIGHT), "hotbar: right click blinks again")
	check(_bound_key(&"hotbar_1", KEY_Z) and _bound_key(&"hotbar_2", KEY_X) and _bound_key(&"hotbar_3", KEY_F)
		and _bound_key(&"hotbar_4", KEY_G), "hotbar slots default to Z X F G")
	check(_bound_key(&"spell_menu", KEY_Q), "the spell menu defaults to Q")
	check(_bound_key(&"move_forward", KEY_UP), "the arrow keys move you")
	GameSettings.spell_loadout = before
	GameSettings.apply_bindings()


## Rebinding replaces an action's keyboard and mouse keys, keeps its gamepad
## buttons, flags keys two actions share, and resets.
func test_spell_rebinding() -> void:
	var saved := GameSettings.bindings.duplicate(true)
	var v := InputEventKey.new()
	v.physical_keycode = KEY_V
	GameSettings.set_binding(&"rune_1", v, false)
	check(_bound_key(&"rune_1", KEY_V) and not _bound_key(&"rune_1", KEY_1), "element 1 should now be V only")
	check(_bound_joy(&"rune_1", JOY_BUTTON_DPAD_UP), "the D-pad binding is kept")
	check(GameSettings.key_label(&"rune_1") == "V", "the label follows, got %s" % GameSettings.key_label(&"rune_1"))
	check(GameSettings.conflicts(&"rune_1").is_empty(), "V is used by nothing else")
	var d := InputEventKey.new()
	d.physical_keycode = KEY_D
	GameSettings.set_binding(&"hotbar_2", d, false)
	check(Array(GameSettings.conflicts(&"hotbar_2")).has("Move right"), "D on a hotbar slot clashes with move right")
	check(GameSettings.conflicts(&"blink").is_empty(), "blink and the right hand share right click on purpose")
	var c := _crafter(SpellCrafter.Scheme.KEYS)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_V
	ev.pressed = true
	c.handle_input(ev)
	check(c.code == [0], "a real V press types element 1, code %s" % [c.code])
	GameSettings.reset_bindings(&"", false)
	check(_bound_key(&"rune_1", KEY_1) and _bound_key(&"hotbar_2", KEY_X), "reset brings the defaults back")
	GameSettings.bindings = saved
	GameSettings.apply_bindings()


func test_spell_two_hands() -> void:
	var c := _crafter(SpellCrafter.Scheme.KEYS, SpellCrafter.Loadout.TWO_HANDS)
	var rec := {"created": []}
	c.spell_created.connect(func(spell: Dictionary) -> void: (rec["created"] as Array).append(spell["id"]))
	_keys(c, [&"rune_2", &"rune_2", &"rune_2"]) # Fire
	_act(c, &"spell_cast_2")
	check(_id(c.hands[0]) == &"fireball", "the first spell goes into the left hand, whichever click crafts it")
	_keys(c, [&"rune_1", &"rune_4", &"rune_4"]) # Air, Dark
	_act(c, &"spell_cast")
	check(_id(c.hands[1]) == Player.TETHER, "the second goes into the right hand")
	_keys(c, [&"rune_1", &"rune_3", &"rune_3"]) # Air, Water: a passive
	_act(c, &"spell_cast")
	check(_id(c.passive) == &"slipstream" and c.next_hand == 0, "a passive takes the passive slot and skips no hand")
	_keys(c, [&"rune_3", &"rune_4", &"rune_4"]) # Water, Dark
	_act(c, &"spell_cast")
	check(_id(c.hands[0]) == &"undertow" and _id(c.hands[1]) == Player.TETHER, "the third replaces the left hand")
	rec["created"] = []
	_act(c, &"spell_cast")
	_act(c, &"spell_cast_2")
	check(rec["created"] == [&"undertow", Player.TETHER], "left and right click cast their hands, got %s" % [rec["created"]])
	# Hands: Undertow (left), Tether (right, older, so replaced next).
	_keys(c, [&"rune_3", &"rune_4", &"rune_4"]) # Undertow again
	_act(c, &"spell_cast")
	check(_id(c.hands[0]) == &"undertow" and _id(c.hands[1]) == Player.TETHER and c.next_hand == 1,
		"crafting the left hand's spell with left click changes nothing")
	_keys(c, [&"rune_3", &"rune_4", &"rune_4"])
	_act(c, &"spell_cast_2")
	check(_id(c.hands[1]) == &"undertow" and _id(c.hands[0]) == Player.TETHER,
		"crafting the left hand's spell with right click swaps the hands, not a copy in both")
	check(c.next_hand == 0, "the older spell (Tether) is still replaced next, now in the left hand")
	_keys(c, [&"rune_2", &"rune_2", &"rune_2"]) # Fire
	_act(c, &"spell_cast_2")
	check(_id(c.hands[0]) == &"fireball" and _id(c.hands[1]) == &"undertow", "a new spell replaces the older one")
	c.cooldown_for = func(_id: StringName) -> float: return 5.0
	_act(c, &"spell_cast_2") # cast Undertow: 5 s cooldown
	_keys(c, [&"rune_3", &"rune_4", &"rune_4", &"spell_cast"])
	check(_id(c.hands[0]) == &"undertow" and _id(c.hands[1]) == &"fireball", "a swap works during the cooldown")
	var empty := _crafter(SpellCrafter.Scheme.KEYS, SpellCrafter.Loadout.TWO_HANDS)
	_keys(empty, [&"rune_2", &"rune_2", &"rune_2", &"spell_cast", &"rune_2", &"rune_2", &"rune_2", &"spell_cast_2"])
	check(empty.hands[0].is_empty() and _id(empty.hands[1]) == &"fireball" and empty.next_hand == 0,
		"swapping into an empty right hand leaves the left empty and next")
	var one := _crafter(SpellCrafter.Scheme.KEYS)
	_act(one, &"rune_2")
	check(not _act(one, &"spell_cast_2") and one.code == [1], "right click is not a cast outside two hands")


func test_spell_hotbar() -> void:
	var c := _crafter(SpellCrafter.Scheme.KEYS, SpellCrafter.Loadout.HOTBAR)
	var rec := {"created": [], "passives": []}
	c.spell_created.connect(func(spell: Dictionary) -> void: (rec["created"] as Array).append(spell["id"]))
	c.passives_changed.connect(func(ids: Array[StringName]) -> void: rec["passives"] = ids)
	_keys(c, [&"rune_2", &"rune_2", &"rune_2"]) # Fire
	_act(c, &"spell_cast")
	_keys(c, [&"rune_1", &"rune_3", &"rune_3"]) # Air, Water: Slipstream
	_act(c, &"spell_cast")
	check(_id(c.bar[0]) == &"fireball" and _id(c.bar[1]) == &"slipstream", "new spells fill the empty slots in order")
	check(c.selected == 0, "a passive does not take the selection")
	_keys(c, [&"rune_4", &"rune_2", &"rune_2"]) # Dark, Fire: Kindled Souls
	_act(c, &"spell_cast")
	check(rec["passives"] == [&"slipstream", &"kindled_souls"], "every passive on the bar is on, got %s" % [rec["passives"]])
	_keys(c, [&"rune_1", &"rune_4", &"rune_4"]) # Air, Dark
	_act(c, &"spell_cast")
	check(_id(c.bar[3]) == Player.TETHER and c.selected == 3, "an active spell fills the last slot and is selected")
	_act(c, &"hotbar_2")
	check(c.selected == 1, "a slot key selects that slot")
	rec["created"] = []
	check(not _act(c, &"spell_cast") and rec["created"].is_empty(), "a click on a passive slot casts nothing")
	_act(c, &"hotbar_1")
	_act(c, &"spell_cast")
	check(rec["created"] == [&"fireball"], "a click casts the selected slot")
	_act(c, &"hotbar_prev")
	check(c.selected == 3, "the wheel wraps from the first slot to the last")
	_act(c, &"hotbar_next")
	_act(c, &"hotbar_next")
	check(c.selected == 1, "and steps forward, at %d" % c.selected)
	_keys(c, [&"rune_3", &"rune_3", &"rune_3"]) # Water: Tidal Wave
	_act(c, &"spell_cast")
	check(_id(c.bar[1]) == &"tidal_wave", "with the bar full, a new spell replaces the selected slot")
	check(rec["passives"] == [&"kindled_souls"], "...and the passive it replaced goes off, got %s" % [rec["passives"]])


func _bound_mouse(action: StringName, button: MouseButton) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == button:
			return true
	return false


func _bound_joy(action: StringName, button: JoyButton) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == button:
			return true
	return false


func _bound_key(action: StringName, key: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == key:
			return true
	return false


# --- Spells that move you ----------------------------------------------------------

## Look at a world point from the wizard's eye. Takes effect on the next tick.
func _aim_at(point: Vector3) -> void:
	var d := point - player.eye_position()
	input.yaw = atan2(-d.x, -d.z)
	input.pitch = atan2(d.y, Vector2(d.x, d.z).length())


## True if the wizard's body overlaps no level geometry.
func _clear_of_walls() -> bool:
	var h := Player.CROUCH_HEIGHT if player.crouched else Player.STAND_HEIGHT
	var shape := CylinderShape3D.new()
	shape.radius = Player.RADIUS - 0.04
	shape.height = h - 0.06
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * (h * 0.5 + 0.02))
	q.collision_mask = Player.WORLD_MASK
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func test_spell_request_reaches_player() -> void:
	# The path main.gd uses: the crafter calls request_spell, and the player
	# casts it on its next tick.
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	player.input_provider = Callable() # sample "devices": none in a headless run
	player.look_yaw = 0.0
	player.look_pitch = atan2(-Player.STAND_EYE, 10.0) # the floor 10 m ahead
	player.request_spell(Player.ECLIPSE)
	await _tick(2)
	near(player.global_position.z, -10.0, 0.3, "a requested spell is cast on the next tick")
	player.request_spell(&"fireball")
	await _tick(2)
	near(player.global_position.z, -10.0, 0.3, "spells without movement logic leave the wizard alone")


func test_tether_pulls_to_anchor() -> void:
	_floor()
	_box(Vector3(0, 6, -22), Vector3(12, 12, 2)) # 12 m wall, face at z = -21
	_place(Vector3.ZERO)
	await _settle()
	_aim_at(Vector3(0, 8, -21))
	await _tick()
	var hit := player.grapple_target()
	if not check(not hit.is_empty(), "a wall 21 m away should be in tether range"):
		return
	near((hit["position"] as Vector3).y, 8.0, 0.3, "anchor height")
	var rec := {"ended": false}
	player.grapple_ended.connect(func() -> void: rec["ended"] = true)
	input.cast(Player.TETHER)
	await _tick()
	check(player.state == Player.State.GRAPPLE, "casting should start the grapple")
	var closest := 99.0
	var top_speed := 0.0
	for i in roundi(2.2 / TICK):
		await _tick()
		closest = minf(closest, (player.global_position + Vector3.UP * 0.9).distance_to(player.grapple_anchor))
		top_speed = maxf(top_speed, player.velocity.length())
		if rec["ended"]:
			break
	check(rec["ended"], "the grapple should end by itself")
	check(closest < sp.tether_arrive_distance + 0.3, "should be reeled in to the anchor, got within %.2f m" % closest)
	check(top_speed > sp.tether_speed * 0.8, "should reach reeling speed, top %.1f m/s" % top_speed)
	check(player.global_position.y > 5.0, "should end high up the wall, y = %.2f" % player.global_position.y)


func test_tether_jump_release_keeps_speed() -> void:
	_floor()
	_box(Vector3(0, 6, -33), Vector3(12, 12, 2)) # face at z = -32
	_place(Vector3.ZERO)
	await _settle()
	_aim_at(Vector3(0, 6, -32))
	await _tick()
	input.cast(Player.TETHER)
	await _seconds(0.45)
	if not check(player.state == Player.State.GRAPPLE, "should still be reeling in after 0.45 s"):
		return
	var speed := player.velocity.length()
	check(speed > 15.0, "should be fast by now, %.1f m/s" % speed)
	input.press(&"jump")
	await _tick()
	check(player.state == Player.State.AIR, "jump should let go")
	check(player.velocity.length() > speed - 1.5, "letting go keeps the speed: %.1f -> %.1f" % [speed, player.velocity.length()])
	check(player.velocity.y > 0.0, "letting go hops you up, vy %.2f" % player.velocity.y)
	check(player.air_jumps_left == s.air_jumps, "the double jump should still be there after a tether")


func test_tether_out_of_range() -> void:
	_floor()
	_box(Vector3(0, 6, -51), Vector3(12, 12, 2)) # face at z = -50, past the 35 m reach
	_place(Vector3.ZERO)
	await _settle()
	_aim_at(Vector3(0, 4, -50))
	await _tick()
	check(player.grapple_target().is_empty(), "a wall 50 m away is out of range")
	check(not player.can_cast_spell(Player.TETHER), "...so the tether can't be cast")
	input.cast(Player.TETHER)
	await _tick(2)
	check(player.state == Player.State.GROUND, "casting with nothing in range does nothing")
	input.pitch = deg_to_rad(-60.0) # the floor right in front of you
	await _tick()
	check(player.grapple_target().is_empty(), "the floor at your feet is not a target")


func test_eclipse_step_to_floor() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.6)
	var speed := hspeed()
	_aim_at(player.global_position + Vector3(0, 0, -14)) # the floor 14 m ahead
	await _tick()
	var start := player.global_position
	var rec := {"stepped": false}
	player.eclipse_stepped.connect(func(_from: Vector3, _to: Vector3) -> void: rec["stepped"] = true)
	input.cast(Player.ECLIPSE)
	await _tick()
	check(rec["stepped"], "eclipse_stepped should fire")
	near(start.z - player.global_position.z, 14.0, 0.6, "teleport distance")
	near(player.global_position.y, 0.0, 0.1, "should arrive standing on the floor")
	near(hspeed(), speed, 0.5, "speed should carry through the teleport")


func test_eclipse_step_onto_ledge() -> void:
	_floor()
	_box(Vector3(0, 1.5, -16), Vector3(6, 3, 8)) # 3 m block, face at z = -12
	_box(Vector3(8, 4, -16), Vector3(6, 8, 8)) # 8 m block beside it
	_place(Vector3.ZERO)
	await _settle()
	_aim_at(Vector3(0, 2.2, -12)) # 0.8 m under the top of the 3 m block
	await _tick()
	input.cast(Player.ECLIPSE)
	await _tick(6)
	near(player.global_position.y, 3.0, 0.1, "aiming just under the top should land you on it")
	check(player.global_position.z < -12.2, "...on top, not in front, z = %.2f" % player.global_position.z)
	_place(Vector3(8, 0, 0))
	await _settle()
	_aim_at(Vector3(8, 2.2, -12)) # the tall block's top is far above
	await _tick()
	input.cast(Player.ECLIPSE)
	await _tick(6)
	near(player.global_position.y, 0.0, 0.1, "a tall wall puts you on the floor in front of it")
	check(player.global_position.z > -12.0 and player.global_position.z < -11.0, "...just in front, z = %.2f" % player.global_position.z)


func test_eclipse_step_never_inside_walls() -> void:
	# Random aims around a closed room full of boxes: every teleport must leave
	# the body clear of the geometry and inside the room.
	_floor()
	_box(Vector3(0, 10, -20.5), Vector3(42, 20, 1))
	_box(Vector3(0, 10, 20.5), Vector3(42, 20, 1))
	_box(Vector3(-20.5, 10, 0), Vector3(1, 20, 42))
	_box(Vector3(20.5, 10, 0), Vector3(1, 20, 42))
	_box(Vector3(0, 20.5, 0), Vector3(42, 1, 42))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4321
	for i in 18:
		var size := Vector3(rng.randf_range(1, 6), rng.randf_range(0.3, 5), rng.randf_range(1, 6))
		_box(Vector3(rng.randf_range(-15, 15), size.y * 0.5, rng.randf_range(-15, 15)), size)
	_place(Vector3(0, 1, 18))
	await _settle()
	var steps := 0
	for i in 80:
		input.yaw = rng.randf_range(-PI, PI)
		input.pitch = rng.randf_range(-0.7, 0.9)
		await _tick()
		if not player.can_cast_spell(Player.ECLIPSE):
			continue
		input.cast(Player.ECLIPSE)
		await _tick()
		steps += 1
		var p := player.global_position
		check(absf(p.x) < 20.0 and absf(p.z) < 20.0 and p.y > -0.1 and p.y < 20.0, "teleport %d left the room: %s" % [i, p])
		check(_clear_of_walls(), "teleport %d ended inside geometry at %s" % [i, p])
		await _tick(6)
	check(steps > 40, "most random aims should find somewhere to land, got %d" % steps)


func test_spell_stays_in_hand() -> void:
	var c := _crafter(SpellCrafter.Scheme.KEYS)
	var rec := {"created": [], "cooling": 0}
	c.cooldown_for = func(id: StringName) -> float: return 0.5 if id == &"fireball" else 0.0
	c.spell_created.connect(func(spell: Dictionary) -> void: (rec["created"] as Array).append(spell["id"]))
	c.cast_cooling.connect(func(_spell: Dictionary) -> void: rec["cooling"] += 1)
	_keys(c, [&"rune_2", &"rune_2", &"rune_2"]) # Fire
	_act(c, &"spell_cast")
	check(rec["created"].is_empty() and _id(c.hands[0]) == &"fireball", "crafting puts the spell in hand without casting")
	_act(c, &"spell_cast")
	check(rec["created"] == [&"fireball"], "the next click casts it")
	_act(c, &"spell_cast")
	check((rec["created"] as Array).size() == 1 and rec["cooling"] == 1, "clicking again during the cooldown is refused")
	_keys(c, [&"rune_2", &"rune_2", &"rune_2", &"spell_cast"])
	check(rec["cooling"] == 1 and c.code.is_empty(), "crafting a spell that is cooling down works")
	check(c.cooldown_fraction(c.hands[0]) > 0.5, "the cooldown should be running, at %.2f" % c.cooldown_fraction(c.hands[0]))
	await _seconds(0.55)
	_act(c, &"spell_cast")
	check(rec["created"] == [&"fireball", &"fireball"], "with no code, left click casts the spell in hand again")
	_keys(c, [&"rune_1", &"rune_3", &"rune_3"]) # Air, Water: a passive
	_act(c, &"spell_cast")
	check(_id(c.passive) == &"slipstream" and _id(c.hands[0]) == &"fireball", "a passive must not replace the spell in hand")
	_keys(c, [&"rune_1", &"rune_4", &"rune_4"]) # Air, Dark
	_act(c, &"spell_cast")
	check(_id(c.hands[0]) == Player.TETHER, "casting a new code swaps the spell in hand")
	c.kit = [FIRE, WATER, AIR, DARK]
	check(c.hands[0].is_empty() and c.passive.is_empty(), "a new kit empties the hand and the passive slot")
	var menu := _crafter(SpellCrafter.Scheme.MENU)
	var cast := {"n": 0}
	menu.spell_created.connect(func(_spell: Dictionary) -> void: cast["n"] += 1)
	_act(menu, &"spell_menu")
	_keys(menu, [&"rune_2", &"rune_2", &"rune_2"])
	_act(menu, &"spell_cast")
	check(not menu.menu_open and _act(menu, &"spell_cast") and cast["n"] == 1,
		"menu first: with the menu closed, left click casts the spell in hand")


func test_quake_on_ground() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var rec := {"at": Vector3.INF, "impact": -1.0}
	player.quake_released.connect(func(at: Vector3, impact: float) -> void:
		rec["at"] = at
		rec["impact"] = impact)
	input.cast(Player.QUAKE)
	await _tick()
	check((rec["at"] as Vector3).is_finite(), "Quake on the ground should go off right away")
	near(float(rec["impact"]), 0.0, 0.01, "impact speed on the ground")
	check(player.state == Player.State.GROUND, "...and leave you standing")


func test_quake_slam_from_air() -> void:
	_floor()
	_place(Vector3(0, 8, 0))
	await _tick(3)
	var rec := {"at": Vector3.INF, "impact": -1.0}
	player.quake_released.connect(func(at: Vector3, impact: float) -> void:
		rec["at"] = at
		rec["impact"] = impact)
	input.cast(Player.QUAKE)
	await _tick()
	check(not (rec["at"] as Vector3).is_finite(), "in the air the blast waits for the landing")
	check(player.velocity.y < -sp.quake_slam_speed * 0.9, "should slam down, vy %.1f" % player.velocity.y)
	for i in 120:
		await _tick()
		if (rec["at"] as Vector3).is_finite():
			break
	check((rec["at"] as Vector3).is_finite(), "the blast should go off on landing")
	near((rec["at"] as Vector3).y, 0.0, 0.1, "blast height")
	check(float(rec["impact"]) > 20.0, "should land hard, impact %.1f m/s" % float(rec["impact"]))


# --- Swarm and damage spells -------------------------------------------------------

## A swarm chasing the wizard over an 80 m square, placing no enemies itself.
func _swarm(obstacles: Array[Rect2] = []) -> EnemySwarm:
	var swarm := EnemySwarm.new()
	swarm.settings = EnemySettings.new()
	swarm.spawning = false
	swarm.target = player
	world.add_child(swarm)
	swarm.setup(Rect2(-40.0, -40.0, 80.0, 80.0), obstacles)
	return swarm


## SpellFx and SpellCombat wired to the wizard, as main.gd does it.
func _combat(swarm: EnemySwarm) -> SpellCombat:
	var rig := player.get_node("CameraRig") as CameraRig
	var fx := SpellFx.new()
	fx.player = player
	fx.rig = rig
	world.add_child(fx)
	var combat := SpellCombat.new()
	combat.player = player
	combat.rig = rig
	combat.fx = fx
	combat.swarm = swarm
	combat.settings = sp
	world.add_child(combat)
	return combat


func test_swarm_goes_around_walls() -> void:
	_floor()
	_place(Vector3(0, 0, 15))
	await _settle()
	var wall := Rect2(-15.0, -1.0, 30.0, 2.0) # between the enemies and the wizard
	var swarm := _swarm([wall])
	for i in 20:
		swarm.add_at(Vector3(-5.0 + i * 0.5, 0.0, -15.0))
	var inside := 0
	for i in roundi(9.0 / TICK):
		await _tick()
		if i % 30 == 0:
			for k in swarm.count:
				var p := swarm.position_of(k)
				if wall.has_point(Vector2(p.x, p.z)):
					inside += 1
	var near_player := 0
	for k in swarm.count:
		if swarm.position_of(k).distance_to(player.global_position) < 7.0:
			near_player += 1
	check(near_player >= 16, "enemies should find their way round the wall, %d of 20 reached the wizard" % near_player)
	check(inside == 0, "no enemy should ever stand inside the wall, saw %d" % inside)


func test_swarm_keeps_spacing() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60:
		swarm.add_at(Vector3(rng.randf_range(-12, 12), 0.0, rng.randf_range(-12, 12)))
	await _seconds(4.0)
	var total := 0.0
	for a in swarm.count:
		var nearest := 99.0
		for b in swarm.count:
			if a != b:
				nearest = minf(nearest, swarm.position_of(a).distance_to(swarm.position_of(b)))
		total += nearest
	var average := total / swarm.count
	check(average > swarm.settings.spacing * 0.6, "a crowd should keep its spacing, nearest neighbors average %.2f m" % average)


func test_swarm_damage() -> void:
	_floor()
	_place(Vector3(0, 0, 30))
	await _settle()
	var swarm := _swarm()
	for i in 10:
		swarm.add_at(Vector3(randf_range(-1.0, 1.0), 0.0, -10.0 + randf_range(-1.0, 1.0)))
	var hits := swarm.damage_sphere(Vector3(0, 0.6, -10), 3.0, 100.0)
	check(hits == 10 and swarm.count == 0 and swarm.kills == 10, "a blast should kill the whole cluster: hit %d, left %d" % [hits, swarm.count])
	for i in 5:
		swarm.add_at(Vector3(0.0, 0.0, -5.0 - i * 5.0)) # on the beam's line
		swarm.add_at(Vector3(5.0, 0.0, -5.0 - i * 5.0)) # 5 m to the side
	hits = swarm.damage_segment(Vector3(0, 1, 0), Vector3(0, 1, -30), 1.0, 100.0)
	check(hits == 5 and swarm.count == 5, "a beam should hit only the enemies on its line: hit %d, left %d" % [hits, swarm.count])
	swarm.clear()
	for i in 6:
		swarm.add_at(Vector3(cos(i) * 6.0, 0.0, -10.0 + sin(i) * 6.0))
	for i in 60:
		swarm.pull(Vector3(0, 1, -10), 9.0, 10.0, 0.0, TICK)
	var farthest := 0.0
	for k in swarm.count:
		farthest = maxf(farthest, Vector2(swarm.position_of(k).x, swarm.position_of(k).z + 10.0).length())
	check(farthest < 1.5, "a pull should drag enemies in, farthest now %.2f m" % farthest)


## A swarm chasing the wizard over the solid boxes in the test world.
func _swarm_level(walk: Rect2) -> EnemySwarm:
	var swarm := EnemySwarm.new()
	swarm.settings = EnemySettings.new()
	swarm.spawning = false
	swarm.target = player
	world.add_child(swarm)
	swarm.setup_level(walk, world, 1.0)
	return swarm


## How many enemies are within `reach` of the wizard, on the wizard's level.
func _swarm_near(swarm: EnemySwarm, reach: float) -> int:
	var n := 0
	for k in swarm.count:
		var p := swarm.position_of(k)
		if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() < reach \
				and absf(p.y - player.global_position.y) < 1.0:
			n += 1
	return n


func test_swarm_jumps_low_wall() -> void:
	_floor()
	_box(Vector3(0, 0.75, 0), Vector3(100, 1.5, 1)) # wall to wall: no way round
	_place(Vector3(0, 0, 12))
	await _settle()
	var swarm := _swarm_level(Rect2(-20.0, -20.0, 40.0, 40.0))
	for i in 12:
		swarm.add_at(Vector3(-3.0 + i * 0.5, 0.0, -12.0))
	var inside := 0
	var over := 0
	for i in roundi(8.0 / TICK):
		await _tick()
		for k in swarm.count:
			var p := swarm.position_of(k)
			if absf(p.z) < 0.45 and p.y < 1.4:
				inside += 1
			if p.y > 1.5:
				over += 1
	check(_swarm_near(swarm, 6.0) >= 9, "enemies should jump the low wall, %d of 12 reached the wizard" % _swarm_near(swarm, 6.0))
	check(over > 0, "they should go over the wall, not through it")
	check(inside == 0, "no enemy should ever stand inside the wall, saw %d" % inside)


func test_swarm_climbs_to_you() -> void:
	_floor()
	_box(Vector3(0, 2.5, 0), Vector3(8, 5, 8)) # too high to jump
	_place(Vector3(0, 5, 0))
	await _settle()
	var swarm := _swarm_level(Rect2(-20.0, -20.0, 40.0, 40.0))
	for i in 12:
		var a := i * TAU / 12.0
		swarm.add_at(Vector3(cos(a), 0.0, sin(a)) * 14.0)
	var t := 0.0
	while t < 10.0 and swarm.touches == 0:
		await _tick()
		t += TICK
	check(swarm.touches > 0, "enemies should climb the 5 m deck and reach the wizard on it")
	check(_swarm_near(swarm, 6.0) >= 1, "some should be up on the deck")


func test_swarm_drops_off_ledge() -> void:
	_floor()
	_box(Vector3(0, 2, -10), Vector3(10, 4, 10))
	_place(Vector3(0, 0, 10))
	await _settle()
	var swarm := _swarm_level(Rect2(-20.0, -20.0, 40.0, 40.0))
	for i in 10:
		swarm.add_at(Vector3(-3.0 + i * 0.6, 4.0, -10.0))
	check(swarm.count == 10 and swarm.position_of(0).y > 3.9, "enemies should start up on the deck")
	await _seconds(8.0)
	check(_swarm_near(swarm, 6.0) >= 8, "enemies should drop off the deck and reach the wizard, %d of 10 did" % _swarm_near(swarm, 6.0))


func test_swarm_finds_way_down() -> void:
	# A slab over the wizard's head, open only at its far end: the enemies on
	# it have to walk away from the wizard to get down.
	_floor()
	_box(Vector3(0, 5.5, -4), Vector3(40, 1, 30))
	_place(Vector3(0, 0, -8))
	await _settle()
	var swarm := _swarm_level(Rect2(-12.0, -16.0, 24.0, 36.0))
	for i in 10:
		swarm.add_at(Vector3(-3.0 + i * 0.6, 6.0, -8.0))
	check(swarm.count == 10 and swarm.position_of(0).y > 5.9, "enemies should start on the slab")
	var inside := 0
	for i in roundi(14.0 / TICK):
		await _tick()
		if i % 10 == 0:
			for k in swarm.count:
				var p := swarm.position_of(k)
				if p.z < 10.5 and p.y > 0.5 and p.y < 5.9:
					inside += 1
	check(_swarm_near(swarm, 4.0) >= 7, "enemies should go round by the gap and reach the wizard below, %d of 10 did" % _swarm_near(swarm, 4.0))
	check(inside == 0, "no enemy should pass through the slab, saw %d" % inside)


func test_health_hits_and_breaks() -> void:
	var health := PlayerHealth.new()
	health.max_health = 100.0
	health.invulnerability = 0.5
	world.add_child(health)
	health.reset()
	var died := [0]
	health.died.connect(func() -> void: died[0] += 1)
	check(health.damage(3.0) and health.health == 97.0, "a hit should take its damage, health %.1f" % health.health)
	check(not health.damage(3.0), "a second hit straight after should be ignored")
	await _seconds(0.6)
	check(health.damage(3.0) and health.health == 94.0, "after the break hits land again, health %.1f" % health.health)
	health.paused = true
	await _seconds(0.6)
	check(not health.damage(3.0), "nothing should hurt while paused")
	health.paused = false
	health.heal(50.0)
	check(health.health == 100.0, "healing should stop at full, health %.1f" % health.health)
	check(health.damage(150.0) and health.is_dead() and died[0] == 1, "a big hit should kill")
	health.heal(10.0)
	check(health.health == 0.0 and not health.damage(1.0) and died[0] == 1, "the dead stay dead until reset")
	health.reset()
	check(health.health == 100.0 and not health.is_dead(), "reset should bring back full health")


func test_run_stages() -> void:
	var main: Node = load("res://arena.tscn").instantiate()
	main.set("show_click_overlay", false)
	world.add_child(main)
	await _tick(2)
	var run: RunDirector = main.get("run")
	var swarm: EnemySwarm = main.get_node("Swarm")
	var hero: Player = main.get_node("Player")
	hero.input_provider = ScriptedInput.new().next_frame
	run.settings = run.settings.duplicate() as RunSettings
	run.settings.clear_pause = 0.2
	var full := run.health.max_health
	check(run.stage() == RunDirector.Stage.SURVIVE and run.state == RunDirector.State.PLAYING and run.health.health == full,
			"the run should start on stage 1 at full health")
	# An enemy touching you takes a little health, once per break.
	swarm.spawning = false
	swarm.clear()
	swarm.add_at(hero.global_position + Vector3(0.4, 0.0, 0.0))
	await _seconds(0.3)
	near(run.health.health, full - swarm.settings.contact_damage, 0.01, "health after a touch")
	run.stage_time = run.settings.survive_seconds
	await _tick(2)
	check(run.state == RunDirector.State.CLEARED and swarm.count == 0, "surviving the clock should clear stage 1")
	await _seconds(0.3)
	check(run.stage() == RunDirector.Stage.RACE and int(main.get_node("Arena").get("layout")) == 1, "stage 2 should be the race in the spiral")
	check(hero.global_position.y > 30.0, "the race should start at the top of the spiral, at %s" % hero.global_position)
	hero.teleport(Transform3D(Basis.IDENTITY, Vector3(-15.5, 0.05, -36.0)))
	await _tick(2)
	check(run.state == RunDirector.State.CLEARED, "leaving the bottom should clear the race")
	await _seconds(0.3)
	check(run.stage() == RunDirector.Stage.KILL and int(main.get_node("Arena").get("layout")) == 0, "stage 3 should be back in the arena")
	swarm.kills += run.settings.kill_target
	await _tick(2)
	check(run.state == RunDirector.State.WON and not run.accepts_input(), "enough kills should win the run")
	run.restart()
	await _tick(2)
	check(run.stage() == RunDirector.Stage.SURVIVE and run.state == RunDirector.State.PLAYING and run.health.health == full,
			"restarting should go back to stage 1 at full health")
	run.health.damage(full * 2.0)
	await _tick(1)
	check(run.state == RunDirector.State.FAILED and not run.accepts_input(), "dying should end the run")


func test_fireball_hits_swarm() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01 # hold still
	# A fixed random layout. With a new one every run, about 1 run in 10 put too
	# few enemies near the middle (5 kills); this one gets the median result, 8.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 12:
		swarm.add_at(Vector3(rng.randf_range(-1.5, 1.5), 0.0, -12.0 + rng.randf_range(-1.5, 1.5)))
	var combat := _combat(swarm)
	_aim_at(Vector3(0, 0, -12))
	await _tick(3)
	var rec := {"hits": -1}
	combat.fireball_exploded.connect(func(_at: Vector3, hits: int) -> void: rec["hits"] = hits)
	combat.cast(SpellBook.by_id(&"fireball"))
	await _seconds(1.0)
	check(int(rec["hits"]) >= 8, "the fireball should burst in the crowd, hit %d" % int(rec["hits"]))
	check(swarm.kills >= 6, "...and kill the enemies near the middle, killed %d" % swarm.kills)


func test_sunlance_pierces_a_line() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for z: float in [-6.0, -10.0, -14.0, -18.0]:
		swarm.add_at(Vector3(0.0, 0.0, z)) # in a row down the beam
		swarm.add_at(Vector3(4.0, 0.0, z)) # off to the side
	var combat := _combat(swarm)
	_aim_at(Vector3(0, 0.6, -24))
	await _tick(3)
	combat.cast(SpellBook.by_id(&"sunlance"))
	await _tick()
	check(swarm.kills == 4 and swarm.count == 4, "the beam should go through the whole row and miss the side: killed %d" % swarm.kills)


func test_quake_blast_hits_swarm() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for i in 8:
		var a := TAU * i / 8.0
		swarm.add_at(Vector3(cos(a) * 4.0, 0.0, sin(a) * 4.0)) # inside the blast
		swarm.add_at(Vector3(cos(a) * 14.0, 0.0, sin(a) * 14.0)) # well outside it
	_combat(swarm)
	input.cast(Player.QUAKE)
	await _tick(2)
	check(swarm.kills == 8 and swarm.count == 8, "Quake should kill the ring 4 m out and spare the one 14 m out: killed %d" % swarm.kills)


func test_black_hole_pulls_swarm() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for i in 10:
		var a := TAU * i / 10.0
		swarm.add_at(Vector3(cos(a) * 6.0, 0.0, -14.0 + sin(a) * 6.0))
	var combat := _combat(swarm)
	_aim_at(Vector3(0, 0.5, -14))
	await _tick(3)
	combat.cast(SpellBook.by_id(&"black_hole"))
	await _seconds(1.5)
	var rec := {"imploded": false}
	combat.black_hole_imploded.connect(func(_at: Vector3, _hits: int) -> void: rec["imploded"] = true)
	var close := 0
	for k in swarm.count:
		if Vector2(swarm.position_of(k).x, swarm.position_of(k).z + 14.0).length() < 4.0:
			close += 1
	check(close >= 6, "the black hole should have dragged enemies in, %d of %d are close" % [close, swarm.count])
	await _seconds(sp.black_hole_duration)
	check(rec["imploded"], "the black hole should implode when its time is up")


# --- The rest of the spells ----------------------------------------------------

## SpellPassives wired to the wizard, as main.gd does it.
func _passives(swarm: EnemySwarm, combat: SpellCombat) -> SpellPassives:
	var passives := SpellPassives.new()
	passives.player = player
	passives.fx = combat.fx
	passives.swarm = swarm
	passives.settings = sp
	world.add_child(passives)
	return passives


## Enemies in a 3 x 3 grid, 1 m apart, around `center`.
func _grid(swarm: EnemySwarm, center: Vector3) -> void:
	for x in range(-1, 2):
		for z in range(-1, 2):
			swarm.add_at(center + Vector3(x, 0.0, z))


func _lowest_health(swarm: EnemySwarm) -> float:
	var low := INF
	for i in swarm.count:
		low = minf(low, swarm.health_of(i))
	return low


func test_updraft_throws_you_up() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	input.move = Vector2(0, 1)
	await _seconds(0.5)
	var running := hspeed()
	input.cast(&"updraft")
	var peak := 0.0
	for i in 150:
		await _tick()
		peak = maxf(peak, player.global_position.y)
	near(peak, sp.updraft_height, 0.4, "updraft height")
	near(hspeed(), running, 0.3, "horizontal speed kept through the updraft")


func test_blast_jump_throws_and_hurts() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for i in 8:
		var a := TAU * i / 8.0
		swarm.add_at(Vector3(cos(a) * 1.5, 0.0, sin(a) * 1.5))
	var combat := _combat(swarm)
	var rec := {"hits": -1}
	combat.exploded.connect(func(id: StringName, _at: Vector3, hits: int) -> void:
		if id == &"blast_jump":
			rec["hits"] = hits)
	input.cast(&"blast_jump")
	await _tick(2)
	var forward := player.velocity.dot(player.forward_dir())
	check(forward > sp.blast_speed - 1.0, "should be thrown forward, speed %.1f" % forward)
	check(player.velocity.y > 0.0 and not player.is_on_floor(), "should be off the ground")
	check(int(rec["hits"]) == 8, "the blast should hit all 8 enemies around you, hit %d" % rec["hits"])
	check(_lowest_health(swarm) < swarm.settings.health, "enemies in the blast should be hurt")


func test_steam_jet_flies_and_scalds() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for i in 6:
		var a := TAU * i / 6.0
		swarm.add_at(Vector3(cos(a) * 1.5, 0.0, 1.0 + sin(a) * 1.5))
	_combat(swarm)
	input.pitch = deg_to_rad(20.0)
	await _tick()
	input.cast(&"steam_jet")
	await _seconds(0.25) # lifting off
	var lowest := 99.0
	for i in roundi((sp.steam_duration - 0.25) / TICK):
		await _tick()
		lowest = minf(lowest, player.global_position.y)
	check(lowest > 0.5, "the jet should keep you off the ground, lowest %.2f" % lowest)
	check(-player.global_position.z > 12.0, "the jet should carry you forward, z = %.2f" % player.global_position.z)
	await _tick(4)
	check(player.jet_left <= 0.0, "the jet should have run out")
	check(_lowest_health(swarm) < swarm.settings.health, "enemies under the exhaust should be scalded")


func test_meteor_dive_lands_on_target() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	var target := Vector3(0, 0, -20)
	_grid(swarm, target)
	var combat := _combat(swarm)
	var rec := {"at": Vector3.INF, "hits": 0}
	player.meteor_landed.connect(func(at: Vector3, _speed: float) -> void: rec["at"] = at)
	combat.exploded.connect(func(id: StringName, _at: Vector3, hits: int) -> void:
		if id == &"meteor_dive":
			rec["hits"] = hits)
	_aim_at(target)
	await _tick(3)
	check(player.can_cast_spell(Player.METEOR_DIVE), "a floor 20 m away should be a target")
	input.cast(&"meteor_dive")
	await _seconds(1.5)
	var landed: Vector3 = rec["at"]
	if not check(landed.is_finite(), "the dive should have landed"):
		return
	check(Vector2(landed.x - target.x, landed.z - target.z).length() < 1.5, "should land on the target, landed %s" % landed)
	check(int(rec["hits"]) == 9 and swarm.kills >= 9, "the landing should kill the crowd there, hit %d, killed %d" % [rec["hits"], swarm.kills])
	_aim_at(Vector3(0, 30, -20)) # the sky: nothing to land on
	await _tick(3)
	check(not player.can_cast_spell(Player.METEOR_DIVE), "aiming at the sky leaves no target")


func test_stone_spring_launches_and_leaves_a_pillar() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var combat := _combat(null)
	input.cast(&"stone_spring")
	await _tick(2)
	check(player.velocity.y > sp.spring_up - 1.0, "should be launched up, vy %.1f" % player.velocity.y)
	check(player.velocity.dot(player.forward_dir()) > sp.spring_forward - 0.5, "and forward")
	await _seconds(0.5)
	var space := world.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(Vector3(0, 8, 0), Vector3(0, -1, 0))
	var hit := space.intersect_ray(down)
	check(combat.pillar_count() == 1, "the pillar should stand")
	check(not hit.is_empty() and absf((hit["position"] as Vector3).y - sp.spring_height) < 0.05,
		"the pillar top should be solid at %.1f m, got %s" % [sp.spring_height, hit.get("position")])
	await _seconds(sp.spring_duration)
	hit = space.intersect_ray(down)
	check(combat.pillar_count() == 0, "the pillar should be gone after %.1f s" % sp.spring_duration)
	check(not hit.is_empty() and absf((hit["position"] as Vector3).y) < 0.05, "only the floor should be left")


func test_burrow_travels_untouchable() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for k in range(3, 13): # a row of enemies along the tunnel
		swarm.add_at(Vector3(0.3, 0.0, -float(k)))
	for i in 6: # and a ring where you come up
		var a := TAU * i / 6.0
		swarm.add_at(Vector3(cos(a) * 1.5, 0.0, -15.0 + sin(a) * 1.5))
	var combat := _combat(swarm)
	var rec := {"hits": -1}
	combat.exploded.connect(func(id: StringName, _at: Vector3, hits: int) -> void:
		if id == &"burrow":
			rec["hits"] = hits)
	await _tick(2)
	check(player.can_cast_spell(Player.BURROW), "should be able to burrow from the ground")
	var touches := swarm.touches
	input.cast(&"burrow")
	await _tick(4)
	check(player.state == Player.State.BURROW and player.untouchable, "should be under the ground")
	await _seconds(sp.burrow_time)
	check(swarm.touches == touches, "enemies must not touch you underground, %d touches" % (swarm.touches - touches))
	check(player.state != Player.State.BURROW and not player.untouchable, "should have come up")
	check(player.collision_mask == Player.WORLD_MASK, "collision should be back on")
	check(absf(player.global_position.z + 15.0) < 0.6, "should come up 15 m ahead, z = %.2f" % player.global_position.z)
	check(int(rec["hits"]) >= 6, "bursting out should hit the ring of enemies, hit %d" % rec["hits"])


func test_flash_step_cuts_through() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	for k in range(3, 13):
		swarm.add_at(Vector3(0.0, 0.0, -float(k)))
	swarm.add_at(Vector3(4.0, 0.0, -8.0))
	swarm.add_at(Vector3(-4.0, 0.0, -8.0))
	var combat := _combat(swarm)
	var rec := {"hits": -1, "exit": 0.0, "to": Vector3.INF}
	combat.flash_cut.connect(func(_from: Vector3, to: Vector3, hits: int) -> void:
		rec["hits"] = hits
		rec["exit"] = hspeed()
		rec["to"] = to)
	var charges := player.blink_charges
	input.cast(&"flash_step")
	await _seconds(0.4)
	var end: Vector3 = rec["to"]
	check(end.is_finite() and absf(end.z + sp.flash_distance) < 0.6, "should dash 15 m, ended at %s" % end)
	check(int(rec["hits"]) == 10 and swarm.kills == 10, "should cut down the row of 10, hit %d, killed %d" % [rec["hits"], swarm.kills])
	check(swarm.count == 2, "the two enemies off to the side should be untouched")
	check(float(rec["exit"]) >= s.sprint_speed - 0.1, "should leave at sprint speed or faster, %.1f" % rec["exit"])
	check(is_equal_approx(player.blink_charges, charges), "flash step must not use blink charges")


func test_tidal_wave_carries_enemies() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.settings.health = 500.0 # survive the ride
	for i in 5:
		swarm.add_at(Vector3(-2.0 + i, 0.0, -5.0))
	var combat := _combat(swarm)
	combat.cast(SpellBook.by_id(&"tidal_wave"))
	await _seconds(2.0)
	var far := 0
	for i in swarm.count:
		if swarm.position_of(i).z < -15.0:
			far += 1
	check(far == 5, "the wave should carry all 5 enemies over 10 m back, %d were" % far)
	check(_lowest_health(swarm) < 500.0, "and hurt them on the way")


func test_quagmire_slows_enemies() -> void:
	_floor()
	_place(Vector3(3, 0, 10))
	await _settle()
	var swarm := _swarm()
	var mud := Vector3(-6, 0, -10)
	swarm.add_at(mud + Vector3(0, 0, -3)) # 0: starts in the mud
	swarm.add_at(Vector3(14, 0, -13)) # 1: well clear of it
	var combat := _combat(swarm)
	sp.quag_duration = 1.5
	_aim_at(mud)
	await _tick(3)
	combat.cast(SpellBook.by_id(&"quagmire"))
	check(swarm.slow_zone_count() == 1, "the mud should be down")
	var start := [swarm.position_of(0), swarm.position_of(1)]
	await _seconds(1.0)
	var in_mud := swarm.position_of(0).distance_to(start[0])
	var clear := swarm.position_of(1).distance_to(start[1])
	check(in_mud < clear * (1.0 - sp.quag_slow) * 1.25, "mud should slow enemies: %.2f m in it, %.2f m outside" % [in_mud, clear])
	await _seconds(0.7)
	check(swarm.slow_zone_count() == 0, "the mud should dry up after %.1f s" % sp.quag_duration)


func test_undertow_drags_and_hurts() -> void:
	_floor()
	_place(Vector3(0, 0, 10))
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.settings.health = 1000.0
	var center := Vector3(0, 0, -6)
	for i in 8:
		var a := TAU * i / 8.0
		swarm.add_at(center + Vector3(cos(a), 0.0, sin(a)) * 6.0)
	var combat := _combat(swarm)
	_aim_at(center)
	await _tick(3)
	combat.cast(SpellBook.by_id(&"undertow"))
	await _seconds(1.5)
	var total := 0.0
	for i in swarm.count:
		total += Vector2(swarm.position_of(i).x - center.x, swarm.position_of(i).z - center.z).length()
	check(total / swarm.count < 3.0, "the whirlpool should drag enemies to its middle, average %.1f m out" % (total / swarm.count))
	check(_lowest_health(swarm) < 1000.0 - sp.undertow_dps, "and hurt them, lowest health %.0f" % _lowest_health(swarm))


func test_crystal_sentry_shoots_nearest() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.add_at(Vector3(0, 0, -10))
	swarm.add_at(Vector3(5, 0, -9))
	swarm.add_at(Vector3(-5, 0, -9))
	var combat := _combat(swarm)
	sp.sentry_duration = 2.5
	var shots := {"n": 0}
	combat.sentry_fired.connect(func(_a: Vector3, _b: Vector3) -> void: shots["n"] += 1)
	combat.cast(SpellBook.by_id(&"crystal_sentry"))
	check(combat.sentry_count() == 1, "a sentry should be planted")
	await _seconds(2.2)
	check(int(shots["n"]) >= 5, "it should keep firing, fired %d" % shots["n"])
	check(swarm.kills >= 2, "and kill enemies in range, killed %d" % swarm.kills)
	await _seconds(0.6)
	check(combat.sentry_count() == 0, "it should crumble after %.1f s" % sp.sentry_duration)


func test_radiant_aura_burns_and_grows() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.settings.health = 1000.0
	swarm.add_at(Vector3(0, 0, -2)) # 0: inside the still aura
	swarm.add_at(Vector3(0, 0, 5)) # 1: outside it
	var passives := _passives(swarm, _combat(swarm))
	player.passives = [&"radiant_aura"]
	near(passives.aura_radius(), sp.aura_radius_still, 0.01, "aura radius standing still")
	await _seconds(1.0)
	check(swarm.health_of(0) < 1000.0 - sp.aura_dps * 0.8, "the near enemy should burn, health %.0f" % swarm.health_of(0))
	check(is_equal_approx(swarm.health_of(1), 1000.0), "the far one should not")
	input.move = Vector2(0, 1)
	input.sprint = true
	await _seconds(0.5)
	check(passives.aura_radius() > sp.aura_radius_still + 1.5, "the aura should grow with speed, %.1f m" % passives.aura_radius())


func test_kindled_souls_chain() -> void:
	_floor()
	_place(Vector3.ZERO)
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.settings.health = 20.0
	var passives := _passives(swarm, _combat(swarm))
	var bursts := {"n": 0}
	passives.soul_burst.connect(func(_at: Vector3, _hits: int) -> void: bursts["n"] += 1)
	# Passive off: one kill is one kill.
	_grid(swarm, Vector3(-10, 0, -10))
	swarm.damage_sphere(Vector3(-10, 0.6, -10), 0.3, 1000.0)
	await _seconds(0.5)
	check(swarm.kills == 1, "without Kindled Souls a kill should stay one kill, %d died" % swarm.kills)
	# Passive on: the kill explodes and takes the crowd with it.
	player.passives = [&"kindled_souls"]
	_grid(swarm, Vector3(10, 0, -10))
	swarm.damage_sphere(Vector3(10, 0.6, -10), 0.3, 1000.0)
	await _seconds(1.5)
	check(swarm.kills == 10, "the kill should set off a chain through the second crowd, %d died in all" % swarm.kills)
	check(int(bursts["n"]) == 9, "every kill with the passive on should explode, %d did" % bursts["n"])


func test_slipstream_keeps_slide_speed() -> void:
	_floor()
	_place(Vector3(0, 0, 20))
	await _settle()
	var swarm := _swarm()
	swarm.settings.speed = 0.01
	swarm.settings.health = 1000.0
	swarm.add_at(Vector3(0.6, 0.0, 6.0)) # just off the slide's line
	_passives(swarm, _combat(swarm))
	player.passives = [&"slipstream"]
	input.move = Vector2(0, 1)
	await _seconds(0.6)
	input.crouch = true
	await _tick(3)
	var sliding := hspeed()
	check(player.state == Player.State.SLIDE, "should be sliding")
	await _seconds(1.2)
	check(player.state == Player.State.SLIDE and hspeed() > sliding - 0.2,
		"a slide on flat ground should keep its speed: %.2f -> %.2f" % [sliding, hspeed()])
	check(swarm.health_of(0) < 1000.0, "the slide should plow through the enemy in its way")
	check(absf(swarm.position_of(0).x) > 1.0, "and knock it aside, x = %.2f" % swarm.position_of(0).x)
	# No cooldown on the slide boost: stand up and slide again right away.
	input.crouch = false
	_place(Vector3(0, 0, 20))
	await _settle()
	await _seconds(0.6)
	input.crouch = true
	await _tick(2)
	var first := hspeed()
	input.crouch = false
	await _tick(2)
	input.crouch = true
	await _tick(2)
	check(hspeed() > first + s.slide_boost * 0.8 or hspeed() >= s.slide_boost_max_speed - 0.1,
		"a second slide straight away should be boosted too: %.2f -> %.2f" % [first, hspeed()])


func test_mirage_extra_blink_and_decoy() -> void:
	_floor()
	var swarm := _swarm()
	_passives(swarm, _combat(swarm))
	player.passives = [&"mirage"]
	_place(Vector3.ZERO)
	await _settle()
	check(player.max_blink_charges() == s.blink_charges + 1, "Mirage should add a blink charge")
	check(is_equal_approx(player.blink_charges, float(s.blink_charges + 1)), "and fill it, have %.2f" % player.blink_charges)
	swarm.add_at(Vector3(8, 0, 0))
	input.press(&"blink")
	await _tick(2)
	if not check(swarm.decoy != null, "a blink should leave a decoy"):
		return
	check(swarm.goal_position().distance_to(Vector3.ZERO) < 0.5, "enemies should head for the decoy where the blink began")
	await _seconds(1.5)
	var p := swarm.position_of(0)
	check(p.x < 6.5 and absf(p.z) < 1.5, "the enemy should walk toward the decoy, not you, at %s" % p)
	await _seconds(sp.mirage_decoy_time - 1.3)
	check(swarm.decoy == null, "the decoy should fade after %.1f s" % sp.mirage_decoy_time)
