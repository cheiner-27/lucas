class_name DemoBot
extends Node
## A scripted "player" that runs the whole time-trial course through the same
## InputFrame the keyboard produces. It proves the course can be finished with
## the current tuning (tests/course_run.tscn) and drives the demo recording.
##
## The route is plain GDScript with `await until(...)`: steer at a point,
## wait for a condition, press a button.

signal ticked
signal done(success: bool, time: float)

## Exponential turn rate for the bot's look, so recorded footage turns
## smoothly instead of snapping.
@export var turn_sharpness := 9.0
@export var verbose := true

var player: Player
var trial: TimeTrial

var target := Vector3.ZERO
var move := Vector2(0.0, 1.0)
var sprint := true
var crouch := false
var pitch := 0.0
var failure := ""

var _yaw := 0.0
var _pitch := 0.0
var _pending: Array[StringName] = []
var _prev_crouch := false
var _prev_sprint := false
var _ticks := 0
var _last_state := -1


func _ready() -> void:
	player.input_provider = _next_frame
	_yaw = player.look_yaw
	trial.checkpoint_respawn.connect(func() -> void: _fail("fell at %s" % _where()))
	_run()


func _next_frame(delta: float) -> InputFrame:
	_ticks += 1
	ticked.emit()
	var p := player.global_position
	var d := target - p
	if Vector2(d.x, d.z).length() > 0.5:
		var desired := atan2(-d.x, -d.z)
		_yaw = wrapf(_yaw + angle_difference(_yaw, desired) * (1.0 - exp(-turn_sharpness * delta)), -PI, PI)
	_pitch = lerpf(_pitch, pitch, 1.0 - exp(-6.0 * delta))
	var f := InputFrame.new()
	f.yaw = _yaw
	f.pitch = _pitch
	f.move = move
	f.sprint_held = sprint
	f.crouch_held = crouch
	f.crouch_pressed = crouch and not _prev_crouch
	f.sprint_pressed = sprint and not _prev_sprint
	f.jump_held = _pending.has(&"jump")
	f.jump_pressed = _pending.has(&"jump")
	f.blink_pressed = _pending.has(&"blink")
	_pending.clear()
	_prev_crouch = crouch
	_prev_sprint = sprint
	if verbose and player.state != _last_state:
		_last_state = player.state
		print("  [%5.2fs] %-8s at %s  speed %.1f" % [_ticks / 120.0, player.state_name(), _where(), player.horizontal_velocity().length()])
	return f


# --- The route ----------------------------------------------------------------

func _run() -> void:
	await ticked
	pitch = -0.08

	# START, then slide under the gate and down the ramp.
	go(0.0, -80.0)
	await until(func() -> bool: return z() < -12.0)
	crouch = true
	await until(func() -> bool: return z() < -24.0)
	go(4.0, -58.0)
	await until(func() -> bool: return z() < -51.4)
	# Slide-jump at the blue wall and run it across the pit.
	crouch = false
	jump()
	go(4.0, -120.0)
	await until(func() -> bool: return player.state == Player.State.WALL_RUN, 1.0)
	await until(func() -> bool: return player.state == Player.State.GROUND, 2.5)

	# Corner island: turn west, drift left, jump into the canyon.
	go(-18.0, -77.6)
	await until(func() -> bool: return x() < -14.6, 4.0)
	jump()
	go(-200.0, -80.0)
	# Hop wall to wall until the canyon ends.
	while x() > -66.0:
		await until(func() -> bool: return x() < -66.0 or (player.state == Player.State.WALL_RUN and player.state_time > 0.32), 3.0)
		if x() < -66.0 or failure != "":
			break
		jump()
		await until(func() -> bool: return player.state != Player.State.WALL_RUN, 1.0)
	await until(func() -> bool: return player.is_on_floor(), 3.0)

	# Ledges: three mantles up to the mesa.
	go(-84.0, -66.0)
	await until(func() -> bool: return z() > -71.0, 3.0)
	go(-84.0, 100.0)
	for face: float in [-64.0, -56.0, -48.0]:
		await until(func() -> bool: return z() > face - 1.7 and player.is_on_floor(), 4.0)
		jump()
		await until(func() -> bool: return player.state == Player.State.MANTLE, 1.0)
		await until(func() -> bool: return player.state != Player.State.MANTLE, 1.0)

	# Pillars: jump at each edge, double jump at the top of the arc.
	for edge: float in [-36.0, -24.0, -10.0]:
		await until(func() -> bool: return z() > edge - 0.6, 4.0)
		jump()
		await until(airborne_near_apex, 1.0)
		jump()
		await until(func() -> bool: return player.is_on_floor(), 2.0)

	# Blink gap: jump, double jump, blink.
	await until(func() -> bool: return z() > 3.4, 3.0)
	jump()
	await until(airborne_near_apex, 1.0)
	jump()
	await ticked
	await until(airborne_near_apex, 1.0)
	blink()
	await until(func() -> bool: return player.is_on_floor(), 3.0)

	# Tower: mantle up three blocks, turning east on the first.
	go(-84.0, 40.0)
	await until(func() -> bool: return z() > 28.3 and player.is_on_floor(), 3.0)
	jump()
	await until(func() -> bool: return player.state == Player.State.MANTLE, 1.0)
	await until(func() -> bool: return player.state != Player.State.MANTLE, 1.0)
	go(-40.0, 36.0)
	for face: float in [-78.0, -70.0]:
		await until(func() -> bool: return x() > face - 1.7 and player.is_on_floor(), 4.0)
		jump()
		await until(func() -> bool: return player.state == Player.State.MANTLE, 1.0)
		await until(func() -> bool: return player.state != Player.State.MANTLE, 1.0)

	# Final ramp: slide all the way down and fly through FINISH.
	pitch = -0.22
	await until(func() -> bool: return x() > -61.6, 3.0)
	crouch = true
	await until(func() -> bool: return trial.phase == TimeTrial.Phase.FINISHED or failure != "", 6.0)
	var time := trial.elapsed
	pitch = -0.05
	await until(func() -> bool: return player.is_on_floor(), 3.0)
	crouch = false
	go(-25.5, 36.0)
	await until(func() -> bool: return trial.phase == TimeTrial.Phase.READY, 4.0)
	var ok := failure == "" and time > 0.0
	print("bot: %s  time %.2f s" % ["FINISHED" if ok else "FAILED " + failure, time])
	done.emit(ok, time)


# --- Helpers ------------------------------------------------------------------

func go(gx: float, gz: float) -> void:
	target = Vector3(gx, 0.0, gz)


func airborne_near_apex() -> bool:
	return not player.is_on_floor() and player.velocity.y < 1.2


func jump() -> void:
	_pending.append(&"jump")


func blink() -> void:
	_pending.append(&"blink")


func until(cond: Callable, timeout := 10.0) -> void:
	var start := _ticks
	while failure == "" and not cond.call():
		if (_ticks - start) / 120.0 > timeout:
			_fail("timed out at %s in %s" % [_where(), player.state_name()])
			return
		await ticked


func x() -> float:
	return player.global_position.x


func z() -> float:
	return player.global_position.z


func _where() -> String:
	var p := player.global_position
	return "(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z]


func _fail(reason: String) -> void:
	if failure == "":
		failure = reason
		print("bot: ", reason)
