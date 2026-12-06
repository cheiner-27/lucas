class_name RunHud
extends Control
## The combat run on screen: your health (top left), the stage and its goal
## (top middle), and banners when a stage starts or clears and when the run
## ends.

const BAR_SIZE := Vector2(280.0, 16.0)
const HEALTH_COLOR := Color(0.95, 0.3, 0.38)
const LOW_COLOR := Color(1.0, 0.12, 0.2)

var run: RunDirector
var health: PlayerHealth

var _stage: Label
var _goal: Label
var _hp: Label
var _banner: Label
var _banner_sub: Label
var _banner_left := 0.0
## The bar's trailing part, which drains after a hit.
var _lag := 1.0
var _hit_kick := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stage = _add(UiTheme.label("", 20, UiTheme.DIM, 6))
	_goal = _add(UiTheme.label("", 40, UiTheme.TEXT, 10))
	_hp = _add(UiTheme.label("", 16, UiTheme.TEXT, 5))
	_banner = _add(UiTheme.label("", 54, UiTheme.ACCENT, 14))
	_banner_sub = _add(UiTheme.label("", 24, UiTheme.TEXT, 8))
	run.stage_started.connect(_on_stage_started)
	run.stage_cleared.connect(func(index: int) -> void:
		_show("STAGE CLEAR", "next: %s" % RunDirector.TITLES[index + 1], run.settings.clear_pause))
	run.run_failed.connect(func(reason: String) -> void:
		_show(reason, "stage %d of 3   %s\nR to try again" % [run.stage_index + 1, Hud.format_time(run.run_time)], INF))
	run.run_won.connect(func(time: float) -> void:
		_show("RUN COMPLETE", "%s\nR to run again" % Hud.format_time(time), INF))
	health.hurt.connect(func(_amount: float) -> void: _hit_kick = 1.0)


func _add(label: Label) -> Label:
	add_child(label)
	return label


func _on_stage_started(index: int) -> void:
	_show("STAGE %d  %s" % [index + 1, run.title()], _goal_text(), 2.6)


func _show(title: String, sub: String, seconds: float) -> void:
	_banner.text = title
	_banner_sub.text = sub
	_banner_left = seconds


func _goal_text() -> String:
	match run.stage():
		RunDirector.Stage.SURVIVE:
			return "stay alive for %d seconds" % roundi(run.settings.survive_seconds)
		RunDirector.Stage.RACE:
			return "get out of the bottom of the spiral"
	return "kill %d enemies" % run.settings.kill_target


func _process(delta: float) -> void:
	_banner_left = maxf(_banner_left - delta, 0.0)
	_hit_kick = maxf(_hit_kick - delta * 3.0, 0.0)
	var fraction := health.health / maxf(health.max_health, 1.0)
	_lag = maxf(fraction, _lag - delta * 0.6)
	_stage.text = "STAGE %d / 3   %s" % [run.stage_index + 1, run.title()]
	_goal.text = _status_text()
	_hp.text = "%d / %d" % [ceili(health.health), roundi(health.max_health)]
	_banner.modulate.a = clampf(_banner_left * 2.5, 0.0, 1.0)
	_banner_sub.modulate.a = _banner.modulate.a
	_layout()
	queue_redraw()


## The goal's progress: time left, or kills.
func _status_text() -> String:
	if run.stage() == RunDirector.Stage.KILL:
		return "%d / %d KILLS" % [mini(run.stage_kills(), run.settings.kill_target), run.settings.kill_target]
	var left := run.time_left()
	if left < 0.0:
		return Hud.format_time(run.stage_time)
	return Hud.format_time(left) if run.stage() == RunDirector.Stage.SURVIVE else "%s LEFT" % Hud.format_time(left)


func _layout() -> void:
	var cx := size.x * 0.5
	_center(_stage, cx, 12.0)
	_center(_goal, cx, 38.0)
	_center(_banner, cx, size.y * 0.3)
	_center(_banner_sub, cx, size.y * 0.3 + 70.0)
	_hp.reset_size()
	_hp.position = Vector2(24.0 + BAR_SIZE.x + 10.0, 20.0)


func _center(label: Label, cx: float, y: float) -> void:
	label.reset_size()
	label.position = Vector2(cx - label.size.x * 0.5, y)


func _draw() -> void:
	var fraction := clampf(health.health / maxf(health.max_health, 1.0), 0.0, 1.0)
	var at := Vector2(24.0, 22.0) + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _hit_kick * 3.0
	draw_rect(Rect2(at - Vector2(3.0, 3.0), BAR_SIZE + Vector2(6.0, 6.0)), Color(0.04, 0.02, 0.1, 0.7))
	draw_rect(Rect2(at, Vector2(BAR_SIZE.x * _lag, BAR_SIZE.y)), Color(1.0, 0.9, 0.85, 0.55))
	var color := LOW_COLOR if fraction < 0.3 else HEALTH_COLOR
	draw_rect(Rect2(at, Vector2(BAR_SIZE.x * fraction, BAR_SIZE.y)), color.lerp(Color.WHITE, _hit_kick * 0.6))
