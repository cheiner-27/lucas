class_name TimeTrial
extends Node
## Ring course, checkpoints and timer for the playground.
##
## Rings are Marker3D children of `course`, in order. Each looks down the
## direction you fly through it (-Z), carries "radius" and "label" metadata,
## and has a "Respawn" child where you come back after falling once you have
## passed it. Crossing ring 0 starts the clock, crossing the last stops it.
## A ring with "warp" metadata is a stage gate: passing it sends you straight
## on to its Respawn, the start of the next stage, as a surf map's end zones do.

signal started
signal ring_passed(index: int, time: float, delta_to_best: float, has_best: bool)
signal finished(time: float, best: float, is_record: bool)
signal checkpoint_respawn
## A warp gate sent you on to the next stage.
signal warped
signal reset

enum Phase { READY, RUNNING, FINISHED }

const RECORDS_PATH := "user://records.cfg"
## The section of the records file this course keeps its best run in.
const RECORDS_SECTION := "surf"
## Generous: brushing the rim of a ring still counts.
const DETECT_MARGIN := 0.6
const COLOR_NEXT := Color(1.0, 0.78, 0.28)
const COLOR_LATER := Color(0.85, 0.9, 1.0)

@export var player: Player
@export var course: Node3D
@export var spawn: Marker3D
@export var portal: Marker3D
@export var kill_height := -24.0
## Off for automated runs, so a bot never sets your best time.
@export var save_records := true

var phase := Phase.READY
## Seconds since the start ring, tick-accurate.
var elapsed := 0.0
var next_ring := 0
var checkpoint := -1
var best_time := 0.0
var best_splits := PackedFloat64Array()
var splits := PackedFloat64Array()
var rings: Array[Marker3D] = []

var _prev_center := Vector3.ZERO
var _ring_meshes: Array[MeshInstance3D] = []
var _ring_materials: Array[StandardMaterial3D] = []
var _labels: Array[Label3D] = []
var _pulse := 0.0
var _time := 0.0


func _ready() -> void:
	# Run after the player has moved this tick.
	process_physics_priority = 100
	for child in course.get_children():
		if child is Marker3D:
			rings.append(child)
	_load_records()
	_build_ring_visuals()
	_build_portal()
	_prev_center = _player_center()


func _physics_process(delta: float) -> void:
	var center := _player_center()
	if phase == Phase.RUNNING:
		elapsed += delta
	if phase != Phase.FINISHED and next_ring < rings.size():
		var hit := _crossing(rings[next_ring], _prev_center, center)
		if hit >= 0.0:
			var since := delta * (1.0 - hit) # time already spent past the ring
			if next_ring == 0:
				_start(since)
			else:
				_pass(elapsed - since)
	if player.global_position.y < kill_height:
		respawn_at_checkpoint()
	elif portal and center.distance_to(portal.global_position + Vector3.UP * 1.7) < 1.8:
		restart()
	_prev_center = _player_center()


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(_pulse - delta * 2.5, 0.0)
	_update_ring_visuals()


## Back to the spawn point with the clock reset.
func restart() -> void:
	phase = Phase.READY
	elapsed = 0.0
	next_ring = 0
	checkpoint = -1
	splits.clear()
	player.teleport(spawn.global_transform)
	_prev_center = _player_center()
	reset.emit()


func respawn_at_checkpoint() -> void:
	if phase != Phase.RUNNING or checkpoint < 0:
		restart()
		return
	var marker := rings[checkpoint].get_node_or_null("Respawn") as Marker3D
	player.teleport(marker.global_transform if marker else spawn.global_transform)
	_prev_center = _player_center()
	checkpoint_respawn.emit()


func next_ring_node() -> Marker3D:
	if phase == Phase.FINISHED or next_ring >= rings.size():
		return null
	return rings[next_ring]


func ring_label(index: int) -> String:
	return str(rings[index].get_meta("label", "Ring %d" % index))


func _start(since: float) -> void:
	phase = Phase.RUNNING
	elapsed = since
	splits.clear()
	splits.append(0.0)
	checkpoint = 0
	next_ring = 1
	_pulse = 1.0
	started.emit()


func _pass(time: float) -> void:
	var index := next_ring
	splits.append(time)
	checkpoint = index
	_pulse = 1.0
	var has_best := best_splits.size() > index
	var delta_to_best := time - best_splits[index] if has_best else 0.0
	ring_passed.emit(index, time, delta_to_best, has_best)
	if index == rings.size() - 1:
		_finish(time)
	else:
		next_ring = index + 1
	if rings[index].get_meta("warp", false):
		_warp(index)


func _warp(index: int) -> void:
	var marker := rings[index].get_node_or_null("Respawn") as Marker3D
	if marker == null:
		return
	player.teleport(marker.global_transform)
	_prev_center = _player_center()
	warped.emit()


func _finish(time: float) -> void:
	phase = Phase.FINISHED
	elapsed = time
	next_ring = rings.size()
	var is_record := best_time <= 0.0 or time < best_time
	if is_record:
		best_time = time
		best_splits = splits.duplicate()
		_save_records()
	finished.emit(time, best_time, is_record)


