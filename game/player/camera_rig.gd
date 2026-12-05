class_name CameraRig
extends Node3D
## The wizard's eyes.
##
## Physics runs at a fixed tick, but this follows the body's *interpolated*
## position every rendered frame and applies mouse look per frame, so the view
## is smooth at any refresh rate with no added input lag. On top of that it
## layers the feel: speed FOV, wall run tilt, landing dip, head bob, shake.

signal footstep(strength: float)

@export var player: Player

## 0..1 how far above run speed we are. Read by the screen effects.
var speed_amount := 0.0
## 1 right after a blink, decays to 0. Read by the screen effects.
var blink_amount := 0.0
var bob_phase := 0.0
var bob_weight := 0.0
## Vertical landing offset, exposed so the staff can follow it with lag.
var dip := 0.0

var _eye := Player.STAND_EYE
var _step_offset := 0.0
var _dip_velocity := 0.0
var _roll := 0.0
var _fov_speed := 0.0
var _fov_blink := 0.0
var _fov_kick := 0.0
var _trauma := 0.0
var _time := 0.0
var _noise := FastNoiseLite.new()

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	top_level = true
	# Interpolation is done by hand below; the rig itself must not be smoothed
	# again or mouse look would lag a tick behind.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.seed = 7
	_noise.frequency = 1.0
	player.landed.connect(_on_landed)
	player.jumped.connect(_on_jumped)
	player.blink_started.connect(_on_blink_started)
	player.stepped.connect(_on_stepped)
	player.mantle_started.connect(_on_mantle_started)
	player.respawned.connect(_on_respawned)
	player.grapple_started.connect(func(_anchor: Vector3) -> void: _fov_kick += 6.0)
	# A teleport borrows the blink's screen blur and FOV punch.
	player.eclipse_stepped.connect(func(_from: Vector3, _to: Vector3) -> void:
		blink_amount = 1.0
		_fov_kick += 9.0)
	_snap_to_player()


func _process(delta: float) -> void:
	_time += delta
	var s := player.settings
	var body := player.get_global_transform_interpolated()
	var hspeed := player.horizontal_velocity().length()

	_eye = _approach(_eye, player.eye_height(), 14.0, delta)
	_step_offset = _approach(_step_offset, 0.0, 14.0, delta)

	# Landing dip: a damped spring kicked by the impact speed.
	_dip_velocity += (-170.0 * dip - 20.0 * _dip_velocity) * delta
	dip += _dip_velocity * delta

	# Head bob, one bounce per footfall, only on the ground.
	var bob_target := 0.0
	if player.state == Player.State.GROUND and hspeed > 1.0:
		bob_target = clampf(hspeed / s.sprint_speed, 0.0, 1.2)
	bob_weight = _approach(bob_weight, bob_target, 8.0, delta)
	var previous_phase := bob_phase
	bob_phase += delta * hspeed / 2.3 * PI
	if bob_weight > 0.2 and floorf(previous_phase / PI) != floorf(bob_phase / PI):
		footstep.emit(bob_weight)
	var bob_amount := s.head_bob_height * bob_weight * GameSettings.head_bob
	var bob := Vector3(sin(bob_phase) * bob_amount * 0.6, sin(bob_phase * 2.0) * bob_amount, 0.0)

	# Roll: lean away from the wall you are running on, tiny lean into strafes.
	var target_roll := 0.0
	if player.state == Player.State.WALL_RUN:
		target_roll = player.wall_side() * deg_to_rad(s.wallrun_camera_tilt)
	target_roll -= player.last_frame.move.x * deg_to_rad(s.strafe_tilt)
	_roll = _approach(_roll, target_roll, 9.0, delta)

	# FOV widens with speed, punches out during a blink, and kicks on wall
	# jumps and some spells. Double jumps leave it alone.
	var speed_t := clampf((hspeed - s.run_speed) / maxf(s.fov_full_speed - s.run_speed, 0.1), 0.0, 1.0)
	_fov_speed = _approach(_fov_speed, speed_t * s.speed_fov_boost, 4.0, delta)
	var blinking := player.state == Player.State.BLINK
	_fov_blink = _approach(_fov_blink, s.blink_fov_kick if blinking else 0.0, 30.0 if blinking else 5.0, delta)
	_fov_kick = _approach(_fov_kick, 0.0, 7.0, delta)
	var hfov := clampf(GameSettings.fov + _fov_speed + _fov_blink + _fov_kick, 50.0, 150.0)
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(hfov) * 0.5) * 9.0 / 16.0))
	speed_amount = speed_t
	blink_amount = maxf(blink_amount - delta * 3.5, 0.0)

	# Trauma-based shake for hard landings.
	_trauma = maxf(_trauma - delta * 1.8, 0.0)
	var shake := _trauma * _trauma * GameSettings.screen_shake
	var shake_offset := Vector3(_noise.get_noise_2d(_time * 40.0, 0.0), _noise.get_noise_2d(0.0, _time * 40.0), 0.0) * 0.1 * shake
	var shake_roll := _noise.get_noise_2d(_time * 40.0, 50.0) * 0.04 * shake

	global_position = body.origin + Vector3.UP * (_eye + _step_offset + dip)
	rotation = Vector3(player.look_pitch, player.look_yaw, 0.0)
	camera.position = bob + shake_offset
	camera.rotation = Vector3(0.0, 0.0, _roll + shake_roll)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _on_landed(impact_speed: float) -> void:
	_dip_velocity -= minf(impact_speed * player.settings.landing_dip, 6.0)
	if impact_speed > 18.0:
		add_trauma((impact_speed - 18.0) / 30.0)


func _on_jumped(kind: StringName) -> void:
	match kind:
		&"air":
			_dip_velocity += 0.8
		&"wall":
			_fov_kick += 3.5
		_:
			_dip_velocity += 0.4


func _on_blink_started(_direction: Vector3) -> void:
	blink_amount = 1.0


func _on_stepped(height: float) -> void:
	# The body moved instantly; let the eyes catch up over a few frames.
	_step_offset -= height


func _on_mantle_started(_height: float) -> void:
	_dip_velocity -= 1.2


func _on_respawned() -> void:
	_snap_to_player()


func _snap_to_player() -> void:
	_eye = player.eye_height()
	_step_offset = 0.0
	dip = 0.0
	_dip_velocity = 0.0
	_roll = 0.0
	global_position = player.global_position + Vector3.UP * _eye
	rotation = Vector3(player.look_pitch, player.look_yaw, 0.0)


## Frame-rate independent exponential approach.
static func _approach(from: float, to: float, rate: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-rate * delta))
