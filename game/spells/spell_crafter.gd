class_name SpellCrafter
extends Node
## Spell crafting input. Each press adds one element from your kit to the code
## (one to three of them); a left click confirms and casts whatever the code
## makes, and that spell stays in hand: with no code typed, a left click casts
## it again, once its cooldown is over. Three ways of typing a code are
## prototyped side by side (docs/SPELLS.md); `scheme` picks the live one.
##
## Casting only reports the spell (spell_created). main.gd forwards it to the
## player and to SpellCombat, which carry out the built spells.

signal rune_entered(slot: int)
signal fizzled
## A radial direction that would make no spell was flicked at.
signal pick_blocked
## Left click on an aimed spell with nothing in range to aim at.
signal cast_blocked(spell: Dictionary)
## Left click on a spell whose cooldown is not over yet.
signal cast_cooling(spell: Dictionary)
signal spell_created(spell: Dictionary)
signal menu_toggled(open: bool)

enum Scheme { NUMBER_MENU, RADIAL, ARROWS }
## What a left click did.
enum Result { NONE, CAST, FIZZLED, BLOCKED, COOLING }

const SCHEME_NAMES: PackedStringArray = ["Number code", "Radial", "Arrow keys"]
const NUMBER_ACTIONS: Array[StringName] = [&"rune_1", &"rune_2", &"rune_3", &"rune_4"]
## Slot order is clockwise from the top, so slot 1 is up, 2 right, 3 down, 4 left.
const DIRECTION_ACTIONS: Array[StringName] = [&"rune_up", &"rune_right", &"rune_down", &"rune_left"]
## Radial: how far the mouse has to move to pick, measured as the turn the same
## movement would make with your mouse sensitivity, so it feels the same at any
## mouse DPI.
const RADIAL_PICK_DEGREES := 14.0
## Radial: after a pick the mouse is ignored this long, so the tail end of a
## flick can't pick again in the next wheel.
const RADIAL_SETTLE := 0.15
## Radial: how far out each sub-wheel opens from the one before (screen px).
const RADIAL_LAYER_STEPS: Array[float] = [150.0, 125.0]
## Right stick deflection that picks in the radial, and the deflection it has
## to come back under before it can pick again.
const STICK_PICK := 0.75
const STICK_RESET := 0.35

var scheme: Scheme = Scheme.NUMBER_MENU: set = set_scheme
## Element ids in slot order.
var kit: Array = [SpellBook.Element.AIR, SpellBook.Element.DARK, SpellBook.Element.LIGHT, SpellBook.Element.FIRE]: set = set_kit
## False while paused or in a menu: input is ignored and the code is dropped.
var enabled := true: set = set_enabled
## Returns false when an aimed spell has nothing in range. main.gd points it
## at the player; left empty, every spell can be cast.
var can_cast: Callable
## Seconds of cooldown for a spell id. main.gd points it at SpellSettings;
## left empty, spells have no cooldown.
var cooldown_for: Callable
## Degrees of turn per mouse count for the radial. Below 0, the player's
## mouse sensitivity is used.
var radial_sensitivity := -1.0

## Slots pressed so far, at most three.
var code: Array = []
## The last active spell cast. A left click with no code casts it again.
var in_hand: Dictionary = {}
## The passive slot.
var passive: Dictionary = {}
## Seconds left before each spell id can be cast again.
var cooldowns: Dictionary = {}
## The mix menu (number code) or the radial is showing.
var menu_open := false
## Radial: the open wheel's center, as an offset from the screen center.
var radial_center := Vector2.ZERO
## Radial: the centers of the wheels already picked from, for drawing.
var radial_trail: Array[Vector2] = []
## Radial: mouse travel since the last pick, in degrees.
var radial_cursor := Vector2.ZERO
## The last code that fizzled, and a 1 to 0 timer the HUD flashes it with.
var fizzle_code: Array = []
var fizzle_time := 0.0

var _settle := 0.0
var _stick_armed := false


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	fizzle_time = maxf(fizzle_time - delta, 0.0)
	_settle = maxf(_settle - delta, 0.0)
	for id: StringName in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)
	if scheme == Scheme.RADIAL and menu_open:
		_poll_stick()


