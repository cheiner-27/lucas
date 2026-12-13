class_name SpellCrafter
extends Node
## Spell crafting input. Each press adds one element from your kit to the code
## (three of them); a click confirms it, which crafts the spell into a slot
## without casting it. A click with no code typed casts the spell in the slot
## once its cooldown is over.
##
## Two settings are prototyped side by side (docs/SPELLS.md):
## - `scheme`, how a code is typed: menu first, keys always live, or radial.
## - `loadout`, where crafted spells are kept: one hand, two hands, or a
##   four-slot hotbar.
##
## Casting only reports the spell (spell_created). main.gd forwards it to the
## player and to SpellCombat, which carry out the built spells.
##
## Three spells change how a cast works here:
## - Carbon Copy casts the last active spell you cast instead, and its own
##   cooldown is a share (copy_share) of that spell's.
## - Crush and Recall Tower take two clicks: the first starts them, the next
##   finishes them (even during a cooldown), and their cooldown starts once
##   SpellCombat says they are over (two_click_ended).
## - Haste cuts every cooldown started while it has stacks (cooldown_scale).

signal rune_entered(slot: int)
signal fizzled
## A click on a code with fewer than three presses. The code is kept.
signal code_incomplete
## A radial direction that would make no spell was flicked at.
signal pick_blocked
## A click on an aimed spell with nothing in range to aim at.
signal cast_blocked(spell: Dictionary)
## A click on a spell whose cooldown is not over yet.
signal cast_cooling(spell: Dictionary)
## A spell was cast.
signal spell_created(spell: Dictionary)
## A code was confirmed and its spell put into a slot (not cast).
signal spell_crafted(spell: Dictionary)
## The passives switched on changed: the passive slot, or every passive on
## the hotbar.
signal passives_changed(ids: Array[StringName])
signal menu_toggled(open: bool)
## Hotbar: a slot was selected.
signal slot_selected(index: int)

## How a code is typed. The values keep the order older saves used: 0 was the
## number code (now menu first) and 2 the arrow keys (now keys always live).
enum Scheme { MENU, RADIAL, KEYS }
## Where crafted spells are kept.
enum Loadout { ONE_HAND, TWO_HANDS, HOTBAR }
## What a click did.
enum Result { NONE, CAST, CRAFTED, FIZZLED, BLOCKED, COOLING, INCOMPLETE }

