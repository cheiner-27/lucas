class_name Player
extends CharacterBody3D
## First-person wizard movement.
##
## Each physics tick reads one InputFrame and runs a small state machine:
## GROUND, AIR, WALL_RUN, SLIDE, BLINK, MANTLE, GRAPPLE, BURROW. All tuning
## lives in MovementSettings. Feel effects (camera, staff, sound, HUD) listen
## to the signals below instead of living in here, so this file stays about
## motion.
##
## Crafted spells that move you arrive in the InputFrame like any other button
## and are carried out here: Void Tether, Eclipse Step, Quake's slam, Updraft,
## Blast Jump, Steam Jet, Meteor Dive, Stone Spring, Burrow, Flash Step and
## Rolling Boulder (the ROLL state). Their damage and the things they leave in
## the world (Stone Spring's pyramid) are SpellCombat's job, through the
## signals. Spells placed in the world move you through the public helpers
## (launch_up, push, speed_burst, boost_speed, rail_push, recall_to,
## make_ethereal). The movement passives change speeds and blinks here:
## Radiant Aura, Body Surf, Afterimage and Steadfast.

signal jumped(kind: StringName) ## &"ground", &"air" or &"wall"
signal landed(impact_speed: float)
signal blink_started(direction: Vector3)
signal blink_ended
signal wallrun_started(side: int)
signal wallrun_ended
signal slide_started
signal slide_ended
signal mantle_started(height: float)
signal stepped(height: float)
signal respawned
signal grapple_started(anchor: Vector3)
signal grapple_ended
signal eclipse_stepped(from: Vector3, to: Vector3)
## Quake goes off here: right away on the ground, or where you land after the
## slam when cast in the air. `impact_speed` is how fast you hit the ground.
signal quake_released(at: Vector3, impact_speed: float)
signal updraft_cast(at: Vector3)
## Blast Jump went off under your feet at `at`.
signal blast_jumped(at: Vector3)
signal steam_jet_started
signal meteor_dive_started(target: Vector3)
## Meteor Dive hit the ground (or ran out of time in the air) at `at`.
signal meteor_landed(at: Vector3, impact_speed: float)
## Stone Spring launched you; its pillar rises from `base`, `height` tall.
signal stone_spring_cast(base: Vector3, height: float)
signal burrow_started(from: Vector3, to: Vector3)
signal burrow_ended(at: Vector3)
signal flash_step_started(direction: Vector3)
signal flash_stepped(from: Vector3, to: Vector3)
signal roll_started(direction: Vector3)
signal roll_ended(at: Vector3)

enum State { GROUND, AIR, WALL_RUN, SLIDE, BLINK, MANTLE, GRAPPLE, BURROW, ROLL }
enum SprintMode { HOLD, TOGGLE, ALWAYS }

const STATE_NAMES: PackedStringArray = ["Ground", "Air", "Wall run", "Slide", "Blink", "Mantle", "Grapple", "Burrow", "Roll"]
## Spell ids (SpellBook) this file knows how to cast. Others are ignored here.
const TETHER := &"void_tether"
const ECLIPSE := &"eclipse_step"
const QUAKE := &"quake"
const UPDRAFT := &"updraft"
const BLAST_JUMP := &"blast_jump"
const STEAM_JET := &"steam_jet"
const METEOR_DIVE := &"meteor_dive"
const STONE_SPRING := &"stone_spring"
const BURROW := &"burrow"
const FLASH_STEP := &"flash_step"
const ROLLING_BOULDER := &"rolling_boulder"
## Passives that change how you move.
const RADIANT_AURA := &"radiant_aura"
const BODY_SURF := &"body_surf"
const AFTERIMAGE := &"afterimage"
const STEADFAST := &"steadfast"
## Steadfast: turning faster than this (degrees a second) is not a straight
## line, so it builds no stacks.
const STEADFAST_STRAIGHT := 30.0
## Burrowing runs this far below the line between where you go under and
## where you come up, which keeps your eyes just above the ground.
const BURROW_DEPTH := 1.52
## Aimed spells ignore surfaces closer than this, such as the floor at your feet.
const SPELL_MIN_RANGE := 2.5
const RADIUS := 0.4
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const STAND_EYE := 1.62
const CROUCH_EYE := 0.82
const WORLD_MASK := 1
const KILL_Y := -60.0
## Upward speed bleeds off this fast during a wall run, so hitting a wall
## mid-jump curves you along it instead of launching you up it.
const WALLRUN_UP_DAMPING := 9.0
## Gentle pull toward the wall so curved walls keep you attached.
const WALLRUN_STICK := 1.5
## A mantle within this long of a wall stopping you still has the speed you
## had before the bump to spend on the climb.
const MANTLE_BUMP_MEMORY := 0.35
## A slope's normal is kept this long after you step off it onto something
## flat, so the lip at the top of a kicker (where the flat-bottomed body
## stands on the edge for a moment) does not erase the rise it gave you.
const SLOPE_MEMORY := 0.15
## Surfaces whose normal points up less than this are walls you can run on.
const WALL_RUN_MAX_NORMAL_Y := 0.35
## Surf ramps are steeper than floor_max_angle but less steep than a wall. A
## touch gives surf grip (settings.surf_accel) for this long.
const SURF_GRIP_TIME := 0.1

@export var settings: MovementSettings
## Numbers for the spells the player carries out (Void Tether, Eclipse Step,
## Quake's slam).
@export var spell_settings: SpellSettings

## Where input comes from. Leave empty to read keyboard, mouse and gamepad.
## Tests and the demo recorder plug ScriptedInput.next_frame in here.
var input_provider: Callable
## False while a menu is open: devices are ignored and the wizard coasts.
var input_enabled := true
## False while something else owns the mouse and right stick (the spell
## radial): the view holds still but movement keys still work.
var look_enabled := true
var sprint_mode: SprintMode = SprintMode.HOLD

var state: State = State.AIR
var state_time := 0.0
var look_yaw := 0.0
var look_pitch := 0.0
var air_jumps_left := 1
var blink_charges := 2.0
var crouched := false
var sprinting := false
## Horizontal unit normal of the wall being run on (or last run on).
var wall_normal := Vector3.ZERO
## The point Void Tether is reeling you toward.
var grapple_anchor := Vector3.ZERO
## The passive spells switched on (SpellBook ids). main.gd keeps them in step
## with the crafter: the passive slot, or every passive on the hotbar.
var passives: Array[StringName] = []
## True while burrowed, rolling in Rolling Boulder or in Void Form: enemies
## can't touch you. Burrowing sets it; the rest are read here.
var untouchable := false:
	get:
		return untouchable or state == State.ROLL or ethereal_left > 0.0
## Seconds of Void Form left.
var ethereal_left := 0.0
## Steadfast's stacks, falling off continuously (see steadfast_count).
var steadfast_stacks := 0.0
## Seconds of Steam Jet thrust left.
var jet_left := 0.0
var last_frame := InputFrame.new()

var _jump_buffer := 0.0
var _coyote := 0.0
var _wall_coyote := 0.0
var _wall_coyote_normal := Vector3.ZERO
var _wall_d := 0.0
var _has_blocked_wall := false
var _blocked_wall_normal := Vector3.ZERO
var _blocked_wall_d := 0.0
var _wall_pull_away := 0.0
var _blink_cooldown := 0.0
var _blink_dir := Vector3.FORWARD
var _blink_traveled := 0.0
var _blink_entry_speed := 0.0
## The BLINK state carries both the blink and Flash Step: how far, how fast
## and at least how fast you leave it, which one it is, and where it began.
var _dash_distance := 9.0
var _dash_speed := 75.0
var _dash_exit := 15.0
var _dash_kind := &"blink"
var _dash_from := Vector3.ZERO
## Meteor Dive: on a fixed arc to its target, exploding on landing.
var _diving := false
var _dive_left := 0.0
var _burrow_from := Vector3.ZERO
var _burrow_to := Vector3.ZERO
var _burrow_t := 0.0
var _burrow_speed := 0.0
## Rolling Boulder: the way you roll and how fast.
var _roll_dir := Vector3.FORWARD
var _roll_speed := 0.0
## A speed boost (From the Depths, Starfall): extra top speed as a share of
## normal, and how much longer it lasts.
var _boost_share := 0.0
var _boost_left := 0.0
## Steadfast: distance gone in a straight line toward the next stack, and the
## way you were heading last tick.
var _straight := 0.0
var _heading := Vector3.ZERO
var _slide_boost_cooldown := 0.0
## Lightrail: the top slide speed it pushed you toward this tick.
var _rail_cap := 0.0
## Horizontal speed at the last landing, and how much longer a slide started
## now still counts as a landing slide.
var _land_speed := 0.0
var _land_left := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_t := 0.0
var _mantle_time := 0.25
var _mantle_exit := Vector3.ZERO
## Horizontal speed a wall took from you recently, and how much longer a
## mantle may still use it.
var _bump_speed := 0.0
var _bump_left := 0.0
## The floor you were last on, so leaving an upslope (a kicker) keeps the
## rise it was giving you.
var _floor_normal := Vector3.UP
var _slope_left := 0.0
var _surf_left := 0.0
var _sprint_toggled := false
var _grapple_stuck := 0.0
## Quake was cast in the air: falling fast, and the blast goes off on landing.
var _slamming := false
var _requested_spell: StringName = &""
var _spawn := Transform3D.IDENTITY
var _latched: Dictionary = {}
## Spell id to the function that casts it (see cast_spell).
var _casts: Dictionary = {}
var _exclude: Array[RID] = []
## A cylinder, not a capsule: the flat bottom stands on ledge edges and
## steps up curbs cleanly, where a capsule's round bottom would slide off.
var _shape: CylinderShape3D
var _stand_probe := CylinderShape3D.new()
var _crouch_probe := CylinderShape3D.new()