## Feed one input event; returns true if crafting used it. Public so tests can
## drive the crafter with synthetic events.
func handle_input(event: InputEvent) -> bool:
	if not enabled:
		return false
	match scheme:
		Scheme.NUMBER_MENU:
			return _number_input(event)
		Scheme.RADIAL:
			return _radial_input(event)
		_:
			return _arrow_input(event)


## Add one element to the code. A fourth press starts a new code.
func push_rune(slot: int) -> void:
	if slot < 0 or slot >= kit.size():
		return
	if code.size() >= SpellBook.CODE_LENGTH:
		code.clear()
	code.append(slot)
	rune_entered.emit(slot)


## What a left click would cast right now, or {} if the code makes nothing.
func preview() -> Dictionary:
	return SpellBook.spell_for(elements_of(code))


## Left click: cast what the code makes, or with no code typed, the spell in
## hand. An active spell fires and stays in hand; a passive one takes the
## passive slot. Three different elements fizzle. A spell still cooling down,
## or an aimed spell with nothing in range, is refused and the code is kept.
func create() -> Result:
	var from_code := not code.is_empty()
	var spell := preview() if from_code else in_hand
	if from_code and spell.is_empty():
		fizzle_code = code.duplicate()
		fizzle_time = 1.0
		code.clear()
		fizzled.emit()
		return Result.FIZZLED
	if spell.is_empty():
		return Result.NONE
	if cooldown_left(spell) > 0.0:
		cast_cooling.emit(spell)
		return Result.COOLING
	if can_cast.is_valid() and not can_cast.call(spell):
		cast_blocked.emit(spell)
		return Result.BLOCKED
	code.clear()
	if SpellBook.is_passive(spell):
		passive = spell
	else:
		in_hand = spell
	if cooldown_for.is_valid():
		var seconds: float = cooldown_for.call(spell["id"])
		if seconds > 0.0:
			cooldowns[spell["id"]] = seconds
	spell_created.emit(spell)
	return Result.CAST


func cooldown_left(spell: Dictionary) -> float:
	if spell.is_empty():
		return 0.0
	return float(cooldowns.get(spell["id"], 0.0))


## 1 just after a cast, falling to 0 when the spell is ready again.
func cooldown_fraction(spell: Dictionary) -> float:
	var left := cooldown_left(spell)
	if left <= 0.0 or not cooldown_for.is_valid():
		return 0.0
	var total: float = cooldown_for.call(spell["id"])
	return clampf(left / total, 0.0, 1.0) if total > 0.0 else 0.0


## The radial owns the mouse and right stick, so the camera must not turn.
func look_locked() -> bool:
	return scheme == Scheme.RADIAL and menu_open


func elements_of(slots: Array) -> Array:
	var out := []
	for slot: int in slots:
		out.append(kit[slot])
	return out


## What the code would make with `slot` added: the radial labels each
## direction with this.
func spell_if_added(slot: int) -> Dictionary:
	if slot >= kit.size() or code.size() >= SpellBook.CODE_LENGTH:
		return {}
	return SpellBook.spell_for(elements_of(code + [slot]))


func set_scheme(value: Scheme) -> void:
	if value == scheme:
		return
	_set_menu(false)
	code.clear()
	scheme = value


func set_kit(value: Array) -> void:
	if value == kit:
		return
	kit = value.duplicate()
	code.clear()
	_set_menu(false)
	# Keys moved, so the code goes. The spell in hand stays if the new kit can
	# still make it.
	if not in_hand.is_empty() and SpellBook.slots_of(in_hand, kit).is_empty():
		in_hand = {}


func set_enabled(value: bool) -> void:
	if value == enabled:
		return
	enabled = value
	if not enabled:
		_set_menu(false)
		code.clear()


## Up, right, down or left as a slot, from a stick, the radial cursor or any
## 2D direction in screen space (y down).
static func direction_slot(v: Vector2) -> int:
	if absf(v.x) > absf(v.y):
		return 1 if v.x > 0.0 else 3
	return 2 if v.y > 0.0 else 0


## The screen direction of a slot (y down).
static func slot_vector(slot: int) -> Vector2:
	return [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][slot]


# --- A. Number code: right click opens the menu, 1-4 type, left click casts ---