const SCHEME_NAMES: PackedStringArray = ["Menu first", "Radial", "Keys always live"]
const LOADOUT_NAMES: PackedStringArray = ["One hand", "Two hands", "Hotbar"]
## One key per kit slot. On a gamepad the D-pad types them: up, right, down,
## left, which is also the radial's slot order (clockwise from the top).
const RUNE_ACTIONS: Array[StringName] = [&"rune_1", &"rune_2", &"rune_3", &"rune_4"]
const HOTBAR_ACTIONS: Array[StringName] = [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4"]
const HOTBAR_SIZE := 4
## Left click casts hand 0; right click casts hand 1 (two hands only).
const HAND_ACTIONS: Array[StringName] = [&"spell_cast", &"spell_cast_2"]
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

var scheme: Scheme = Scheme.MENU: set = set_scheme
var loadout: Loadout = Loadout.ONE_HAND: set = set_loadout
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
## Multiplies every cooldown as it starts (Haste). Left empty, 1.
var cooldown_scale: Callable
## Returns true while a two-click spell's first cast is waiting for its
## second (main.gd points it at SpellCombat).
var is_pending: Callable
## Carbon Copy's cooldown as a share of the copied spell's.
var copy_share := 0.5
## Degrees of turn per mouse count for the radial. Below 0, the player's
## mouse sensitivity is used.
var radial_sensitivity := -1.0

## Slots pressed so far, at most three.
var code: Array = []
## The active spells in hand. One hand uses hands[0]; two hands use both,
## cast with left and right click.
var hands: Array[Dictionary] = [{}, {}]
## Two hands: the hand the next crafted active spell goes into. It starts
## with the left and alternates.
var next_hand := 0
## The passive slot (one hand and two hands).
var passive: Dictionary = {}
## Hotbar: four slots, each holding an active or a passive spell, or {}.
var bar: Array[Dictionary] = [{}, {}, {}, {}]
## Hotbar: the selected slot, which a left click casts.
var selected := 0
## Seconds left before each spell id can be cast again.
var cooldowns: Dictionary = {}
## The length each running cooldown started at, for the sweep.
var cooldown_totals: Dictionary = {}
## The last active spell cast (never Carbon Copy itself), which Carbon Copy
## casts.
var last_cast: Dictionary = {}
## Two-click spells started and not yet over: spell id to the slot spell
## whose cooldown starts when they are (Carbon Copy, if it cast them).
var _pending_owner: Dictionary = {}
## The mix menu (menu first and keys always live) or the radial is showing.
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
			cooldown_totals.erase(id)
	if scheme == Scheme.RADIAL and menu_open:
		_poll_stick()


## Feed one input event; returns true if crafting used it. Public so tests can
## drive the crafter with synthetic events.
func handle_input(event: InputEvent) -> bool:
	if not enabled:
		return false
	match scheme:
		Scheme.MENU:
			return _menu_input(event)
		Scheme.RADIAL:
			return _radial_input(event)
		_:
			return _keys_input(event)


## Add one element to the code. A fourth press starts a new code.
func push_rune(slot: int) -> void:
	if slot < 0 or slot >= kit.size():
		return
	if code.size() >= SpellBook.CODE_LENGTH:
		code.clear()
	code.append(slot)
	rune_entered.emit(slot)


## What a click would cast from the code right now, or {} if it makes nothing.
func preview() -> Dictionary:
	return SpellBook.spell_for(elements_of(code))


## What a click of `hand` casts with no code typed: the spell in that hand,
## or on the hotbar the selected slot if it holds an active spell.
func ready_spell(hand := 0) -> Dictionary:
	match loadout:
		Loadout.HOTBAR:
			var spell := bar[selected]
			if hand != 0 or spell.is_empty() or SpellBook.is_passive(spell):
				return {}
			return spell
		Loadout.TWO_HANDS:
			return hands[hand]
		_:
			return hands[0] if hand == 0 else {}


## The spell whose target markers show: the code being typed, or else the
## spell ready for left click, or the right hand's if only that one is aimed.
## Carbon Copy shows the spell it would cast.
func aim_spell() -> Dictionary:
	if not code.is_empty():
		return preview()
	var left := resolve(ready_spell(0))
	var right := resolve(ready_spell(1))
	return left if left.is_empty() or SpellBook.is_aimed(left) or not SpellBook.is_aimed(right) else right


## The spell a click on `spell` actually casts: the spell itself, or for
## Carbon Copy the last spell cast ({} if there is none yet).
func resolve(spell: Dictionary) -> Dictionary:
	if spell.get("id") == &"carbon_copy":
		return last_cast
	return spell


## The ids of the passives switched on.
func passives_on() -> Array[StringName]:
	var out: Array[StringName] = []
	if loadout != Loadout.HOTBAR:
		if not passive.is_empty():
			out.append(passive["id"])
		return out
	for spell in bar:
		if not spell.is_empty() and SpellBook.is_passive(spell) and not out.has(spell["id"]):
			out.append(spell["id"])
	return out


## A click of `hand` (0 is left click, 1 right click). With a code typed it
## crafts (see _craft). With none it casts the spell ready in that hand
## (Carbon Copy: the last spell cast), unless it is still cooling down or an
## aimed spell has nothing in range. A two-click spell waiting for its second
## click always takes it.
func create(hand := 0) -> Result:
	if not code.is_empty():
		return _craft(hand)
	var spell := ready_spell(hand)
	if spell.is_empty():
		return Result.NONE
	var cast := resolve(spell)
	if not cast.is_empty() and is_pending.is_valid() and is_pending.call(cast["id"]):
		spell_created.emit(cast)
		return Result.CAST
	if cooldown_left(spell) > 0.0:
		cast_cooling.emit(spell)
		return Result.COOLING
	if cast.is_empty() or (can_cast.is_valid() and not can_cast.call(cast)):
		cast_blocked.emit(spell)
		return Result.BLOCKED
	if SpellBook.is_two_click(cast):
		_pending_owner[cast["id"]] = spell
	else:
		_start_cooldown(spell, cast)
	last_cast = cast
	spell_created.emit(cast)
	return Result.CAST


## A two-click spell is over (finished, or it ran out): its cooldown starts.
func two_click_ended(spell_id: StringName) -> void:
	var owner: Dictionary = _pending_owner.get(spell_id, {})
	_pending_owner.erase(spell_id)
	if not owner.is_empty():
		_start_cooldown(owner, SpellBook.by_id(spell_id))


## Confirm the code: its spell goes into a slot (see _keep) and is not cast,
## so cooldowns and targets don't matter. Three different elements fizzle; a
## code shorter than three presses is refused and kept.
func _craft(hand: int) -> Result:
	if code.size() < SpellBook.CODE_LENGTH:
		code_incomplete.emit()
		return Result.INCOMPLETE
	var spell := preview()
	if spell.is_empty(): # every full code makes a spell now; kept for safety
		fizzle_code = code.duplicate()
		fizzle_time = 1.0
		code.clear()
		fizzled.emit()
		return Result.FIZZLED
	code.clear()
	_keep(spell, hand)
	spell_crafted.emit(spell)
	return Result.CRAFTED


## Start `spell`'s cooldown for casting `cast`: the cast spell's cooldown
## (a share of it for Carbon Copy), cut by Haste.
func _start_cooldown(spell: Dictionary, cast: Dictionary) -> void:
	if not cooldown_for.is_valid():
		return
	var seconds: float = cooldown_for.call(cast["id"])
	if spell["id"] != cast["id"]:
		seconds *= copy_share
	if cooldown_scale.is_valid():
		seconds *= float(cooldown_scale.call())
	if seconds > 0.0:
		cooldowns[spell["id"]] = seconds
		cooldown_totals[spell["id"]] = seconds


## Where a crafted spell goes:
## - One hand: an active spell into the hand, a passive into the passive slot.
## - Two hands: see _keep_in_hands; a passive into the passive slot.
## - Hotbar: the first empty slot, otherwise the selected slot. An active
##   spell also becomes the selected one, so the next click recasts it.
func _keep(spell: Dictionary, hand: int) -> void:
	if loadout == Loadout.HOTBAR:
		var i := _first_empty_slot()
		if i < 0:
			i = selected
		bar[i] = spell
		if not SpellBook.is_passive(spell):
			select_slot(i)
		passives_changed.emit(passives_on())
	elif SpellBook.is_passive(spell):
		passive = spell
		passives_changed.emit(passives_on())
	elif loadout == Loadout.TWO_HANDS:
		_keep_in_hands(spell, hand)
	else:
		hands[0] = spell


## Two hands. A new spell replaces the older of the two: the left hand
## first, then the right, then the left again. A spell already in a hand
## stays there when crafted with that hand's click, and swaps hands with the
## other spell when crafted with the other click. The older spell is still
## the one replaced next, wherever it moved to.
func _keep_in_hands(spell: Dictionary, hand: int) -> void:
	var held := hand_holding(spell)
	if held < 0:
		hands[next_hand] = spell
		next_hand = 1 - next_hand
	elif held != hand:
		hands[held] = hands[hand]
		hands[hand] = spell
		next_hand = 1 - next_hand


## Two hands: the hand holding this spell, or -1.
func hand_holding(spell: Dictionary) -> int:
	for i in hands.size():
		if not hands[i].is_empty() and hands[i]["id"] == spell.get("id"):
			return i
	return -1


func _first_empty_slot() -> int:
	for i in bar.size():
		if bar[i].is_empty():
			return i
	return -1


## Hotbar: select a slot. Out-of-range values wrap, for the scroll wheel.
func select_slot(index: int) -> void:
	selected = wrapi(index, 0, HOTBAR_SIZE)
	slot_selected.emit(selected)


func cooldown_left(spell: Dictionary) -> float:
	if spell.is_empty():
		return 0.0
	return float(cooldowns.get(spell["id"], 0.0))


## 1 just after a cast, falling to 0 when the spell is ready again.
func cooldown_fraction(spell: Dictionary) -> float:
	var left := cooldown_left(spell)
	var total := float(cooldown_totals.get(spell.get("id"), 0.0))
	return clampf(left / total, 0.0, 1.0) if left > 0.0 and total > 0.0 else 0.0


## The radial owns the mouse and right stick, so the camera must not turn.
func look_locked() -> bool:
	return scheme == Scheme.RADIAL and menu_open


func elements_of(slots: Array) -> Array:
	var out := []
	for slot: int in slots:
		out.append(kit[slot])
	return out


## The spells the code could still become with `slot` added: the radial
## labels each direction with these, and can't pick one with none.
func spells_if_added(slot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if slot >= kit.size() or code.size() >= SpellBook.CODE_LENGTH:
		return out
	var partial := elements_of(code + [slot])
	for spell in SpellBook.spells_for_kit(kit):
		if SpellBook.can_finish(partial, spell):
			out.append(spell)
	return out


func set_scheme(value: Scheme) -> void:
	if value == scheme:
		return
	_set_menu(false)
	code.clear()
	scheme = value


## Switching loadout empties every slot.
func set_loadout(value: Loadout) -> void:
	if value == loadout:
		return
	loadout = value
	code.clear()
	_set_menu(false)
	_clear_slots()


func _clear_slots() -> void:
	last_cast = {}
	hands = [{}, {}]
	next_hand = 0
	passive = {}
	bar = [{}, {}, {}, {}]
	selected = 0
	passives_changed.emit(passives_on())


func set_kit(value: Array) -> void:
	if value == kit:
		return
	kit = value.duplicate()
	# Keys moved, so the code goes, and every slot empties: a run keeps one
	# kit, so this only happens while trying kits out.
	code.clear()
	_set_menu(false)
	_clear_slots()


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


# --- Menu first: the menu key opens the menu, element keys type, click casts ---

func _menu_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"spell_menu"):
		code.clear() # opening starts fresh, closing drops the code
		_set_menu(not menu_open)
		return true
	var hand := _cast_hand(event)
	if hand >= 0:
		# Menu open: craft the code (or cast the ready spell) and close it.
		# Menu closed: cast the ready spell.
		var result := create(hand)
		if result == Result.CAST or result == Result.CRAFTED:
			_set_menu(false)
		return menu_open or result != Result.NONE
	if menu_open:
		var slot := _action_slot(event, RUNE_ACTIONS)
		if slot >= 0:
			push_rune(slot)
			return true
	return _hotbar_input(event)


# --- Keys always live: element keys type at any time, click casts -------------

func _keys_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"spell_menu"):
		_set_menu(not menu_open) # only shows or hides the recipe list
		return true
	var slot := _action_slot(event, RUNE_ACTIONS)
	if slot >= 0:
		push_rune(slot)
		return true
	var hand := _cast_hand(event)
	if hand >= 0:
		return create(hand) != Result.NONE
	return _hotbar_input(event)


