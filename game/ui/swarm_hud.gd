class_name SwarmHud
extends PanelContainer
## The swarm sandbox readout (top right): how many enemies there are, what
## they cost each frame, and the keys that change the count.

var swarm: EnemySwarm

var _label: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.13, 0.72)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	_label = UiTheme.label("", 15)
	add_child(_label)


func _process(_delta: float) -> void:
	var fps := maxf(Engine.get_frames_per_second(), 1.0)
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_label.text = "\n".join([
		"SWARM SANDBOX",
		"enemies     %d / %d" % [swarm.count, swarm.settings.target_count],
		"moving      %.2f ms a tick (each enemy moves %d times a second)" % [swarm.sim_ms, roundi(swarm.settings.sim_rate)],
		"drawing     %.2f ms a frame" % swarm.draw_ms,
		"paths       %.2f ms a rebuild" % swarm.flow_ms,
		"frame       %.1f ms  (%d fps)" % [1000.0 / fps, roundi(fps)],
		"scripts     %.1f ms frame, %.1f ms physics" % [process_ms, physics_ms],
		"kills %d   touches %d" % [swarm.kills, swarm.touches],
		"= more   - fewer   K clear",
	])
	reset_size()
	position = Vector2(get_viewport_rect().size.x - size.x - 24.0, 20.0)