@onready var _collider: CollisionShape3D = $Collision


func _ready() -> void:
	if settings == null:
		settings = MovementSettings.new()
	if spell_settings == null:
		spell_settings = SpellSettings.new()
	_shape = (_collider.shape as CylinderShape3D).duplicate()
	_collider.shape = _shape
	_stand_probe.radius = RADIUS - 0.02
	_stand_probe.height = STAND_HEIGHT - 0.04
	_crouch_probe.radius = RADIUS - 0.02
	_crouch_probe.height = CROUCH_HEIGHT - 0.04
	_exclude = [get_rid()]
	collision_layer = 2
	collision_mask = WORLD_MASK
	floor_max_angle = deg_to_rad(50.0)
	floor_constant_speed = true
	floor_block_on_wall = true
	look_yaw = rotation.y
	rotation = Vector3(0.0, look_yaw, 0.0)
	_spawn = global_transform
	_set_crouched(false)
	air_jumps_left = settings.air_jumps
	blink_charges = float(max_blink_charges())
	_casts = {
		TETHER: _start_grapple, ECLIPSE: _eclipse_step, QUAKE: _start_quake, UPDRAFT: _updraft,
		BLAST_JUMP: _blast_jump, STEAM_JET: _steam_jet, METEOR_DIVE: _meteor_dive,
		STONE_SPRING: _stone_spring, BURROW: _burrow, FLASH_STEP: _flash_step, ROLLING_BOULDER: _start_roll,
	}


func has_passive(id: StringName) -> bool:
	return passives.has(id)


## Blink charges you can hold: one more with Afterimage on.
func max_blink_charges() -> int:
	return settings.blink_charges + (1 if has_passive(AFTERIMAGE) else 0)


## Your top speeds (walk, sprint, slide, wall run) are multiplied by this:
## Radiant Aura, Steadfast's stacks and any speed boost add to it.
func speed_scale() -> float:
	var k := 1.0 + _boost_share
	if has_passive(RADIANT_AURA):
		k += spell_settings.aura_speed_bonus
	k += steadfast_count() * spell_settings.steadfast_speed
	return k


# --- Input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or input_provider.is_valid():
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and look_enabled:
		var sens := deg_to_rad(GameSettings.mouse_sensitivity)
		var invert := -1.0 if GameSettings.invert_y else 1.0
		look_yaw = wrapf(look_yaw - motion.screen_relative.x * sens, -PI, PI)
		look_pitch = clampf(look_pitch - motion.screen_relative.y * sens * invert, -deg_to_rad(89.0), deg_to_rad(89.0))
		return
	for action: StringName in [&"jump", &"blink", &"crouch", &"sprint"]:
		if event.is_action_pressed(action):
			_latched[action] = true


func _process(delta: float) -> void:
	if not input_enabled or not look_enabled or input_provider.is_valid():
		return
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick.length_squared() > 0.0:
		var curved := stick * stick.length()
		var speed := deg_to_rad(GameSettings.gamepad_look_speed)
		var invert := -1.0 if GameSettings.invert_y else 1.0
		look_yaw = wrapf(look_yaw - curved.x * speed * delta, -PI, PI)
		look_pitch = clampf(look_pitch - curved.y * speed * 0.65 * invert * delta, -deg_to_rad(89.0), deg_to_rad(89.0))


func _physics_process(delta: float) -> void:
	var frame: InputFrame
	if input_provider.is_valid():
		frame = input_provider.call(delta)
	else:
		frame = _sample_devices()
	simulate(frame, delta)


func _sample_devices() -> InputFrame:
	var f := InputFrame.new()
	f.yaw = look_yaw
	f.pitch = look_pitch
	if not input_enabled:
		_latched.clear()
		_requested_spell = &""
		return f
	f.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	f.jump_held = Input.is_action_pressed(&"jump")
	f.sprint_held = Input.is_action_pressed(&"sprint")
	f.crouch_held = Input.is_action_pressed(&"crouch")
	f.jump_pressed = _latched.has(&"jump")
	f.blink_pressed = _latched.has(&"blink")
	f.crouch_pressed = _latched.has(&"crouch")
	f.sprint_pressed = _latched.has(&"sprint")
	f.spell = _requested_spell
	_latched.clear()
	_requested_spell = &""
	return f


## Cast a crafted spell on the next tick, the way a key press is latched.
## Spells without movement logic are ignored by the player.
func request_spell(spell_id: StringName) -> void:
	_requested_spell = spell_id


# --- Simulation ---------------------------------------------------------------

## Advance the wizard by one tick. Safe to call directly for replays and tests.
func simulate(f: InputFrame, delta: float) -> void:
	last_frame = f
	look_yaw = f.yaw
	look_pitch = f.pitch
	rotation = Vector3(0.0, look_yaw, 0.0)
	state_time += delta
	floor_snap_length = settings.step_height + 0.05
	_tick_timers(delta)
	if f.jump_pressed:
		_jump_buffer = settings.jump_buffer_time
	_update_sprint(f)
	if f.spell != &"":
		cast_spell(f.spell)
	if f.blink_pressed and can_blink():
		_start_blink()
	if jet_left > 0.0:
		_tick_jet(delta)
	var speed_before := horizontal_velocity().length()
	_tick_state(delta)
	_note_wall_bump(speed_before)
	if global_position.y < KILL_Y:
		respawn()


func _tick_state(delta: float) -> void:
	match state:
		State.GROUND:
			_tick_ground(delta)
		State.AIR:
			_tick_air(delta)
		State.WALL_RUN:
			_tick_wall_run(delta)
		State.SLIDE:
			_tick_slide(delta)
		State.BLINK:
			_tick_blink(delta)
		State.MANTLE:
			_tick_mantle(delta)
		State.GRAPPLE:
			_tick_grapple(delta)
		State.BURROW:
			_tick_burrow(delta)
		State.ROLL:
			_tick_roll(delta)


## A wall just took speed from you: remember it for a mantle. Pressing on
## into the wall loses a little every tick, which must not keep an old,
## bigger bump alive.
func _note_wall_bump(speed_before: float) -> void:
	if state != State.MANTLE and is_on_wall() and horizontal_velocity().length() < speed_before - 0.5:
		if _bump_left <= 0.0 or speed_before >= _bump_speed:
			_bump_speed = speed_before
			_bump_left = MANTLE_BUMP_MEMORY


func _tick_timers(delta: float) -> void:
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	_wall_coyote = maxf(_wall_coyote - delta, 0.0)
	_blink_cooldown = maxf(_blink_cooldown - delta, 0.0)
	_slide_boost_cooldown = maxf(_slide_boost_cooldown - delta, 0.0)
	_land_left = maxf(_land_left - delta, 0.0)
	_bump_left = maxf(_bump_left - delta, 0.0)
	_slope_left = maxf(_slope_left - delta, 0.0)
	_surf_left = maxf(_surf_left - delta, 0.0)
	ethereal_left = maxf(ethereal_left - delta, 0.0)
	_boost_left = maxf(_boost_left - delta, 0.0)
	if _boost_left <= 0.0:
		_boost_share = 0.0
	_tick_steadfast(delta)
	var max_charges := float(max_blink_charges())
	if blink_charges < max_charges:
		blink_charges = minf(blink_charges + delta / settings.blink_recharge_time, max_charges)
	else:
		blink_charges = max_charges


