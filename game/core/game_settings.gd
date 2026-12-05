extends Node
## Player preferences (autoload "GameSettings"). Movement tuning lives in
## MovementSettings instead; this is only what a settings menu would expose.

signal changed

enum SprintMode { HOLD, TOGGLE, ALWAYS }

const SAVE_PATH := "user://settings.cfg"

## Degrees of turn per mouse count. 0.022 x a Source-engine sensitivity.
var mouse_sensitivity := 0.07
var invert_y := false
## Horizontal field of view in degrees, measured at 16:9.
var fov := 100.0
var sprint_mode: SprintMode = SprintMode.HOLD
var head_bob := 1.0
var screen_shake := 1.0
var speed_lines := true
var gamepad_look_speed := 220.0


func _ready() -> void:
	load_settings()
	if OS.has_feature("web"):
		# Ctrl+W closes the browser tab and the page cannot stop it, so on the
		# web the slide lives on C only.
		for e: InputEvent in InputMap.action_get_events(&"crouch"):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_CTRL:
				InputMap.action_erase_event(&"crouch", e)


## Key names for the crouch/slide action as this build binds them.
static func crouch_keys() -> String:
	return "C" if OS.has_feature("web") else "Ctrl / C"


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	save_settings()
	changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in _keys():
		cfg.set_value("settings", key, get(key))
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	for key in _keys():
		if cfg.has_section_key("settings", key):
			set(key, cfg.get_value("settings", key))


func _keys() -> PackedStringArray:
	return PackedStringArray(["mouse_sensitivity", "invert_y", "fov", "sprint_mode", "head_bob",
		"screen_shake", "speed_lines", "gamepad_look_speed"])
