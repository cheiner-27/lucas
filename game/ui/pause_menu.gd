class_name PauseMenu
extends Control
## Esc menu: pauses the game and holds the player settings (GameSettings).

signal resume_requested
signal restart_requested
signal clear_best_requested

var _panel: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.45)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(520.0, 0.0)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title := UiTheme.label("PAUSED", 30, UiTheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	_button(buttons, "Resume", func() -> void: resume_requested.emit())
	_button(buttons, "Restart run", func() -> void: restart_requested.emit())
	_button(buttons, "Clear best time", func() -> void: clear_best_requested.emit())
	_button(buttons, "Fullscreen", _toggle_fullscreen)
	if not OS.has_feature("web"):
		_button(buttons, "Quit", func() -> void: get_tree().quit())

	box.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	_slider(grid, "Mouse sensitivity", "mouse_sensitivity", 0.01, 0.3, 0.005, "%.3f°")
	_slider(grid, "Field of view", "fov", 70.0, 130.0, 1.0, "%d°")
	_slider(grid, "Gamepad look speed", "gamepad_look_speed", 60.0, 480.0, 5.0, "%d°/s")
	_slider(grid, "Head bob", "head_bob", 0.0, 1.5, 0.05, "%.2f")
	_slider(grid, "Screen shake", "screen_shake", 0.0, 1.5, 0.05, "%.2f")
	_check(grid, "Invert look Y", "invert_y")
	_check(grid, "Speed lines", "speed_lines")
	_sprint_mode(grid)
	var note := UiTheme.label("Sensitivity is degrees per mouse count (0.07 = Source games at 3.2).", 13, UiTheme.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)


func _process(_delta: float) -> void:
	if visible:
		_panel.reset_size()
		_panel.position = ((size - _panel.size) * 0.5).round()


func _slider(grid: GridContainer, text: String, key: String, lo: float, hi: float, step: float, fmt: String) -> void:
	grid.add_child(UiTheme.label(text, 16))
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(GameSettings.get(key))
	s.custom_minimum_size.x = 200.0
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(s)
	var value := UiTheme.label(fmt % s.value, 15, UiTheme.DIM)
	value.custom_minimum_size.x = 70.0
	grid.add_child(value)
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_value(key, v)
		value.text = fmt % v)


func _check(grid: GridContainer, text: String, key: String) -> void:
	grid.add_child(UiTheme.label(text, 16))
	var c := CheckBox.new()
	c.button_pressed = bool(GameSettings.get(key))
	c.toggled.connect(func(on: bool) -> void: GameSettings.set_value(key, on))
	grid.add_child(c)
	grid.add_child(Control.new())


func _sprint_mode(grid: GridContainer) -> void:
	grid.add_child(UiTheme.label("Sprint", 16))
	var o := OptionButton.new()
	o.add_item("Hold Shift", GameSettings.SprintMode.HOLD)
	o.add_item("Toggle", GameSettings.SprintMode.TOGGLE)
	o.add_item("Always sprint", GameSettings.SprintMode.ALWAYS)
	o.selected = GameSettings.sprint_mode
	o.item_selected.connect(func(i: int) -> void: GameSettings.set_value("sprint_mode", i))
	grid.add_child(o)
	grid.add_child(Control.new())


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
