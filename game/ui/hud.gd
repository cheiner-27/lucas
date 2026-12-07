class_name Hud
extends Control
## Heads-up display, drawn in code. Crosshair with blink charges and double
## jump, speed readout, run timer with splits against your best, a marker for
## the next ring, plus help (H) and debug (F3) overlays.

const MAX_SPEED_BAR := 30.0
## With the spell hotbar, the speed readout moves up this far so the hotbar
## fits under it (SpellHud._draw_hotbar).
const HOTBAR_LIFT := 96.0
## The help panel's rows. The left column is literal text, or an action
## whose bound keys are shown, so it follows rebinding. Moving, looking and
## the spell keys are left out: the spell keys show at the bottom left.
const HELP_ROWS := [
	[&"jump", "jump, again in the air to double jump"],
	[&"sprint", "sprint"],
	[&"crouch", "crouch, slide while running"],
	[&"blink", "blink (2 charges)"],
	[&"cycle_spell_input", "switch spell input (3 kinds)"],
	[&"cycle_spell_loadout", "switch spell slots (3 kinds)"],
	[&"restart", "restart run"],
	["Esc", "pause, settings, spell kit and controls"],
	["F1", "tune movement live"],
	["F3  /  F4", "debug  /  slow motion"],
	[&"toggle_help", "hide this help"],
]

var player: Player
var trial: TimeTrial
var rig: CameraRig

var show_help := true
var show_debug := false

var _timer: Label
var _progress: Label
var _split: Label
var _best: Label
var _speed: Label
var _unit: Label
var _state: Label
var _message: Label
var _sub_message: Label
var _distance: Label
var _debug: Label
var _help: PanelContainer
var _help_grid: GridContainer
var _slowmo: Label

var _message_time := 0.0
var _split_time := 0.0
var _speed_display := 0.0
var _kick := 0.0
var _fps_time := 0.0
var _fps_frames := 0
var _fps := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_timer = _add(UiTheme.label("0:00.00", 44, UiTheme.TEXT, 10))
	_progress = _add(UiTheme.label("", 20, UiTheme.DIM, 6))
	_split = _add(UiTheme.label("", 26, UiTheme.TEXT, 8))
	_best = _add(UiTheme.label("", 20, UiTheme.ACCENT, 6))
	_speed = _add(UiTheme.label("0", 40, UiTheme.TEXT, 9))
	_unit = _add(UiTheme.label("m/s", 16, UiTheme.DIM, 5))
	_state = _add(UiTheme.label("", 15, UiTheme.DIM, 5))
	_message = _add(UiTheme.label("", 46, UiTheme.ACCENT, 12))
	_sub_message = _add(UiTheme.label("", 22, UiTheme.TEXT, 7))
	_distance = _add(UiTheme.label("", 15, UiTheme.ACCENT, 5))
	_debug = _add(UiTheme.label("", 15, UiTheme.TEXT, 5))
	_slowmo = _add(UiTheme.label("", 18, UiTheme.CYAN, 6))
	_help = _build_help()
	add_child(_help)
	GameSettings.changed.connect(_fill_help)

	trial.started.connect(func() -> void: _show_message("GO", "", 0.9))
	trial.ring_passed.connect(_on_ring_passed)
	trial.finished.connect(_on_finished)
	trial.checkpoint_respawn.connect(func() -> void: _show_message("", "back to checkpoint", 1.2))
	trial.reset.connect(func() -> void:
		_split_time = 0.0
		_message_time = 0.0)


func toggle_help() -> void:
	show_help = not show_help


func toggle_debug() -> void:
	show_debug = not show_debug


func set_time_scale_note(scale: float) -> void:
	_slowmo.text = "" if is_equal_approx(scale, 1.0) else "SLOW MOTION  x%s" % str(scale)


func _process(delta: float) -> void:
	_message_time = maxf(_message_time - delta, 0.0)
	_split_time = maxf(_split_time - delta, 0.0)
	_kick = maxf(_kick - delta * 4.0, 0.0)
	var hspeed := player.horizontal_velocity().length()
	_speed_display = lerpf(_speed_display, hspeed, 1.0 - exp(-14.0 * delta))
	_update_texts()
	_layout()
	_update_fps(delta)
	queue_redraw()


func _update_texts() -> void:
	# A level without rings (the combat run) has no run to time.
	var racing := not trial.rings.is_empty()
	_timer.visible = racing
	_progress.visible = racing
	_split.visible = racing
	_best.visible = racing
	_timer.text = format_time(trial.elapsed)
	match trial.phase:
		TimeTrial.Phase.READY:
			_progress.text = "fly through START to begin"
		TimeTrial.Phase.RUNNING:
			_progress.text = "%d / %d   %s" % [trial.next_ring, trial.rings.size() - 1, trial.ring_label(trial.next_ring)]
		TimeTrial.Phase.FINISHED:
			_progress.text = "portal or R to run again"
	_best.text = "BEST  %s" % format_time(trial.best_time) if trial.best_time > 0.0 else ""
	_speed.text = "%d" % roundi(_speed_display)
	_state.text = _state_text().to_upper()
	_split.modulate.a = clampf(_split_time, 0.0, 1.0)
	_message.modulate.a = clampf(_message_time * 2.5, 0.0, 1.0)
	_sub_message.modulate.a = _message.modulate.a
	_help.visible = show_help
	_debug.visible = show_debug
	if show_debug:
		_debug.text = _debug_text()


