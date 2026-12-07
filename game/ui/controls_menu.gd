class_name ControlsMenu
extends PanelContainer
## The key bindings list, opened from the Esc menu. Click an action's key,
## then press the key or mouse button you want for it; Esc cancels. A key
## that more than one action uses is flagged in red, except right click on
## blink and the right hand, which share it on purpose (GameSettings).

signal closed

## Action name to its key button and its conflict label.
var _rows: Dictionary = {}
## The action waiting for a new key, or empty.
var _waiting: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(620.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := UiTheme.label("CONTROLS", 30, UiTheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(UiTheme.label("Click a key, then press the new key or mouse button. Esc cancels.", 13, UiTheme.DIM))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600.0, 440.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for row: Array in GameSettings.REBINDABLE:
		_add_row(grid, row[0], row[1])
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	_button(buttons, "Reset all to defaults", func() -> void: GameSettings.reset_bindings())
	_button(buttons, "Back", _close)
	GameSettings.changed.connect(_refresh)
	visibility_changed.connect(func() -> void:
		_waiting = &""
		_refresh())
	_refresh()


func _add_row(grid: GridContainer, action: StringName, text: String) -> void:
	var name_label := UiTheme.label(text, 15)
	name_label.custom_minimum_size.x = 210.0
	grid.add_child(name_label)
	var b := Button.new()
	b.custom_minimum_size.x = 160.0
	b.pressed.connect(func() -> void:
		_waiting = action
		_refresh())
	grid.add_child(b)
	var note := UiTheme.label("", 12, Color(1.0, 0.45, 0.42))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(note)
	_rows[action] = [b, note]


## Catches the next key or click before the buttons see it, so left click
## and the wheel can be bound too.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _waiting == &"":
		if event.is_action_pressed(&"pause"):
			get_viewport().set_input_as_handled()
			_close()
		return
	var key := event as InputEventKey
	if key and key.pressed and key.physical_keycode == KEY_ESCAPE:
		_waiting = &""
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if GameSettings.bindable(event):
		var action := _waiting
		_waiting = &""
		get_viewport().set_input_as_handled()
		GameSettings.set_binding(action, event)


func _refresh() -> void:
	for action: StringName in _rows:
		var b: Button = _rows[action][0]
		var note: Label = _rows[action][1]
		b.text = "press a key..." if action == _waiting else GameSettings.key_label(action)
		var clash := GameSettings.conflicts(action)
		note.text = "also: " + ", ".join(clash) if not clash.is_empty() else ""


func _close() -> void:
	_waiting = &""
	closed.emit()


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