func _update_sprint(f: InputFrame) -> void:
	var moving := f.move.length() > 0.2
	var forwardish := moving and f.move.normalized().y >= cos(deg_to_rad(settings.sprint_max_angle))
	match sprint_mode:
		SprintMode.HOLD:
			sprinting = f.sprint_held and forwardish
		SprintMode.TOGGLE:
			if f.sprint_pressed:
				_sprint_toggled = not _sprint_toggled
			if not moving:
				_sprint_toggled = false
			sprinting = _sprint_toggled and forwardish
		_:
			sprinting = forwardish
	if crouched:
		sprinting = false


# --- Ground -------------------------------------------------------------------

func _tick_ground(delta: float) -> void:
	air_jumps_left = settings.air_jumps
	_has_blocked_wall = false
	var f := last_frame
	if f.crouch_held:
		if f.crouch_pressed and _slide_entry_speed() >= settings.slide_start_speed:
			_start_slide()
			_tick_slide(delta)
			return
		_set_crouched(true)
	elif crouched and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	if _jump_buffer > 0.0:
		_ground_jump()
		_tick_air(delta)
		return
	var target := settings.run_speed
	if crouched:
		target = settings.crouch_speed
	elif sprinting:
		target = settings.sprint_speed
	_accelerate_ground(_wish_dir(), target * speed_scale(), delta)
	velocity.y = 0.0
	if horizontal_velocity().length() > 4.0 and _try_mantle(settings.step_height + 0.02, settings.vault_max_height):
		return
	_move_on_ground(delta)
	if not is_on_floor():
		_leave_ground()


func _accelerate_ground(wish: Vector3, target_speed: float, delta: float) -> void:
	var h := horizontal_velocity()
	var speed := h.length()
	var amount := wish.length()
	if amount > 0.01:
		var wish_dir := wish / amount
		var wish_speed := target_speed * amount
		if speed > wish_speed and h.dot(wish_dir) > 0.0:
			# Carrying extra momentum: steer toward the input and bleed speed gently.
			var new_speed := move_toward(speed, wish_speed, settings.overspeed_decel * delta)
			var dir := (h / speed).slerp(wish_dir, clampf(settings.overspeed_turn_rate * delta, 0.0, 1.0))
			h = dir.normalized() * new_speed
		else:
			h = h.move_toward(wish_dir * wish_speed, settings.ground_accel * delta)
	else:
		h = h.move_toward(Vector3.ZERO, settings.ground_decel * delta)
	_set_hvel(h)


func _move_on_ground(delta: float) -> void:
	var step := horizontal_velocity() * delta
	if step.length_squared() > 0.000001 and _try_step_up(step):
		return
	var y_before := global_position.y
	move_and_slide()
	var dy := global_position.y - y_before
	if is_on_floor():
		_note_floor(get_floor_normal())
		if dy < -0.1:
			stepped.emit(dy)


## Remember the floor under you; a slope outlives flat ground for SLOPE_MEMORY.
func _note_floor(n: Vector3) -> void:
	var sloped := n.y < 0.995
	if sloped or _slope_left <= 0.0:
		_floor_normal = n
		_slope_left = SLOPE_MEMORY if sloped else 0.0


## Walked or slid off the ground without jumping. Running up a slope you were
## rising with it, so off the top of a ramp (a kicker) that rise carries on
## and launches you, as in Source.
func _leave_ground() -> void:
	_coyote = settings.coyote_time
	velocity.y = maxf(velocity.y, _slope_rise())
	_change_state(State.AIR)


## How fast your horizontal velocity carries you up the floor you were last
## on: positive running uphill, zero on the flat or going down.
func _slope_rise() -> float:
	var n := _floor_normal
	if n.y < 0.2:
		return 0.0
	var h := horizontal_velocity()
	return maxf(-(n.x * h.x + n.z * h.z) / n.y, 0.0)


## Walk up short ledges instead of stopping dead: lift, move, drop.
## The probe reaches at least 15 cm forward so the body lands squarely on the
## step's flat top, even when this tick's motion is tiny.
func _try_step_up(motion: Vector3) -> bool:
	var col := KinematicCollision3D.new()
	var xf := global_transform
	if not test_move(xf, motion, col, safe_margin, false, 4):
		return false
	var blocked := false
	for i in col.get_collision_count():
		if col.get_normal(i).y < 0.7:
			blocked = true # the floor under us also reports; look for a wall-like hit
	if not blocked:
		return false
	var reach := Vector3(motion.x, 0.0, motion.z).normalized() * maxf(motion.length(), 0.15)
	var lift := Vector3.UP * settings.step_height
	if test_move(xf, lift):
		return false
	var raised := Transform3D(xf.basis, xf.origin + lift)
	if test_move(raised, reach):
		return false # still blocked when lifted: a wall, not a step
	var over := Transform3D(xf.basis, raised.origin + reach)
	if not test_move(over, Vector3.DOWN * (settings.step_height + 0.02), col):
		return false # nothing to stand on
	if col.get_normal().y < 0.7:
		return false
	var landed_at := over.origin + col.get_travel()
	var rise := landed_at.y - xf.origin.y
	if rise < 0.02:
		return false
	global_position = landed_at
	stepped.emit(rise)
	return true


func _ground_jump() -> void:
	# Jumping off an upslope adds the rise it was giving you.
	velocity.y = _jump_velocity(settings.jump_height) + _slope_rise()
	_jump_buffer = 0.0
	_coyote = 0.0
	if crouched and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	_change_state(State.AIR)
	jumped.emit(&"ground")


func _jump_velocity(height: float) -> float:
	return sqrt(2.0 * settings.gravity * height)


# --- Air ----------------------------------------------------------------------

func _tick_air(delta: float) -> void:
	var f := last_frame
	if _diving:
		_tick_dive(delta)
	elif _jump_buffer > 0.0:
		_buffered_air_jump(f)
	var g := settings.gravity
	if velocity.y < 0.0 and not _diving:
		g *= settings.fall_gravity_multiplier
	if jet_left <= 0.0: # Steam Jet holds gravity off
		velocity.y = maxf(velocity.y - g * delta, -settings.max_fall_speed)
	if not _diving:
		_accelerate_air(_wish_dir(), delta)
	if crouched and not f.crouch_held and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	if not _diving and _try_mantle(0.2, settings.mantle_max_height):
		return
	var vy := velocity.y
	_move_and_surf()
	if is_on_floor():
		_land(-vy)
		return
	if not _diving:
		_try_start_wall_run()


## Move through the air the way Source does, so slopes too steep to stand on
## can be surfed: whatever part of your velocity runs into a surface you
## touched is taken out, and the rest carries on along it. Gravity then pulls
## you along a ramp instead of straight down its face, and strafing into the
## ramp turns into speed along it. Godot's own floor_block_on_wall would only
## cancel the sideways part and leave the fall untouched, so it is off here.
func _move_and_surf() -> void:
	floor_block_on_wall = false
	move_and_slide()
	floor_block_on_wall = true
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		var into := velocity.dot(n)
		# Ceilings stay move_and_slide's job.
		if n.y > -0.05 and into < 0.0:
			velocity -= n * into
		if n.y > WALL_RUN_MAX_NORMAL_Y and n.y < cos(floor_max_angle):
			_surf_left = SURF_GRIP_TIME


## A Meteor Dive flies its arc untouched; it goes off on landing, or in
## mid-air if something kept it from coming down.
func _tick_dive(delta: float) -> void:
	_dive_left -= delta
	if _dive_left <= 0.0:
		_diving = false
		meteor_landed.emit(global_position, -velocity.y)


## A jump pressed in the air (or just before): off the ground you just left,
## off the wall you just left, or else a double jump.
func _buffered_air_jump(f: InputFrame) -> void:
	if _coyote > 0.0:
		_ground_jump()
	elif _wall_coyote > 0.0:
		_wall_jump(_wall_coyote_normal)
	elif f.jump_pressed and air_jumps_left > 0 and not _about_to_land():
		_air_jump()


## True when falling and the ground is close enough that a jump pressed now
## would still be inside the buffer window on landing. Pressing jump a hair
## early then gives a ground jump instead of wasting the double jump.
func _about_to_land() -> bool:
	if velocity.y >= 0.0:
		return false
	var reach := -velocity.y * settings.jump_buffer_time + 0.05
	return _height_above_ground(reach + 0.1) <= reach


