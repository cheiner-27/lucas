class_name PauseMenu
extends Control
## Esc menu: pauses the game and holds the player settings (GameSettings),
## including how spells are typed, where they are kept, your spell kit, and
## the Controls list for key bindings.

signal resume_requested
signal restart_requested
signal clear_best_requested

var _panel: PanelContainer
var _buttons: HBoxContainer
var _spell_option: OptionButton
var _loadout_option: OptionButton
var _controls: ControlsMenu
var _kit_buttons: Array[Button] = []
var _kit_note: Label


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
	_buttons = buttons
	_button(buttons, "Resume", func() -> void: resume_requested.emit())
	_button(buttons, "Restart run", func() -> void: restart_requested.emit())
	_button(buttons, "Clear best time", func() -> void: clear_best_requested.emit())
	_button(buttons, "Controls", func() -> void: _show_controls(true))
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

	box.add_child(HSeparator.new())
	_spell_settings(box)

	_controls = ControlsMenu.new()
	_controls.visible = false
	_controls.closed.connect(func() -> void: _show_controls(false))
	add_child(_controls)
	visibility_changed.connect(func() -> void:
		_show_controls(false)
		if visible:
			_refresh_spells())


func _process(_delta: float) -> void:
	if visible:
		for p: Control in [_panel, _controls]:
			p.reset_size()
			p.position = ((size - p.size) * 0.5).round()


## The Controls list takes the settings panel's place while open.
func _show_controls(on: bool) -> void:
	_controls.visible = on
	_panel.visible = not on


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


func _spell_settings(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var label := UiTheme.label("Spell input", 16)
	label.custom_minimum_size.x = 96.0
	row.add_child(label)
	_spell_option = OptionButton.new()
	for i in SpellCrafter.SCHEME_NAMES.size():
		_spell_option.add_item(SpellCrafter.SCHEME_NAMES[i], i)
	_spell_option.item_selected.connect(func(i: int) -> void: GameSettings.set_value("spell_input", i))
	row.add_child(_spell_option)
	row.add_child(UiTheme.label("F2 switches in game", 13, UiTheme.DIM))

	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 12)
	box.add_child(slots_row)
	var slots_label := UiTheme.label("Spell slots", 16)
	slots_label.custom_minimum_size.x = 96.0
	slots_row.add_child(slots_label)
	_loadout_option = OptionButton.new()
	for i in SpellCrafter.LOADOUT_NAMES.size():
		_loadout_option.add_item(SpellCrafter.LOADOUT_NAMES[i], i)
	_loadout_option.item_selected.connect(func(i: int) -> void: GameSettings.set_value("spell_loadout", i))
	slots_row.add_child(_loadout_option)
	slots_row.add_child(UiTheme.label("F5 switches in game", 13, UiTheme.DIM))

	var kit_row := HBoxContainer.new()
	kit_row.add_theme_constant_override("separation", 6)
	box.add_child(kit_row)
	var kit_label := UiTheme.label("Spell kit", 16)
	kit_label.custom_minimum_size.x = 102.0
	kit_row.add_child(kit_label)
	for e in SpellBook.ELEMENT_COUNT:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.x = 84.0
		var col: Color = SpellBook.ELEMENT_COLORS[e]
		for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(key, col)
		b.toggled.connect(_on_kit_toggled.bind(e))
		kit_row.add_child(b)
		# Without this a picked element turns grey while hovered.
		b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
		_kit_buttons.append(b)
	_kit_note = UiTheme.label("", 13, UiTheme.DIM)
	box.add_child(_kit_note)
	_refresh_spells()


## Picking adds an element to the end of the kit, so the order you pick in
## sets keys 1 to 4. Unpicking closes the gap.
func _on_kit_toggled(on: bool, element: int) -> void:
	var kit: Array = GameSettings.spell_kit.duplicate()
	if on and not kit.has(element):
		if kit.size() >= SpellBook.KIT_SIZE:
			_kit_buttons[element].set_pressed_no_signal(false)
			_kit_note.text = "Your kit holds 4. Unpick one first."
			return
		kit.append(element)
	elif not on:
		kit.erase(element)
	GameSettings.set_value("spell_kit", kit)
	_refresh_spells()


func _refresh_spells() -> void:
	_spell_option.selected = GameSettings.spell_input
	_loadout_option.selected = GameSettings.spell_loadout
	var kit: Array = GameSettings.spell_kit
	for e in _kit_buttons.size():
		var slot := kit.find(e)
		_kit_buttons[e].set_pressed_no_signal(slot >= 0)
		var element_name := SpellBook.ELEMENT_NAMES[e]
		_kit_buttons[e].text = "%d  %s" % [slot + 1, element_name] if slot >= 0 else element_name
	if kit.size() < SpellBook.KIT_SIZE:
		_kit_note.text = "%d of 4 picked. The order you pick in sets element keys 1 to 4 (radial: up, right, down, left)." % kit.size()
	else:
		_kit_note.text = "The order you pick in sets element keys 1 to 4 (radial: up, right, down, left). Unpick one to change."


## Add a button to the row at the top (main.gd adds the level switch).
func add_button(text: String, action: Callable) -> void:
	_button(_buttons, text, action)
	# Keep Quit last.
	for child in _buttons.get_children():
		if child is Button and (child as Button).text == "Quit":
			_buttons.move_child(child, -1)


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
