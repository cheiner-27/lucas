extends Node
## Player preferences (autoload "GameSettings"). Movement tuning lives in
## MovementSettings instead; this is only what a settings menu would expose,
## key bindings included.

signal changed

enum SprintMode { HOLD, TOGGLE, ALWAYS }

const SAVE_PATH := "user://settings.cfg"
## Includes Air, Dark and Light so both built spells (Void Tether, Eclipse
## Step) are in reach on a fresh install.
const DEFAULT_KIT := [SpellBook.Element.AIR, SpellBook.Element.DARK, SpellBook.Element.LIGHT, SpellBook.Element.FIRE]
## Every action the controls list can rebind, in the order it lists them,
## with its name there. Only keyboard and mouse bindings change; gamepad
## bindings stay as project.godot sets them (tools/setup_input_map.gd).
const REBINDABLE: Array = [
	[&"move_forward", "Move forward"], [&"move_back", "Move back"],
	[&"move_left", "Move left"], [&"move_right", "Move right"],
	[&"jump", "Jump"], [&"sprint", "Sprint"], [&"crouch", "Crouch / slide"], [&"blink", "Blink"],
	[&"spell_cast", "Cast (left hand)"], [&"spell_cast_2", "Cast right hand (two hands)"],
	[&"spell_menu", "Spell menu"], [&"spell_radial", "Spell radial (hold)"],
	[&"rune_1", "Element 1"], [&"rune_2", "Element 2"], [&"rune_3", "Element 3"], [&"rune_4", "Element 4"],
	[&"hotbar_1", "Hotbar slot 1"], [&"hotbar_2", "Hotbar slot 2"],
	[&"hotbar_3", "Hotbar slot 3"], [&"hotbar_4", "Hotbar slot 4"],
	[&"hotbar_next", "Hotbar next"], [&"hotbar_prev", "Hotbar previous"],
	[&"restart", "Restart"], [&"toggle_help", "Help"],
	[&"cycle_spell_input", "Next spell input"], [&"cycle_spell_loadout", "Next spell slots"],
]
## Pairs that share a key on purpose, so the controls list does not flag
## them: right click blinks, except with two hands, where it casts.
const SHARED_ON_PURPOSE: Array = [[&"blink", &"spell_cast_2"]]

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
## How spell codes are typed.
var spell_input: SpellCrafter.Scheme = SpellCrafter.Scheme.MENU
## Where crafted spells are kept.
var spell_loadout: SpellCrafter.Loadout = SpellCrafter.Loadout.ONE_HAND
## SpellBook.Element ids in slot order: the first is element key 1 and up.
var spell_kit: Array = DEFAULT_KIT.duplicate()
## Keyboard and mouse bindings changed from the defaults: action name to a
## list of encoded events (see _encode). Actions not listed use the defaults.
var bindings: Dictionary = {}

## Every rebindable action's events as project.godot sets them.
var _defaults: Dictionary = {}


func _ready() -> void:
	for row: Array in REBINDABLE:
		if InputMap.has_action(row[0]):
			_defaults[row[0]] = InputMap.action_get_events(row[0]).duplicate()
	load_settings()
	apply_bindings()


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	if key == "spell_loadout":
		apply_bindings()
	save_settings()
	changed.emit()


## Step to the next way of typing spell codes (F2).
func cycle_spell_input() -> void:
	set_value("spell_input", (spell_input + 1) % SpellCrafter.SCHEME_NAMES.size())


## Step to the next spell slot layout (F5).
func cycle_spell_loadout() -> void:
	set_value("spell_loadout", (spell_loadout + 1) % SpellCrafter.LOADOUT_NAMES.size())


# --- Key bindings -----------------------------------------------------------------

## Rebuild the input map: each rebindable action gets its gamepad defaults
## plus your keyboard and mouse bindings (or the defaults). Then two fixed
## rules:
## - On the web, Ctrl+W closes the browser tab and the page cannot stop it,
##   so the default slide lives on C only.
## - With two hands, the second cast's keys stop blinking.
func apply_bindings() -> void:
	for action: StringName in _defaults:
		InputMap.action_erase_events(action)
		for e: InputEvent in _events_for(action):
			InputMap.action_add_event(action, e)
	if OS.has_feature("web") and not bindings.has("crouch"):
		for e: InputEvent in InputMap.action_get_events(&"crouch"):
			if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_CTRL:
				InputMap.action_erase_event(&"crouch", e)
	if spell_loadout == SpellCrafter.Loadout.TWO_HANDS:
		for e: InputEvent in InputMap.action_get_events(&"spell_cast_2"):
			if InputMap.action_has_event(&"blink", e):
				InputMap.action_erase_event(&"blink", e)