func _number_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"spell_menu"):
		code.clear() # opening starts fresh, closing drops the code
		_set_menu(not menu_open)
		return true
	if _is_cast(event):
		# Menu open: cast the code (or the spell in hand) and close it.
		# Menu closed: cast the spell in hand.
		var result := create()
		if result == Result.CAST:
			_set_menu(false)
		return menu_open or result != Result.NONE
	if not menu_open:
		return false
	var slot := _action_slot(event, NUMBER_ACTIONS)
	if slot < 0 and event is InputEventJoypadButton:
		slot = _action_slot(event, DIRECTION_ACTIONS) # D-pad types on a gamepad
	if slot >= 0:
		push_rune(slot)
		return true
	return false


# --- B. Radial: hold Tab, flick through wheels, let go, left click casts ------

func _radial_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"spell_radial"):
		code.clear() # every press of Tab starts a fresh code; a tap clears it
		radial_center = Vector2.ZERO
		radial_trail.clear()
		_settle = 0.0
		_set_menu(true)
		return true
	if event.is_action_released(&"spell_radial"):
		_set_menu(false) # the code stays: aim, then left click
		return true
	if menu_open and _radial_menu_input(event):
		return true
	if _is_cast(event):
		var result := create()
		if result != Result.NONE:
			_set_menu(false)
		return result != Result.NONE
	return false


## While the wheel is open, mouse motion moves the cursor and picks once it
## has gone far enough; a D-pad direction picks at once.
func _radial_menu_input(event: InputEvent) -> bool:
	var motion := event as InputEventMouseMotion
	if motion:
		if _settle <= 0.0:
			radial_cursor += motion.screen_relative * _degrees_per_count()
			if radial_cursor.length() >= RADIAL_PICK_DEGREES:
				_radial_pick(direction_slot(radial_cursor))
		return true
	if event is InputEventJoypadButton:
		var slot := _action_slot(event, DIRECTION_ACTIONS)
		if slot >= 0:
			_radial_pick(slot)
			return true
	return false


## Pick the element in that direction and open the next wheel further out.
## On the last wheel, a direction that would make nothing can't be picked.
func _radial_pick(slot: int) -> void:
	radial_cursor = Vector2.ZERO
	_settle = RADIAL_SETTLE
	var depth := code.size()
	if slot >= kit.size() or depth >= SpellBook.CODE_LENGTH:
		return
	if depth == SpellBook.CODE_LENGTH - 1 and spell_if_added(slot).is_empty():
		pick_blocked.emit()
		return
	push_rune(slot)
	if code.size() >= SpellBook.CODE_LENGTH:
		_set_menu(false) # nothing deeper to pick: aim and click
		return
	radial_trail.append(radial_center)
	radial_center += slot_vector(slot) * RADIAL_LAYER_STEPS[depth]


func _poll_stick() -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if not _stick_armed:
		_stick_armed = stick.length() < STICK_RESET
		return
	if _settle <= 0.0 and stick.length() >= STICK_PICK:
		_stick_armed = false
		_radial_pick(direction_slot(stick))


func _degrees_per_count() -> float:
	return radial_sensitivity if radial_sensitivity > 0.0 else GameSettings.mouse_sensitivity


# --- C. Arrow keys: type at any time, left click casts -------------------------

func _arrow_input(event: InputEvent) -> bool:
	var slot := _action_slot(event, DIRECTION_ACTIONS)
	if slot >= 0:
		push_rune(slot)
		return true
	if _is_cast(event):
		return create() != Result.NONE
	return false


# --- Helpers -------------------------------------------------------------------

func _set_menu(open: bool) -> void:
	if open == menu_open:
		return
	menu_open = open
	radial_cursor = Vector2.ZERO
	# A stick already pushed when the radial opens must come back first.
	_stick_armed = false
	menu_toggled.emit(open)


func _action_slot(event: InputEvent, actions: Array[StringName]) -> int:
	for i in actions.size():
		if event.is_action_pressed(actions[i]):
			return i
	return -1


func _is_cast(event: InputEvent) -> bool:
	if not event.is_action_pressed(&"spell_cast"):
		return false
	# The click that captures the mouse is not a cast.
	return not event is InputEventMouseButton or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