## Source-style air acceleration (CGameMovement::AirAccelerate). Only the
## part of your velocity along your input is pushed, and only up to
## air_strafe_cap, so holding forward adds nothing once you are moving.
## Strafe while turning the mouse the same way and that part stays near
## zero, so every tick adds speed at right angles to your motion: you curve
## and speed up. There is no speed limit, as in Source.
func _accelerate_air(wish: Vector3, delta: float) -> void:
	var amount := wish.length()
	if amount < 0.01:
		return
	var wish_dir := wish / amount
	var wish_speed := settings.run_speed * amount
	var h := horizontal_velocity()
	var add := minf(settings.air_strafe_cap, wish_speed) - h.dot(wish_dir)
	if add <= 0.0:
		return
	var accel := settings.surf_accel if _surf_left > 0.0 else settings.air_strafe_accel
	_set_hvel(h + wish_dir * minf(accel * wish_speed * delta, add))


func _air_jump() -> void:
	air_jumps_left -= 1
	_jump_buffer = 0.0
	velocity.y = maxf(velocity.y, _jump_velocity(settings.double_jump_height))
	var wish := _wish_dir()
	if wish.length() > 0.2:
		var h := horizontal_velocity()
		var r := settings.double_jump_redirect
		var speed := maxf(h.length(), settings.double_jump_speed * wish.length())
		var redirected := h.lerp(wish.normalized() * speed, r)
		if redirected.length() > 0.01:
			redirected = redirected.normalized() * lerpf(h.length(), speed, r)
		_set_hvel(redirected)
	jumped.emit(&"air")


func _land(impact_speed: float) -> void:
	if _slamming:
		_slamming = false
		quake_released.emit(global_position, impact_speed)
	if _diving:
		_diving = false
		meteor_landed.emit(global_position, impact_speed)
	air_jumps_left = settings.air_jumps
	_has_blocked_wall = false
	_wall_coyote = 0.0
	_slope_left = 0.0
	_note_floor(get_floor_normal())
	if state_time > 0.06 or impact_speed > 2.0:
		landed.emit(impact_speed)
	_land_speed = horizontal_velocity().length()
	_land_left = settings.slide_land_window
	if last_frame.crouch_held and horizontal_velocity().length() >= settings.slide_start_speed:
		_start_slide()
		return
	_change_state(State.GROUND)
	if _jump_buffer > 0.0:
		_ground_jump() # buffered jump: chains keep their momentum


# --- Wall run -----------------------------------------------------------------

func _try_start_wall_run() -> bool:
	if last_frame.move.y < 0.1:
		return false
	var hit := _probe_wall_sides()
	if hit.is_empty():
		return false
	var n: Vector3 = hit["normal"]
	var p: Vector3 = hit["position"]
	if _is_blocked_wall(n, p):
		return false
	var h := horizontal_velocity()
	var along := h - n * h.dot(n)
	if along.length() < settings.wallrun_min_speed:
		return false
	if forward_dir().dot(-n) > 0.8:
		return false # facing straight into it: that's a mantle, not a run
	if _height_above_ground() < settings.wallrun_min_height:
		return false
	wall_normal = n
	_wall_d = n.dot(p)
	_wall_pull_away = 0.0
	_set_hvel(along)
	velocity.y = clampf(velocity.y, settings.wallrun_entry_min_vy, settings.wallrun_entry_max_vy)
	air_jumps_left = settings.air_jumps
	_change_state(State.WALL_RUN)
	wallrun_started.emit(wall_side())
	return true


func _tick_wall_run(delta: float) -> void:
	var f := last_frame
	var hit := _probe_toward(-wall_normal)
	if hit.is_empty() or (hit["normal"] as Vector3).dot(wall_normal) < 0.7:
		_end_wall_run(true) # ran off the end, or around a sharp corner
		_tick_air(delta)
		return
	wall_normal = hit["normal"]
	_wall_d = wall_normal.dot(hit["position"])
	if _jump_buffer > 0.0:
		_wall_jump(wall_normal)
		_tick_air(delta)
		return
	if _wish_dir().dot(wall_normal) > 0.5:
		_wall_pull_away += delta
	else:
		_wall_pull_away = 0.0
	if f.crouch_pressed or state_time > settings.wallrun_duration or _wall_pull_away > 0.1:
		_end_wall_run(true)
		_tick_air(delta)
		return
	var h := horizontal_velocity()
	var along := h - wall_normal * h.dot(wall_normal)
	var speed := along.length()
	var dir: Vector3
	if speed > 0.1:
		dir = along / speed
	else:
		var fwd := forward_dir()
		dir = (fwd - wall_normal * fwd.dot(wall_normal)).normalized()
	if f.move.y > 0.1:
		var run_speed := settings.wallrun_speed * speed_scale()
		var rate := settings.wallrun_accel if speed < run_speed else settings.overspeed_decel
		speed = move_toward(speed, run_speed, rate * delta)
	else:
		speed = move_toward(speed, 0.0, settings.wallrun_decel * delta)
	if speed < settings.wallrun_min_speed * 0.5:
		_end_wall_run(true)
		_tick_air(delta)
		return
	var t := clampf(state_time / settings.wallrun_duration, 0.0, 1.0)
	var gravity_scale := lerpf(settings.wallrun_gravity_start, settings.wallrun_gravity_end, t * t * t)
	if velocity.y > 0.0:
		velocity.y = maxf(velocity.y - WALLRUN_UP_DAMPING * delta, 0.0)
	velocity.y = maxf(velocity.y - settings.gravity * gravity_scale * delta, -settings.wallrun_max_slide_speed)
	_set_hvel(dir * speed - wall_normal * WALLRUN_STICK)
	var vy := velocity.y
	move_and_slide()
	if is_on_floor():
		_end_wall_run(false)
		_land(-vy)


func _end_wall_run(allow_coyote: bool) -> void:
	_block_wall(wall_normal, _wall_d)
	if allow_coyote:
		_wall_coyote = settings.walljump_coyote_time
		_wall_coyote_normal = wall_normal
	_set_hvel(horizontal_velocity() + wall_normal * 0.5)
	_change_state(State.AIR)


func _wall_jump(n: Vector3) -> void:
	var h := horizontal_velocity()
	var out := h - n * h.dot(n) + n * settings.walljump_push
	var look := forward_dir()
	if look.dot(n) > -0.3:
		var speed := out.length()
		var bent := out.lerp(look * speed, settings.walljump_look_influence)
		if bent.length() > 0.01:
			out = bent.normalized() * speed
	# Looking along the wall may bend the launch, but never weakens the push off it.
	var away := out.dot(n)
	if away < settings.walljump_push:
		out += n * (settings.walljump_push - away)
	_set_hvel(out)
	velocity.y = maxf(velocity.y, settings.walljump_up)
	_jump_buffer = 0.0
	_wall_coyote = 0.0
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	_change_state(State.AIR)
	jumped.emit(&"wall")


## +1 if the current wall is on the camera's right, -1 if on the left.
func wall_side() -> int:
	var right := forward_dir().cross(Vector3.UP)
	return 1 if right.dot(-wall_normal) >= 0.0 else -1


func _probe_wall_sides() -> Dictionary:
	var h := horizontal_velocity()
	var fwd := h.normalized() if h.length() > 1.0 else forward_dir()
	var right := fwd.cross(Vector3.UP).normalized()
	var best := {}
	for side: float in [-1.0, 1.0]:
		var hit := _probe_toward(right * side)
		if not hit.is_empty() and (best.is_empty() or float(hit["distance"]) < float(best["distance"])):
			best = hit
	return best


## Fan of three rays toward dir at chest height. Returns the closest
## near-vertical surface as {normal (horizontal), position, distance}.
func _probe_toward(dir: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * (_shape.height * 0.55)
	var reach := RADIUS + settings.wallrun_detect_distance
	var best := {}
	for angle: float in [0.0, 30.0, -30.0]:
		var ray_dir := dir.rotated(Vector3.UP, deg_to_rad(angle))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + ray_dir * reach, WORLD_MASK, _exclude)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if absf(n.y) > WALL_RUN_MAX_NORMAL_Y:
			continue
		var pos: Vector3 = hit["position"]
		var dist := origin.distance_to(pos)
		if best.is_empty() or dist < float(best["distance"]):
			best = {"normal": Vector3(n.x, 0.0, n.z).normalized(), "position": pos, "distance": dist}
	return best


func _block_wall(n: Vector3, d: float) -> void:
	_has_blocked_wall = true
	_blocked_wall_normal = n
	_blocked_wall_d = d