func _layout() -> void:
	var cx := size.x * 0.5
	_center(_timer, cx, 14.0)
	_center(_progress, cx, 66.0)
	_center(_split, cx, 94.0)
	_best.reset_size()
	_best.position = Vector2(size.x - _best.size.x - 28.0, 22.0)
	var bottom := size.y - _lift()
	_center(_speed, cx - 10.0, bottom - 124.0)
	_unit.position = Vector2(_speed.position.x + _speed.size.x + 6.0, bottom - 100.0)
	_center(_state, cx, bottom - 56.0)
	_center(_message, cx, size.y * 0.27)
	_center(_sub_message, cx, size.y * 0.27 + 58.0)
	_debug.position = Vector2(24.0, 20.0)
	_slowmo.position = Vector2(24.0, size.y - 44.0)
	_help.position = Vector2(size.x - _help.size.x - 24.0, size.y - _help.size.y - 24.0)


func _draw() -> void:
	var c := (size * 0.5).round()
	_draw_waypoint(c)
	_draw_crosshair(c)
	_draw_speed_bar(c.x)


func _draw_crosshair(c: Vector2) -> void:
	draw_circle(c, 3.4, Color(0.0, 0.0, 0.0, 0.45))
	draw_circle(c, 2.1, Color(1.0, 1.0, 1.0, 0.95))
	# One arc per blink charge around the dot: bright when ready, a dim
	# growing arc while it recharges.
	var count := player.max_blink_charges()
	var radius := 18.0 + _kick * 7.0
	var slice := TAU / float(count)
	var gap := 0.5 if count > 1 else 0.0
	for i in count:
		var mid := PI + slice * float(i)
		var a0 := mid - (slice - gap) * 0.5
		var a1 := mid + (slice - gap) * 0.5
		var fill := clampf(player.blink_charges - float(i), 0.0, 1.0)
		draw_arc(c, radius, a0, a1, 18, Color(0.0, 0.0, 0.0, 0.32), 5.0, true)
		if fill >= 1.0:
			draw_arc(c, radius, a0, a1, 18, UiTheme.CYAN, 2.6, true)
		elif fill > 0.0:
			draw_arc(c, radius, a0, lerpf(a0, a1, fill), 18, Color(UiTheme.CYAN, 0.4), 2.2, true)
	# Double jump chevron under the crosshair while airborne.
	if player.state != Player.State.GROUND and player.state != Player.State.SLIDE:
		var ready := player.air_jumps_left > 0
		var col := Color(1.0, 1.0, 1.0, 0.9) if ready else Color(1.0, 1.0, 1.0, 0.22)
		var p := c + Vector2(0.0, 31.0)
		var pts := PackedVector2Array([p + Vector2(-7.0, 4.0), p, p + Vector2(7.0, 4.0)])
		draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.4), 5.0, true)
		draw_polyline(pts, col, 2.4, true)


func _draw_speed_bar(cx: float) -> void:
	var w := 280.0
	var x0 := cx - w * 0.5
	var y := size.y - _lift() - 70.0
	draw_rect(Rect2(x0 - 1.0, y - 1.0, w + 2.0, 7.0), Color(0.0, 0.0, 0.0, 0.35))
	var t := clampf(_speed_display / MAX_SPEED_BAR, 0.0, 1.0)
	var sprint_t := player.settings.sprint_speed / MAX_SPEED_BAR
	var col := Color.WHITE.lerp(UiTheme.CYAN, clampf(t / sprint_t, 0.0, 1.0))
	if t > sprint_t:
		col = UiTheme.CYAN.lerp(UiTheme.ACCENT, clampf((t - sprint_t) / (1.0 - sprint_t) * 1.6, 0.0, 1.0))
	draw_rect(Rect2(x0, y, w * t, 5.0), col)
	for s: float in [player.settings.run_speed, player.settings.sprint_speed]:
		var tx := roundf(x0 + w * s / MAX_SPEED_BAR)
		draw_line(Vector2(tx, y - 4.0), Vector2(tx, y + 9.0), Color(1.0, 1.0, 1.0, 0.55), 1.0)


func _lift() -> float:
	return HOTBAR_LIFT if GameSettings.spell_loadout == SpellCrafter.Loadout.HOTBAR else 0.0