func _events_for(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	var custom: Variant = bindings.get(str(action))
	for e: InputEvent in _defaults[action]:
		if custom == null or not _is_pc_event(e):
			out.append(e)
	if custom is Array:
		for data: Variant in custom:
			var e := _decode(data)
			if e:
				out.append(e)
	return out


## Bind one keyboard key or mouse button to an action, replacing its keyboard
## and mouse bindings. Pass save = false to change only this session (tests).
func set_binding(action: StringName, event: InputEvent, save := true) -> void:
	var data := _encode(event)
	if data.is_empty() or not _defaults.has(action):
		return
	bindings[str(action)] = [data]
	_binding_changed(save)


## Back to the defaults for one action, or for every action if none is named.
func reset_bindings(action: StringName = &"", save := true) -> void:
	if action == &"":
		bindings.clear()
	else:
		bindings.erase(str(action))
	_binding_changed(save)


func _binding_changed(save: bool) -> void:
	apply_bindings()
	if save:
		save_settings()
	changed.emit()


## The keyboard and mouse bindings of an action as text, like "W / Up".
func key_label(action: StringName) -> String:
	var names := PackedStringArray()
	for e: InputEvent in _pc_events(action):
		names.append(event_label(e))
	return " / ".join(names) if not names.is_empty() else "unbound"


## The names of the other rebindable actions that share a keyboard or mouse
## binding with this one, leaving out pairs that share on purpose.
func conflicts(action: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	var mine := _pc_keys(action)
	for row: Array in REBINDABLE:
		var other: StringName = row[0]
		if other == action or _shared_on_purpose(action, other):
			continue
		for k in _pc_keys(other):
			if mine.has(k):
				out.append(row[1])
				break
	return out


## An action's keyboard and mouse bindings as comparable text.
func _pc_keys(action: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for e: InputEvent in _pc_events(action):
		out.append(var_to_str(_encode(e)))
	return out


static func event_label(e: InputEvent) -> String:
	var key := e as InputEventKey
	if key:
		# The key's name on your keyboard layout (Z on QWERTY is W on AZERTY).
		# The headless display server used by tests has no layout.
		var code := key.physical_keycode
		if DisplayServer.get_name() != "headless":
			var local := DisplayServer.keyboard_get_keycode_from_physical(code)
			code = local if local != KEY_NONE else code
		return OS.get_keycode_string(code)
	var mouse := e as InputEventMouseButton
	if mouse:
		return _mouse_label(mouse.button_index)
	return e.as_text()


static func _mouse_label(button: MouseButton) -> String:
	var names := {MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click",
		MOUSE_BUTTON_MIDDLE: "Middle click", MOUSE_BUTTON_WHEEL_UP: "Wheel up",
		MOUSE_BUTTON_WHEEL_DOWN: "Wheel down", MOUSE_BUTTON_XBUTTON1: "Mouse 4",
		MOUSE_BUTTON_XBUTTON2: "Mouse 5"}
	return names.get(button, "Mouse %d" % button)


## True for a keyboard key or mouse button press that can be bound.
static func bindable(e: InputEvent) -> bool:
	var key := e as InputEventKey
	if key:
		return key.pressed and not key.echo and key.physical_keycode != KEY_NONE
	var mouse := e as InputEventMouseButton
	return mouse != null and mouse.pressed


func _pc_events(action: StringName) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if InputMap.has_action(action):
		for e: InputEvent in InputMap.action_get_events(action):
			if _is_pc_event(e):
				out.append(e)
	return out


func _shared_on_purpose(a: StringName, b: StringName) -> bool:
	for pair: Array in SHARED_ON_PURPOSE:
		if pair.has(a) and pair.has(b):
			return true
	return false


static func _is_pc_event(e: InputEvent) -> bool:
	return e is InputEventKey or e is InputEventMouseButton


## Events are saved as small dictionaries so the settings file stays readable.
static func _encode(e: InputEvent) -> Dictionary:
	var key := e as InputEventKey
	if key and key.physical_keycode != KEY_NONE:
		return {"key": int(key.physical_keycode)}
	var mouse := e as InputEventMouseButton
	if mouse:
		return {"mouse": int(mouse.button_index)}
	return {}


static func _decode(data: Variant) -> InputEvent:
	if not data is Dictionary:
		return null
	if data.has("key"):
		var key := InputEventKey.new()
		key.physical_keycode = int(data["key"]) as Key
		key.device = -1
		return key
	if data.has("mouse"):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = int(data["mouse"]) as MouseButton
		mouse.device = -1
		return mouse
	return null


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
	spell_loadout = clampi(spell_loadout, 0, SpellCrafter.LOADOUT_NAMES.size() - 1) as SpellCrafter.Loadout
	spell_kit = _valid_kit(spell_kit)


func _keys() -> PackedStringArray:
	return PackedStringArray(["mouse_sensitivity", "invert_y", "fov", "sprint_mode", "head_bob",
		"screen_shake", "speed_lines", "gamepad_look_speed", "spell_input", "spell_loadout",
		"spell_kit", "bindings"])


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