## The wall you just left can't be run again until you touch the ground or
## another wall. Stops infinite climbing by hopping on one wall.
func _is_blocked_wall(n: Vector3, p: Vector3) -> bool:
	return _has_blocked_wall and n.dot(_blocked_wall_normal) > 0.9 and absf(n.dot(p) - _blocked_wall_d) < 0.75


func _height_above_ground(max_dist: float = 4.0) -> float:
	var from := global_position + Vector3.UP * 0.05
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * max_dist, WORLD_MASK, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return max_dist
	return global_position.y - (hit["position"] as Vector3).y


# --- Slide --------------------------------------------------------------------

func _start_slide() -> void:
	var h := horizontal_velocity()
	var current := h.length()
	var dir := h / current if current > 0.1 else forward_dir()
	var speed := _slide_entry_speed()
	# The boost comes once per cooldown, but always on a landing slide (so
	# slide-hop chains keep it).
	if _land_left > 0.0 or _slide_boost_cooldown <= 0.0:
		var k := speed_scale()
		speed = minf(speed + settings.slide_boost * k, maxf(speed, settings.slide_boost_max_speed * k))
		_slide_boost_cooldown = settings.slide_boost_cooldown
	_land_left = 0.0
	_set_hvel(dir * speed)
	_set_crouched(true)
	_change_state(State.SLIDE)
	slide_started.emit()


## The speed a slide started now begins at, before its boost: your speed, or
## within slide_land_window of landing the speed you landed with, if that was
## more.
func _slide_entry_speed() -> float:
	var speed := horizontal_velocity().length()
	return maxf(speed, _land_speed) if _land_left > 0.0 else speed


func _tick_slide(delta: float) -> void:
	var f := last_frame
	air_jumps_left = settings.air_jumps
	_has_blocked_wall = false
	if _jump_buffer > 0.0:
		_ground_jump() # slide-jump keeps all the slide's speed
		_tick_air(delta)
		return
	if not f.crouch_held and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
		_change_state(State.GROUND)
		_tick_ground(delta)
		return
	var h := horizontal_velocity()
	var n := get_floor_normal() if is_on_floor() else Vector3.UP
	var downhill := Vector3.DOWN - n * Vector3.DOWN.dot(n)
	h += Vector3(downhill.x, 0.0, downhill.z) * settings.gravity * settings.slide_slope_gravity * delta
	# No friction while the slide is new (slide_glide_time); Body Surf leaves
	# only a little of it.
	if state_time >= settings.slide_glide_time:
		var friction := settings.slide_friction
		if has_passive(BODY_SURF):
			friction *= spell_settings.surf_friction_share
		h = h.move_toward(Vector3.ZERO, friction * delta)
	var wish := _wish_dir()
	if wish.length() > 0.1 and h.length() > 0.5 and h.dot(wish) > 0.0:
		var dir := h.normalized().slerp(wish.normalized(), clampf(settings.slide_steer * delta, 0.0, 1.0))
		h = dir.normalized() * h.length()
	h = h.limit_length(maxf(settings.slide_max_speed * speed_scale(), _rail_cap))
	_rail_cap = 0.0
	_set_hvel(h)
	velocity.y = 0.0
	_move_on_ground(delta)
	if not is_on_floor():
		_leave_ground()
	elif horizontal_velocity().length() < settings.slide_end_speed:
		_change_state(State.GROUND)


# --- Blink --------------------------------------------------------------------

func can_blink() -> bool:
	return blink_charges >= 1.0 and _blink_cooldown <= 0.0 and state != State.BLINK \
		and not _busy()


func _start_blink() -> void:
	blink_charges -= 1.0
	_blink_cooldown = settings.blink_cooldown
	_dash(_blink_direction(), settings.blink_distance, settings.blink_duration, settings.blink_exit_speed, &"blink")
	blink_started.emit(_blink_dir)


## Enter the BLINK state: `distance` meters along `dir` in `duration`
## seconds, stopping at walls, leaving at `exit_speed` or the speed you came
## in with, whichever is faster. Blinks and Flash Step both use it.
func _dash(dir: Vector3, distance: float, duration: float, exit_speed: float, kind: StringName) -> void:
	_blink_dir = dir
	_blink_entry_speed = maxf(velocity.dot(dir), 0.0)
	_blink_traveled = 0.0
	_dash_distance = distance
	_dash_speed = distance / duration
	_dash_exit = exit_speed
	_dash_kind = kind
	_dash_from = global_position
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	if crouched and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	_change_state(State.BLINK)


## Forward (or no input) blinks where you look, clamped so you can blink up
## onto ledges but never into the floor. Other inputs blink flat that way.
func _blink_direction() -> Vector3:
	var m := last_frame.move
	if m.length() < 0.25 or m.normalized().y > 0.7:
		var p := clampf(look_pitch, -deg_to_rad(settings.blink_max_down_angle), deg_to_rad(settings.blink_max_up_angle))
		if is_on_floor() and p < 0.0:
			p = 0.0
		return Basis.from_euler(Vector3(p, look_yaw, 0.0)) * Vector3.FORWARD
	return _wish_dir().normalized()


func _tick_blink(delta: float) -> void:
	var remaining := _dash_distance - _blink_traveled
	velocity = _blink_dir * minf(_dash_speed, remaining / delta)
	var before := global_position
	move_and_slide()
	var moved := global_position.distance_to(before)
	_blink_traveled += moved
	var blocked := moved < _dash_speed * delta * 0.2
	if blocked or _blink_traveled >= _dash_distance - 0.01:
		_end_blink()


func _end_blink() -> void:
	var exit_speed := maxf(_dash_exit, _blink_entry_speed)
	var v := _blink_dir * exit_speed
	v.y = clampf(v.y, -settings.blink_exit_max_up, settings.blink_exit_max_up)
	velocity = v
	if is_on_floor() and v.y <= 0.0:
		_change_state(State.GROUND)
	else:
		_change_state(State.AIR)
	if _dash_kind == &"flash":
		flash_stepped.emit(_dash_from, global_position)


# --- Mantle -------------------------------------------------------------------

## Look for a ledge in front whose top is between min_height and max_height
## above the feet, with room to stand on it. Starts a mantle if found.
func _try_mantle(min_height: float, max_height: float) -> bool:
	if last_frame.move.y < 0.3:
		return false
	var fwd := forward_dir()
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var reach := RADIUS + settings.mantle_reach
	var wall := {}
	for h: float in [0.3, 0.9, 1.5]:
		if h > _shape.height:
			break
		var o := feet + Vector3.UP * h
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + fwd * reach, WORLD_MASK, _exclude))
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3:
			wall = hit
			break
	if wall.is_empty():
		return false
	var wn: Vector3 = wall["normal"]
	wn = Vector3(wn.x, 0.0, wn.z).normalized()
	if fwd.dot(-wn) < 0.5:
		return false
	var wp: Vector3 = wall["position"]
	var probe := wp - wn * 0.3
	var top_from := Vector3(probe.x, feet.y + max_height + 0.05, probe.z)
	var top_to := Vector3(probe.x, feet.y + min_height - 0.05, probe.z)
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(top_from, top_to, WORLD_MASK, _exclude))
	if top.is_empty() or (top["normal"] as Vector3).y < 0.7:
		return false
	var ledge_y: float = (top["position"] as Vector3).y
	var height := ledge_y - feet.y
	if height < min_height or height > max_height:
		return false
	var target := Vector3(wp.x, ledge_y + 0.03, wp.z) - wn * (RADIUS + 0.15)
	var crouch_needed := false
	if not _body_fits(target, STAND_HEIGHT):
		if not _body_fits(target, CROUCH_HEIGHT):
			return false
		crouch_needed = true
	# Room to rise straight up beside the wall before stepping over the lip.
	var beside := Transform3D(Basis.IDENTITY, feet + wn * 0.04)
	if test_move(beside, Vector3.UP * (height + 0.06)):
		return false
	_start_mantle(target, height, crouch_needed)
	return true