## Where along prev -> now the body passed through the ring's disc (0..1), or -1.
func _crossing(ring: Marker3D, prev: Vector3, now: Vector3) -> float:
	var xf := ring.global_transform
	var n := -xf.basis.z
	var da := n.dot(prev - xf.origin)
	var db := n.dot(now - xf.origin)
	if (da < 0.0) == (db < 0.0):
		return -1.0
	var t := da / (da - db)
	var radius: float = ring.get_meta("radius", 2.0)
	if prev.lerp(now, t).distance_to(xf.origin) > radius + DETECT_MARGIN:
		return -1.0
	return t


func _player_center() -> Vector3:
	var height := Player.CROUCH_HEIGHT if player.crouched else Player.STAND_HEIGHT
	return player.global_position + Vector3.UP * height * 0.5


# --- Visuals ------------------------------------------------------------------

func _build_ring_visuals() -> void:
	for i in rings.size():
		var ring := rings[i]
		var radius: float = ring.get_meta("radius", 2.0)
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.11
		torus.outer_radius = radius + 0.11
		torus.rings = 48
		torus.ring_segments = 8
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		var mesh := MeshInstance3D.new()
		mesh.mesh = torus
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.add_child(mesh)
		_ring_meshes.append(mesh)
		_ring_materials.append(mat)

		var label := Label3D.new()
		label.text = ring_label(i)
		label.font_size = 56
		label.outline_size = 16
		label.pixel_size = 0.01
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = COLOR_NEXT
		label.outline_modulate = Color(0.16, 0.1, 0.24)
		label.position = Vector3(0.0, radius + 0.75, 0.0)
		ring.add_child(label)
		_labels.append(label)


func _update_ring_visuals() -> void:
	var target := next_ring if phase != Phase.FINISHED else -1
	for i in rings.size():
		var mat := _ring_materials[i]
		var mesh := _ring_meshes[i]
		var label := _labels[i]
		var passed := phase != Phase.READY and i < next_ring
		if passed and i != rings.size() - 1:
			mesh.visible = false
			label.visible = false
			continue
		mesh.visible = true
		if i == target:
			_style_next_ring(mat, mesh, label)
		else:
			_style_later_ring(i, target, mat, mesh, label)


## The ring to fly through next pulses and shows its number.
func _style_next_ring(mat: StandardMaterial3D, mesh: MeshInstance3D, label: Label3D) -> void:
	var glow := 2.2 + sin(_time * 5.0) * 0.6 + _pulse * 3.0
	mat.albedo_color = COLOR_NEXT
	mat.emission = COLOR_NEXT
	mat.emission_energy_multiplier = glow
	mesh.scale = Vector3.ONE * (1.0 + sin(_time * 5.0) * 0.025)
	label.visible = true


## Rings further on are faint, the one after the next a little less so.
func _style_later_ring(i: int, target: int, mat: StandardMaterial3D, mesh: MeshInstance3D, label: Label3D) -> void:
	var ahead := i - target if target >= 0 else 99
	var alpha := 0.55 if ahead == 1 else 0.22
	if phase == Phase.FINISHED and i == rings.size() - 1:
		alpha = 0.5
	mat.albedo_color = Color(COLOR_LATER, alpha)
	mat.emission = COLOR_LATER
	mat.emission_energy_multiplier = 0.4 if ahead == 1 else 0.1
	mesh.scale = Vector3.ONE
	label.visible = false


func _build_portal() -> void:
	if portal == null:
		return
	var holder := Node3D.new()
	holder.position = Vector3.UP * 1.7
	portal.add_child(holder)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.55
	torus.outer_radius = 1.8
	torus.rings = 40
	var frame := MeshInstance3D.new()
	frame.mesh = torus
	var frame_mat := StandardMaterial3D.new()
	frame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame_mat.albedo_color = Color(0.55, 0.4, 1.0)
	frame_mat.emission_enabled = true
	frame_mat.emission = Color(0.55, 0.4, 1.0)
	frame_mat.emission_energy_multiplier = 2.5
	frame.material_override = frame_mat
	frame.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	holder.add_child(frame)
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.3, 3.3)
	disc.mesh = quad
	var disc_mat := ShaderMaterial.new()
	disc_mat.shader = load("res://fx/portal.gdshader")
	disc.material_override = disc_mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)


# --- Records ------------------------------------------------------------------

func _load_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RECORDS_PATH) != OK:
		return
	best_time = cfg.get_value(RECORDS_SECTION, "best_time", 0.0)
	best_splits = PackedFloat64Array(cfg.get_value(RECORDS_SECTION, "best_splits", []))


func _save_records() -> void:
	if not save_records:
		return
	var cfg := ConfigFile.new()
	cfg.load(RECORDS_PATH) # keep any other sections
	cfg.set_value(RECORDS_SECTION, "best_time", best_time)
	cfg.set_value(RECORDS_SECTION, "best_splits", Array(best_splits))
	cfg.save(RECORDS_PATH)


func clear_records() -> void:
	best_time = 0.0
	best_splits.clear()
	_save_records()