func _draw_waypoint(c: Vector2) -> void:
	_distance.visible = false
	var ring := trial.next_ring_node()
	if ring == null or rig == null:
		return
	var cam := rig.camera
	var target := ring.global_position
	var dist := cam.global_position.distance_to(target)
	var behind := cam.is_position_behind(target)
	var sp := cam.unproject_position(target)
	var margin := 48.0
	var inner := Rect2(Vector2(margin, margin), size - Vector2(margin, margin) * 2.0)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	if not behind and inner.has_point(sp):
		var fade := clampf((dist - 6.0) / 10.0, 0.0, 1.0)
		if fade <= 0.0:
			return
		var col := Color(UiTheme.ACCENT, 0.85 * fade)
		var s := 7.0
		var pts := PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0), sp + Vector2(0, -s)])
		draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.4 * fade), 4.0, true)
		draw_polyline(pts, col, 2.0, true)
		_distance.visible = true
		_distance.text = "%d m" % roundi(dist)
		_distance.reset_size()
		_distance.modulate.a = fade
		_distance.position = sp + Vector2(-_distance.size.x * 0.5, 11.0)
		return
	# Off screen: an arrow on the screen edge pointing toward the ring.
	var dir := sp - c
	if behind:
		dir = -dir
	if dir.length_squared() < 1.0:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var half := inner.size * 0.5
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var tip := c + dir * k
	var side := Vector2(-dir.y, dir.x)
	var arrow := PackedVector2Array([tip, tip - dir * 16.0 + side * 9.0, tip - dir * 16.0 - side * 9.0])
	draw_colored_polygon(arrow, Color(UiTheme.ACCENT, 0.9))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color(0.0, 0.0, 0.0, 0.4), 1.5, true)


func _on_ring_passed(_index: int, time: float, delta_to_best: float, has_best: bool) -> void:
	_kick = 1.0
	_split_time = 2.6
	if has_best:
		_split.text = "%s%.2f" % ["+" if delta_to_best >= 0.0 else "-", absf(delta_to_best)]
		_split.label_settings.font_color = Color(1.0, 0.45, 0.4) if delta_to_best > 0.0 else Color(0.45, 1.0, 0.55)
	else:
		_split.text = format_time(time)
		_split.label_settings.font_color = UiTheme.TEXT


func _on_finished(time: float, best: float, is_record: bool) -> void:
	if is_record:
		_show_message("NEW RECORD", format_time(time), 4.0)
	else:
		_show_message("FINISHED", "%s    best %s" % [format_time(time), format_time(best)], 4.0)


func _show_message(text: String, sub: String, seconds: float) -> void:
	_message.text = text
	_sub_message.text = sub
	_message_time = seconds


func _state_text() -> String:
	match player.state:
		Player.State.GROUND:
			if player.crouched:
				return "crouch"
			if player.horizontal_velocity().length() < 0.5:
				return ""
			return "sprint" if player.sprinting else "run"
		Player.State.AIR:
			return "air"
		_:
			return player.state_name()


func _debug_text() -> String:
	var v := player.velocity
	return "\n".join([
		"%d fps   %.1f ms" % [roundi(_fps), 1000.0 / maxf(_fps, 1.0)],
		"state      %s  (%.2f s)" % [player.state_name(), player.state_time],
		"speed      %.2f m/s   vy %.2f" % [player.horizontal_velocity().length(), v.y],
		"position   %.1f, %.1f, %.1f" % [player.global_position.x, player.global_position.y, player.global_position.z],
		"on floor   %s   crouched %s" % [player.is_on_floor(), player.crouched],
		"blink      %.2f   air jumps %d" % [player.blink_charges, player.air_jumps_left],
		"physics    %d Hz   %s" % [Engine.physics_ticks_per_second, ProjectSettings.get_setting("physics/3d/physics_engine")],
		"renderer   %s" % RenderingServer.get_current_rendering_method(),
	])


func _update_fps(delta: float) -> void:
	_fps_time += delta
	_fps_frames += 1
	if _fps_time >= 0.5:
		_fps = _fps_frames / _fps_time
		_fps_time = 0.0
		_fps_frames = 0


func _build_help() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.13, 0.72)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 3)
	panel.add_child(grid)
	_help_grid = grid
	_fill_help()
	return panel


func _fill_help() -> void:
	for child in _help_grid.get_children():
		child.queue_free()
	for row: Array in HELP_ROWS:
		_help_grid.add_child(UiTheme.label(_help_keys(row[0]), 15, UiTheme.ACCENT))
		_help_grid.add_child(UiTheme.label(row[1], 15, UiTheme.TEXT))


static func _help_keys(keys: Variant) -> String:
	return keys if keys is String else GameSettings.key_label(keys)


func _add(l: Label) -> Label:
	add_child(l)
	return l


func _center(l: Label, cx: float, y: float) -> void:
	l.reset_size()
	l.position = Vector2(roundf(cx - l.size.x * 0.5), y)


static func format_time(t: float) -> String:
	var cs := roundi(t * 100.0)
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]