func _start_mantle(target: Vector3, height: float, crouch_needed: bool) -> void:
	_mantle_from = global_position
	_mantle_to = target
	_mantle_t = 0.0
	_mantle_time = settings.mantle_duration * clampf(sqrt(height / settings.mantle_max_height), 0.5, 1.0)
	var dir := Vector3(target.x - _mantle_from.x, 0.0, target.z - _mantle_from.z).normalized()
	# The climb is paid for out of your speed: the potential energy of the
	# height mounted comes off your kinetic energy, v_out² = v_in² - 2·g·h.
	# Rising speed pays first, since a jump at the wall would carry you that
	# far up anyway; what it can't cover comes out of your forward speed, and
	# it never adds to it. Jump into a ledge (double jump into a tall one) and
	# you keep nearly all your speed; vault without jumping, or grab the
	# ledge while falling, and the climb costs more.
	var approach := horizontal_velocity().length()
	if _bump_left > 0.0:
		approach = maxf(approach, _bump_speed)
	_bump_left = 0.0
	var rising := maxf(velocity.y, 0.0)
	var cost := maxf(2.0 * settings.gravity * height * settings.mantle_climb_cost - rising * rising, 0.0)
	_mantle_exit = dir * sqrt(maxf(approach * approach - cost, 0.0))
	velocity = Vector3.ZERO
	if crouch_needed:
		_set_crouched(true)
	_change_state(State.MANTLE)
	mantle_started.emit(height)


func _tick_mantle(delta: float) -> void:
	_mantle_t = minf(_mantle_t + delta / _mantle_time, 1.0)
	# Rise first (ease out), then roll forward over the lip.
	var rise := 1.0 - pow(1.0 - clampf(_mantle_t / 0.6, 0.0, 1.0), 2.0)
	var over := smoothstep(0.55, 1.0, _mantle_t)
	global_position = Vector3(
		lerpf(_mantle_from.x, _mantle_to.x, over),
		lerpf(_mantle_from.y, _mantle_to.y, rise),
		lerpf(_mantle_from.z, _mantle_to.z, over))
	if _mantle_t >= 1.0:
		velocity = _mantle_exit
		air_jumps_left = settings.air_jumps
		_change_state(State.AIR)


# --- Spells -------------------------------------------------------------------

## Can this spell be cast right now? Spells placed where you aim need ground
## in range, Burrow and Stone Spring need ground under you, and nothing that
## moves you works in the middle of a mantle, a burrow or a roll.
func can_cast_spell(spell_id: StringName) -> bool:
	var reach := spell_settings.aim_range(spell_id)
	match spell_id:
		TETHER:
			return not grapple_target().is_empty()
		ECLIPSE:
			return not eclipse_target().is_empty()
		QUAKE, UPDRAFT, BLAST_JUMP, STEAM_JET, ROLLING_BOULDER:
			return not _busy()
		METEOR_DIVE:
			return not _busy() and ground_target(reach).is_finite()
		STONE_SPRING:
			return not _busy() and spring_base().is_finite()
		BURROW:
			return _on_ground() and burrow_exit().is_finite()
		FLASH_STEP:
			return not _busy() and state != State.BLINK
	return reach <= 0.0 or ground_target(reach).is_finite()


## In the middle of something no spell can move you out of.
func _busy() -> bool:
	return state == State.MANTLE or state == State.BURROW or state == State.ROLL


## Cast a crafted spell. False if it has no movement logic here, or nothing
## to aim at.
func cast_spell(spell_id: StringName) -> bool:
	if not can_cast_spell(spell_id):
		return false
	var cast: Callable = _casts.get(spell_id, Callable())
	return cast.is_valid() and cast.call()


func _flash_step() -> bool:
	_dash(_blink_direction(), spell_settings.flash_distance, spell_settings.flash_duration, settings.sprint_speed, &"flash")
	flash_step_started.emit(_blink_dir)
	return true


func _on_ground() -> bool:
	return (state == State.GROUND or state == State.SLIDE) and is_on_floor()


## True while a Meteor Dive is in flight.
func is_diving() -> bool:
	return _diving


## Ready to be thrown: off a wall run (that wall stays blocked), standing up
## if there is room, with no pending jump.
func _prepare_launch() -> void:
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	if crouched and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	_coyote = 0.0
	_jump_buffer = 0.0


## Wind throws you straight up to updraft_height above where you are. Your
## horizontal speed is kept.
func _updraft() -> bool:
	_prepare_launch()
	velocity.y = maxf(velocity.y, _jump_velocity(spell_settings.updraft_height))
	_slamming = false
	_change_state(State.AIR)
	updraft_cast.emit(global_position)
	return true


## An explosion at your feet throws you where you look: at blast_speed, or
## faster if you were already going faster that way, and always at least a
## little upward. SpellCombat hurts the enemies where you stood.
func _blast_jump() -> bool:
	var at := global_position
	_prepare_launch()
	var dir := look_direction()
	velocity = dir * maxf(spell_settings.blast_speed, velocity.dot(dir))
	velocity.y = maxf(velocity.y, spell_settings.blast_min_up)
	_slamming = false
	_change_state(State.AIR)
	blast_jumped.emit(at)
	return true


func _steam_jet() -> bool:
	_prepare_launch()
	jet_left = spell_settings.steam_duration
	_slamming = false
	steam_jet_started.emit()
	return true


## Steam Jet: steer your velocity toward where you look at steam_speed (a
## little downward at most) with gravity held off, lifting off the ground if
## you are on it. Paused while blinking, mantling or burrowing.
func _tick_jet(delta: float) -> void:
	jet_left = maxf(jet_left - delta, 0.0)
	if state == State.BLINK or _busy():
		return
	if state != State.AIR:
		if state == State.WALL_RUN:
			_block_wall(wall_normal, _wall_d)
		velocity.y = maxf(velocity.y, 3.0)
		_change_state(State.AIR)
	var dir := look_direction()
	dir.y = maxf(dir.y, -0.3)
	velocity = velocity.move_toward(dir.normalized() * spell_settings.steam_speed, spell_settings.steam_accel * delta)


## Leap on a fixed arc to the spot under the crosshair, arriving after
## distance / meteor_speed seconds (meteor_min_time at least, so short dives
## still arc up), and explode where you land.
func _meteor_dive() -> bool:
	var target := ground_target(spell_settings.meteor_range)
	_prepare_launch()
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var t := maxf(flat.length() / spell_settings.meteor_speed, spell_settings.meteor_min_time)
	velocity = flat / t + Vector3.UP * (target.y - global_position.y + 0.5 * settings.gravity * t * t) / t
	_slamming = false
	_diving = true
	_dive_left = t + 0.6
	_change_state(State.AIR)
	meteor_dive_started.emit(target)
	return true


## The floor under the crosshair within `reach`, for spells that land or
## spread on the ground: a floor you aim at, or the floor in front of a wall
## you aim at. Vector3.INF if you aim at the sky, a ceiling, or too far.
func ground_target(reach: float) -> Vector3:
	var hit := _view_ray(reach)
	if hit.is_empty() or eye_position().distance_to(hit["position"]) < SPELL_MIN_RANGE:
		return Vector3.INF
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if n.y > 0.7:
		return p
	if n.y < -0.3:
		return Vector3.INF
	var from := p + Vector3(n.x, 0.0, n.z).normalized() * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, WORLD_MASK, _exclude)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(q)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return floor_hit["position"]


## The ground a Stone Spring pyramid would rise from, or Vector3.INF if it is
## further below your feet than the pyramid is tall (plus a meter).
func spring_base() -> Vector3:
	var from := global_position + Vector3.UP * 0.1
	var reach := spell_settings.spring_height + 1.1
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, WORLD_MASK, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return hit["position"]


## A pyramid grows up under you (SpellCombat raises it) and throws you
## straight up. Your horizontal speed is kept.
func _stone_spring() -> bool:
	var base := spring_base()
	_prepare_launch()
	velocity.y = maxf(velocity.y, spell_settings.spring_up)
	_slamming = false
	_change_state(State.AIR)
	stone_spring_cast.emit(base, spell_settings.spring_height)
	return true


## Where Burrow would come up: the farthest spot up to burrow_distance ahead,
## in 1 m steps down to 4 m, with floor and room to stand. Vector3.INF if none.
func burrow_exit() -> Vector3:
	var fwd := forward_dir()
	var space := get_world_3d().direct_space_state
	var d := spell_settings.burrow_distance
	while d >= 4.0:
		var p := global_position + fwd * d
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0, WORLD_MASK, _exclude)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
			var feet: Vector3 = (hit["position"] as Vector3) + Vector3.UP * 0.02
			if _body_fits(feet, STAND_HEIGHT):
				return feet
		d -= 1.0
	return Vector3.INF


## Sink into the ground and travel to burrow_exit(), passing through
## anything, with your eyes at ground level and enemies unable to touch you.
func _burrow() -> bool:
	_burrow_from = global_position
	_burrow_to = burrow_exit()
	_burrow_t = 0.0
	_burrow_speed = horizontal_velocity().length()
	jet_left = 0.0
	_set_crouched(false)
	untouchable = true
	collision_layer = 0
	collision_mask = 0
	_change_state(State.BURROW)
	burrow_started.emit(_burrow_from, _burrow_to)
	return true


