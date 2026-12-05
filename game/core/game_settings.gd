extends Node
## Player preferences (autoload "GameSettings"). Movement tuning lives in
## MovementSettings instead; this is only what a settings menu would expose.

signal changed

enum SprintMode { HOLD, TOGGLE, ALWAYS }

const SAVE_PATH := "user://settings.cfg"
## Arrow keys move you, except in the arrow-key spell prototype, which types
## codes with them.
const ARROW_KEYS := {&"move_forward": KEY_UP, &"move_back": KEY_DOWN, &"move_left": KEY_LEFT, &"move_right": KEY_RIGHT}
## Includes Air, Dark and Light so both built spells (Void Tether, Eclipse
## Step) are in reach on a fresh install.
const DEFAULT_KIT := [SpellBook.Element.AIR, SpellBook.Element.DARK, SpellBook.Element.LIGHT, SpellBook.Element.FIRE]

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
## Which spell crafting prototype is live.
var spell_input: SpellCrafter.Scheme = SpellCrafter.Scheme.NUMBER_MENU
## SpellBook.Element ids in slot order: the first is key 1 and up.
var spell_kit: Array = DEFAULT_KIT.duplicate()


func _ready() -> void:
	load_settings()
	if OS.has_feature("web"):
		# Ctrl+W closes the browser tab and the page cannot stop it, so on the
		# web the slide lives on C only.
		for e: InputEvent in InputMap.action_get_events(&"crouch"):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_CTRL:
				InputMap.action_erase_event(&"crouch", e)
	apply_spell_bindings()


## Key names for the crouch/slide action as this build binds them.
static func crouch_keys() -> String:
	return "C" if OS.has_feature("web") else "Ctrl / C"


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	if key == "spell_input":
		apply_spell_bindings()
	save_settings()
	changed.emit()


## Step to the next spell crafting prototype (F2).
func cycle_spell_input() -> void:
	set_value("spell_input", (spell_input + 1) % SpellCrafter.SCHEME_NAMES.size())


## Two bindings depend on the spell prototype: in the number code prototype
## right click opens the mix menu instead of blinking, and in the arrow-key
## prototype the arrow keys type codes instead of moving you.
func apply_spell_bindings() -> void:
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.device = -1
	_set_event(&"blink", rmb, spell_input != SpellCrafter.Scheme.NUMBER_MENU)
	for action: StringName in ARROW_KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = ARROW_KEYS[action]
		key.device = -1
		_set_event(action, key, spell_input != SpellCrafter.Scheme.ARROWS)


func _set_event(action: StringName, event: InputEvent, present: bool) -> void:
	if not InputMap.has_action(action):
		return
	if present and not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
	elif not present and InputMap.action_has_event(action, event):
		InputMap.action_erase_event(action, event)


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
	spell_input = clampi(spell_input, 0, SpellCrafter.SCHEME_NAMES.size() - 1) as SpellCrafter.Scheme
	spell_kit = _valid_kit(spell_kit)


func _keys() -> PackedStringArray:
	return PackedStringArray(["mouse_sensitivity", "invert_y", "fov", "sprint_mode", "head_bob",
		"screen_shake", "speed_lines", "gamepad_look_speed", "spell_input", "spell_kit"])


## Up to KIT_SIZE different element ids, from whatever the file held.
static func _valid_kit(value: Variant) -> Array:
	var out := []
	if value is Array:
		for e: Variant in value:
			var id := int(e) if (e is int or e is float) else -1
			if id >= 0 and id < SpellBook.ELEMENT_COUNT and not out.has(id) and out.size() < SpellBook.KIT_SIZE:
				out.append(id)
	if out.is_empty():
		out = DEFAULT_KIT.duplicate()
	return out
