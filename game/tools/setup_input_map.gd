extends SceneTree
## Writes the default input map into project.godot.
## Run once (or after changing bindings here):
##   godot --headless --path game --script res://tools/setup_input_map.gd
## After that, bindings can also be edited in Project Settings > Input Map.

const DEADZONE := 0.2


func _init() -> void:
	_action(&"move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action(&"move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action(&"look_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action(&"look_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action(&"look_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action(&"look_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_action(&"jump", [_key(KEY_SPACE), _joy(JOY_BUTTON_A)])
	_action(&"sprint", [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)])
	_action(&"crouch", [_key(KEY_CTRL), _key(KEY_C), _joy(JOY_BUTTON_B)])
	# Right mouse is only borrowed for the prototype; it will belong to a spell later.
	_action(&"blink", [_key(KEY_E), _mouse(MOUSE_BUTTON_RIGHT), _mouse(MOUSE_BUTTON_XBUTTON1), _joy(JOY_BUTTON_RIGHT_SHOULDER)])
	_action(&"restart", [_key(KEY_R), _joy(JOY_BUTTON_Y)])
	_action(&"pause", [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)])
	_action(&"toggle_tuning", [_key(KEY_F1), _key(KEY_TAB)])
	_action(&"toggle_debug", [_key(KEY_F3)])
	_action(&"toggle_help", [_key(KEY_H)])
	var err := ProjectSettings.save()
	print("Input map saved: ", error_string(err))
	quit(0 if err == OK else 1)


func _action(action_name: StringName, events: Array) -> void:
	for e: InputEvent in events:
		e.device = -1 # match every keyboard, mouse and controller
	ProjectSettings.set_setting("input/" + action_name, {"deadzone": DEADZONE, "events": events})


func _key(keycode: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