func _tick_burrow(delta: float) -> void:
	_burrow_t = minf(_burrow_t + delta / spell_settings.burrow_time, 1.0)
	var p := _burrow_from.lerp(_burrow_to, smoothstep(0.0, 1.0, _burrow_t))
	# Dip under at the start, come back up at the end.
	var under := clampf(minf(_burrow_t, 1.0 - _burrow_t) / 0.15, 0.0, 1.0)
	p.y -= BURROW_DEPTH * under
	global_position = p
	velocity = Vector3.ZERO
	if _burrow_t < 1.0:
		return
	global_position = _burrow_to
	collision_layer = 2
	collision_mask = WORLD_MASK
	untouchable = false
	var dir := (_burrow_to - _burrow_from) * Vector3(1.0, 0.0, 1.0)
	dir = dir.normalized() if dir.length_squared() > 0.01 else forward_dir()
	velocity = dir * maxf(_burrow_speed, settings.run_speed) + Vector3.UP * spell_settings.burrow_pop
	_change_state(State.AIR)
	burrow_ended.emit(_burrow_to)


## On the ground the blast goes off right away. In the air you slam down
## first (losing most of your forward speed) and it goes off where you land.
func _start_quake() -> bool:
	if state == State.MANTLE:
		return false
	if is_on_floor() and (state == State.GROUND or state == State.SLIDE):
		quake_released.emit(global_position, 0.0)
		return true
	if state != State.AIR:
		_change_state(State.AIR)
	_slamming = true
	velocity = Vector3(velocity.x * 0.3, -spell_settings.quake_slam_speed, velocity.z * 0.3)
	return true


# --- Rolling Boulder ---------------------------------------------------------

## Roll straight ahead (where you face, flat) at boulder_speed or your own
## speed if faster, until a wall stops you or boulder_time runs out.
func _start_roll() -> bool:
	_prepare_launch()
	_roll_dir = forward_dir()
	_roll_speed = maxf(spell_settings.boulder_speed, horizontal_velocity().dot(_roll_dir))
	jet_left = 0.0
	_slamming = false
	_change_state(State.ROLL)
	roll_started.emit(_roll_dir)
	return true


## No steering: the roll follows the ground (and falls off ledges), and ends
## at a wall in its way. You leave it with whatever speed you have.
func _tick_roll(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y = maxf(velocity.y - settings.gravity * delta, -settings.max_fall_speed)
	_set_hvel(_roll_dir * _roll_speed)
	var step := horizontal_velocity() * delta
	if not (is_on_floor() and _try_step_up(step)):
		move_and_slide()
	if state_time >= spell_settings.boulder_time or _roll_hit_wall():
		_end_roll()


func _roll_hit_wall() -> bool:
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if absf(n.y) < WALL_RUN_MAX_NORMAL_Y and n.dot(_roll_dir) < -0.5:
			return true
	return false


## The way Rolling Boulder is rolling you (it doesn't turn with your view).
func roll_direction() -> Vector3:
	return _roll_dir


func _end_roll() -> void:
	_change_state(State.GROUND if is_on_floor() else State.AIR)
	roll_ended.emit(global_position)


# --- Things spells in the world do to you ------------------------------------

## Thrown straight up `height` meters (Geyser), keeping your horizontal speed.
func launch_up(height: float) -> void:
	_prepare_launch()
	velocity.y = maxf(velocity.y, _jump_velocity(height))
	_slamming = false
	if state != State.ROLL:
		_change_state(State.AIR)


## Pushed by `impulse` (Mirror Burst). An upward push lifts you off the ground.
func push(impulse: Vector3) -> void:
	if _busy():
		return
	velocity += impulse
	if velocity.y > 0.0 and state != State.AIR:
		_prepare_launch()
		_change_state(State.AIR)


## A burst of speed along the way you are going (Storm).
func speed_burst(speed: float) -> void:
	var h := horizontal_velocity()
	var dir := h.normalized() if h.length() > 1.0 else forward_dir()
	_set_hvel(h + dir * speed)


## Extra top speed, as a share of normal, for `seconds` (From the Depths,
## Starfall). A bigger boost replaces a smaller one.
func boost_speed(share: float, seconds: float) -> void:
	_boost_share = maxf(_boost_share, share)
	_boost_left = maxf(_boost_left, seconds)


func boost_share() -> float:
	return _boost_share


## Lightrail: while sliding, push along the slide by `accel` up to `cap`.
## True if you were sliding.
func rail_push(accel: float, cap: float, delta: float) -> bool:
	if state != State.SLIDE:
		return false
	var h := horizontal_velocity()
	if h.length() < 0.5:
		return false
	_rail_cap = cap
	if h.length() < cap:
		_set_hvel(h.normalized() * minf(h.length() + accel * delta, cap))
	return true


## Recall Tower: arrive standing at `feet`, keeping your speed.
func recall_to(feet: Vector3) -> void:
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	var from := global_position
	_set_crouched(not _body_fits(feet, STAND_HEIGHT))
	global_position = feet
	_change_state(State.AIR)
	reset_physics_interpolation()
	eclipse_stepped.emit(from, feet)


## Void Form: enemies can't touch you for `seconds`.
func make_ethereal(seconds: float) -> void:
	ethereal_left = maxf(ethereal_left, seconds)


## Steadfast: a stack for every steadfast_distance gone in a straight line.
## Stacks fall off slowly all the time and quickly when you turn.
func _tick_steadfast(delta: float) -> void:
	if not has_passive(STEADFAST):
		steadfast_stacks = 0.0
		_straight = 0.0
		return
	var ss := spell_settings
	var h := horizontal_velocity()
	var moving := h.length() > 1.0
	var turn := rad_to_deg(_heading.angle_to(h)) if moving and _heading != Vector3.ZERO else 0.0
	_heading = h if moving else Vector3.ZERO
	steadfast_stacks = maxf(steadfast_stacks - ss.steadfast_decay * delta - ss.steadfast_turn_decay * turn, 0.0)
	if turn > STEADFAST_STRAIGHT * delta:
		_straight = 0.0
	elif moving:
		_straight += h.length() * delta
	while _straight >= ss.steadfast_distance:
		_straight -= ss.steadfast_distance
		steadfast_stacks += 1.0
	steadfast_stacks = clampf(steadfast_stacks, 0.0, float(ss.steadfast_max))


## Steadfast's stacks that count: a stack counts until it has fallen off
## completely.
func steadfast_count() -> int:
	return ceili(steadfast_stacks - 0.001) if has_passive(STEADFAST) else 0


func eye_position() -> Vector3:
	return global_position + Vector3.UP * eye_height()


## Where you are looking, pitch included.
func look_direction() -> Vector3:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0)) * Vector3.FORWARD


## Where Void Tether would latch: the first surface along your view within
## range, as {position, normal}, or {} if there is none.
func grapple_target() -> Dictionary:
	if _busy():
		return {}
	var hit := _view_ray(spell_settings.tether_range)
	if hit.is_empty() or eye_position().distance_to(hit["position"]) < SPELL_MIN_RANGE:
		return {}
	return {"position": hit["position"], "normal": hit["normal"]}


func _start_grapple() -> bool:
	var hit := grapple_target()
	if hit.is_empty():
		return false
	grapple_anchor = hit["position"]
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	if crouched and _body_fits(global_position, STAND_HEIGHT):
		_set_crouched(false)
	velocity += (grapple_anchor - _body_center()).normalized() * spell_settings.tether_boost
	if is_on_floor():
		velocity.y = maxf(velocity.y, 4.0) # lift off, or ground friction fights the pull
	air_jumps_left = settings.air_jumps
	_grapple_stuck = 0.0
	_jump_buffer = 0.0
	_change_state(State.GRAPPLE)
	grapple_started.emit(grapple_anchor)
	return true