# --- Radial: hold Tab, flick through wheels, let go, click casts --------------

func _radial_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"spell_radial"):
		code.clear() # every press of Tab starts a fresh code; a tap clears it
		radial_center = Vector2.ZERO
		radial_trail.clear()
		_settle = 0.0
		_set_menu(true)
		return true
	if event.is_action_released(&"spell_radial"):
		_set_menu(false) # the code stays: aim, then click
		return true
	if menu_open and _radial_menu_input(event):
		return true
	var hand := _cast_hand(event)
	if hand >= 0:
		var result := create(hand)
		if result != Result.NONE:
			_set_menu(false)
		return result != Result.NONE
	return _hotbar_input(event)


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
		var slot := _action_slot(event, RUNE_ACTIONS)
		if slot >= 0:
			_radial_pick(slot)
			return true
	return false


## Pick the element in that direction and open the next wheel further out.
## A direction that could no longer make any spell can't be picked.
func _radial_pick(slot: int) -> void:
	radial_cursor = Vector2.ZERO
	_settle = RADIAL_SETTLE
	var depth := code.size()
	if slot >= kit.size() or depth >= SpellBook.CODE_LENGTH:
		return
	if spells_if_added(slot).is_empty():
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


# --- Helpers -------------------------------------------------------------------

func _set_menu(open: bool) -> void:
	if open == menu_open:
		return
	menu_open = open
	radial_cursor = Vector2.ZERO
	# A stick already pushed when the radial opens must come back first.
	_stick_armed = false
	menu_toggled.emit(open)


## Hotbar: the slot keys select a slot, and the scroll wheel steps through
## them. Other loadouts leave these keys alone.
func _hotbar_input(event: InputEvent) -> bool:
	if loadout != Loadout.HOTBAR:
		return false
	var slot := _action_slot(event, HOTBAR_ACTIONS)
	if slot >= 0:
		select_slot(slot)
		return true
	if event.is_action_pressed(&"hotbar_next"):
		select_slot(selected + 1)
		return true
	if event.is_action_pressed(&"hotbar_prev"):
		select_slot(selected - 1)
		return true
	return false


func _action_slot(event: InputEvent, actions: Array[StringName]) -> int:
	for i in actions.size():
		if event.is_action_pressed(actions[i]):
			return i
	return -1


## Which hand a cast click is for: 0 for left click, 1 for right click (two
## hands only), or -1 if the event is not a cast.
func _cast_hand(event: InputEvent) -> int:
	var hand := _action_slot(event, HAND_ACTIONS)
	if hand < 0 or (hand == 1 and loadout != Loadout.TWO_HANDS):
		return -1
	# The click that captures the mouse is not a cast.
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return -1
	return hand