## Reel toward the anchor: speed builds along the tether up to tether_speed,
## sideways drift fades, and a little gravity still applies. Jump lets go and
## keeps the speed; arriving pops you up so you clear the lip of a ledge.
func _tick_grapple(delta: float) -> void:
	var to := grapple_anchor - _body_center()
	var dist := to.length()
	if _jump_buffer > 0.0:
		_jump_buffer = 0.0
		_change_state(State.AIR)
		velocity.y = maxf(velocity.y, 0.0) + spell_settings.tether_release_hop
		jumped.emit(&"tether")
		_tick_air(delta)
		return
	var arrived := dist < spell_settings.tether_arrive_distance
	if arrived or last_frame.crouch_pressed or state_time > spell_settings.tether_max_time or _grapple_stuck > 0.2:
		_change_state(State.AIR)
		if arrived:
			velocity.y = maxf(velocity.y, spell_settings.tether_arrive_hop)
		_tick_air(delta)
		return
	var dir := to / dist
	var along := velocity.dot(dir)
	var side := (velocity - dir * along) * exp(-spell_settings.tether_straighten * delta)
	if along < spell_settings.tether_speed:
		along = minf(along + spell_settings.tether_pull * delta, spell_settings.tether_speed)
	velocity = dir * along + side
	velocity.y -= settings.gravity * spell_settings.tether_gravity * delta
	velocity += _wish_dir() * spell_settings.tether_steer * delta
	var before := global_position
	move_and_slide()
	# Snagged on something between you and the anchor: let go.
	if global_position.distance_to(before) < maxf(velocity.length(), 2.0) * delta * 0.25:
		_grapple_stuck += delta
	else:
		_grapple_stuck = 0.0


## Where Eclipse Step would put your feet, as {feet, crouch}, or {} if nowhere
## along your view fits. Aim at a floor to stand on it, at a wall just below
## its top to land on top, at any other wall to arrive in front of it, or at
## open air to arrive in mid-air at full range.
func eclipse_target() -> Dictionary:
	if _busy():
		return {}
	var from := eye_position()
	var dir := look_direction()
	var hit := _view_ray(spell_settings.eclipse_range)
	var end: Vector3 = hit["position"] if not hit.is_empty() else from + dir * spell_settings.eclipse_range
	for feet in _eclipse_candidates(from, hit, end):
		var fit := _fit_height(feet)
		if fit > 0.0 and feet.distance_to(global_position) >= SPELL_MIN_RANGE:
			return {"feet": feet, "crouch": fit < STAND_HEIGHT}
	return _eclipse_step_back(from, dir, end)


## Where Eclipse Step tries first, best first, for a view ray that hit `hit`
## (or nothing) and ended at `end`.
func _eclipse_candidates(from: Vector3, hit: Dictionary, end: Vector3) -> Array[Vector3]:
	var candidates: Array[Vector3] = []
	if hit.is_empty():
		candidates.append(end - Vector3.UP * STAND_EYE)
		return candidates
	var n: Vector3 = hit["normal"]
	if n.y > 0.7:
		candidates.append(end + Vector3.UP * 0.02)
	elif n.y > -0.7:
		var out := Vector3(n.x, 0.0, n.z).normalized()
		var ledge := _ledge_top(end - out * (RADIUS + 0.1), spell_settings.eclipse_ledge_assist)
		# Only a ledge you can see standing on: otherwise a wall that meets a
		# ceiling would offer the roof above it.
		if ledge.is_finite() and _clear_line(from, ledge + Vector3.UP * STAND_EYE):
			candidates.append(ledge)
		candidates.append(_feet_under(end + out * (RADIUS + 0.12)))
	return candidates


## Nothing fits where you aimed (a ceiling, a gap too tight): step back along
## your view until the body fits.
func _eclipse_step_back(from: Vector3, dir: Vector3, end: Vector3) -> Dictionary:
	var d := from.distance_to(end) - 0.5
	while d >= SPELL_MIN_RANGE:
		var feet := _feet_under(from + dir * d)
		var fit := _fit_height(feet)
		if fit > 0.0:
			return {"feet": feet, "crouch": fit < STAND_HEIGHT}
		d -= 0.5
	return {}


func _eclipse_step() -> bool:
	var target := eclipse_target()
	if target.is_empty():
		return false
	var from := global_position
	if state == State.WALL_RUN:
		_block_wall(wall_normal, _wall_d)
	_set_crouched(bool(target["crouch"]))
	global_position = target["feet"]
	velocity *= spell_settings.eclipse_keep_speed
	_change_state(State.AIR)
	reset_physics_interpolation()
	eclipse_stepped.emit(from, global_position)
	return true


func _view_ray(reach: float) -> Dictionary:
	var from := eye_position()
	var q := PhysicsRayQueryParameters3D.create(from, from + look_direction() * reach, WORLD_MASK, _exclude)
	return get_world_3d().direct_space_state.intersect_ray(q)


## Standing height that fits at these feet: STAND_HEIGHT, CROUCH_HEIGHT, or 0.
func _fit_height(feet: Vector3) -> float:
	if _body_fits(feet, STAND_HEIGHT):
		return STAND_HEIGHT
	if _body_fits(feet, CROUCH_HEIGHT):
		return CROUCH_HEIGHT
	return 0.0


## Feet for a body whose eyes are at `eye`: on the floor if one is within a
## short drop below standing height, otherwise in mid-air.
func _feet_under(eye: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(eye, eye + Vector3.DOWN * (STAND_EYE + 0.75), WORLD_MASK, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
		return (hit["position"] as Vector3) + Vector3.UP * 0.02
	return eye - Vector3.UP * STAND_EYE


## The walkable top of a wall, found from `inside` (a point just inside its
## face), if the top is no more than `reach` above that point. Not finite if
## the wall is taller: the probe then starts inside the wall and hits nothing.
func _ledge_top(inside: Vector3, reach: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(inside + Vector3.UP * reach, inside + Vector3.DOWN * 0.05, WORLD_MASK, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return Vector3.INF
	return (hit["position"] as Vector3) + Vector3.UP * 0.02


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK, _exclude)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _body_center() -> Vector3:
	return global_position + Vector3.UP * (_shape.height * 0.5)


# --- Helpers ------------------------------------------------------------------

func _change_state(next: State) -> void:
	if next == state:
		return
	var previous := state
	state = next
	state_time = 0.0
	# A wall run, blink, mantle or tether in the middle of a slam or a Meteor
	# Dive calls it off.
	if next != State.AIR and next != State.GROUND and next != State.SLIDE:
		_slamming = false
		_diving = false
	match previous:
		State.SLIDE:
			slide_ended.emit()
		State.WALL_RUN:
			wallrun_ended.emit()
		State.BLINK:
			blink_ended.emit()
		State.GRAPPLE:
			grapple_ended.emit()


func _set_crouched(value: bool) -> void:
	crouched = value
	var h := CROUCH_HEIGHT if value else STAND_HEIGHT
	_shape.height = h
	_collider.position = Vector3(0.0, h * 0.5, 0.0)


func _body_fits(feet_position: Vector3, height: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _stand_probe if height > CROUCH_HEIGHT else _crouch_probe
	q.transform = Transform3D(Basis.IDENTITY, feet_position + Vector3.UP * (height * 0.5 + 0.01))
	q.collision_mask = WORLD_MASK
	q.exclude = _exclude
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _wish_dir() -> Vector3:
	var m := last_frame.move.limit_length(1.0)
	return Basis(Vector3.UP, look_yaw) * Vector3(m.x, 0.0, -m.y)


func forward_dir() -> Vector3:
	return Basis(Vector3.UP, look_yaw) * Vector3.FORWARD


func horizontal_velocity() -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z)


func _set_hvel(h: Vector3) -> void:
	velocity.x = h.x
	velocity.z = h.z


func eye_height() -> float:
	return CROUCH_EYE if crouched else STAND_EYE


func state_name() -> String:
	return STATE_NAMES[state]


func set_spawn(xf: Transform3D) -> void:
	_spawn = xf


func respawn() -> void:
	teleport(_spawn)


func teleport(xf: Transform3D) -> void:
	global_position = xf.origin
	look_yaw = xf.basis.get_euler().y
	look_pitch = 0.0
	rotation = Vector3(0.0, look_yaw, 0.0)
	velocity = Vector3.ZERO
	_set_crouched(false)
	_change_state(State.AIR)
	blink_charges = float(max_blink_charges())
	air_jumps_left = settings.air_jumps
	_jump_buffer = 0.0
	_coyote = 0.0
	_wall_coyote = 0.0
	_has_blocked_wall = false
	_slamming = false
	_diving = false
	_bump_left = 0.0
	_land_left = 0.0
	_floor_normal = Vector3.UP
	_slope_left = 0.0
	_surf_left = 0.0
	jet_left = 0.0
	untouchable = false
	ethereal_left = 0.0
	_boost_share = 0.0
	_boost_left = 0.0
	steadfast_stacks = 0.0
	_straight = 0.0
	collision_layer = 2
	collision_mask = WORLD_MASK
	reset_physics_interpolation()
	respawned.emit()
