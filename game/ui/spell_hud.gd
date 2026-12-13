class_name SpellHud
extends Control
## Spell crafting overlay, drawn in code like the HUD. Always shows the kit
## bar and your spell slots (bottom left)
## and, by the crosshair, what a click would cast right now (for aimed spells,
## whether anything is in range). On top of that, the live input's view: the
## mix menu (menu first), the radial's wheels, or the code strip and recipe
## list (keys always live). Key names follow your bindings.

const BADGE_RADIUS := 20.0
## The open radial wheel's radius; earlier wheels shrink to breadcrumbs.
const WHEEL_RADIUS := 92.0
## Screen directions for slots 1 to 4: up, right, down, left.
const DIRS: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const INK := Color(0.07, 0.05, 0.13)
const RED := Color(1.0, 0.4, 0.38)
## Keys always live: the recipe list stays up this long after a press.
const RECIPE_LINGER := 2.5
## Where the spell slots start, right of the kit badges.
const SLOTS_X := 360.0
const HOTBAR_BOX := 74.0
const HOTBAR_GAP := 8.0
const HOTBAR_WIDTH := HOTBAR_BOX * SpellCrafter.HOTBAR_SIZE + HOTBAR_GAP * (SpellCrafter.HOTBAR_SIZE - 1)

var crafter: SpellCrafter

var _font: Font
var _panel_box := StyleBoxFlat.new()
var _slot_box := StyleBoxFlat.new()
var _toast := ""
var _toast_sub := ""
var _toast_color := Color.WHITE
var _toast_time := 0.0
var _toast_length := 1.0
var _press_pop := 0.0
var _blocked_time := 0.0
var _since_press := 99.0
var _time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font = get_theme_default_font()
	_panel_box.bg_color = Color(0.07, 0.05, 0.13, 0.84)
	_panel_box.set_corner_radius_all(12)
	_panel_box.border_color = Color(1, 1, 1, 0.08)
	_panel_box.set_border_width_all(1)
	_slot_box.bg_color = Color(1, 1, 1, 0.06)
	_slot_box.set_corner_radius_all(8)
	_slot_box.border_color = Color(1, 1, 1, 0.16)
	_slot_box.set_border_width_all(2)
	crafter.rune_entered.connect(func(_slot: int) -> void:
		_press_pop = 1.0
		_since_press = 0.0)
	crafter.cast_blocked.connect(func(_spell: Dictionary) -> void: _blocked_time = 0.7)
	crafter.cast_cooling.connect(func(_spell: Dictionary) -> void: _blocked_time = 0.35)
	crafter.code_incomplete.connect(func() -> void: _blocked_time = 0.35)
	crafter.spell_crafted.connect(_on_spell_crafted)


func show_toast(text: String, sub: String, color: Color, seconds := 1.6) -> void:
	_toast = text
	_toast_sub = sub
	_toast_color = color
	_toast_time = seconds
	_toast_length = seconds


func scheme_hint() -> String:
	var cast := _key(&"spell_cast")
	match crafter.scheme:
		SpellCrafter.Scheme.MENU:
			return "%s: mix menu     %s: add element     %s: craft, then cast" % [_key(&"spell_menu"), _rune_keys(), cast]
		SpellCrafter.Scheme.RADIAL:
			return "Hold %s: flick to pick     let go     %s: craft, then cast" % [_key(&"spell_radial"), cast]
		_:
			return "%s: add element     %s: recipes     %s: craft, then cast" % [_rune_keys(), _key(&"spell_menu"), cast]


func loadout_hint() -> String:
	match crafter.loadout:
		SpellCrafter.Loadout.TWO_HANDS:
			return "%s and %s cast each hand; new spells fill left, right, left..." % [_key(&"spell_cast"), _key(&"spell_cast_2")]
		SpellCrafter.Loadout.HOTBAR:
			var slots := PackedStringArray()
			for a in SpellCrafter.HOTBAR_ACTIONS:
				slots.append(_key(a))
			return "%s or the wheel select; passives on the bar are always on" % " ".join(slots)
		_:
			return "one active spell in hand and one passive"


func _process(delta: float) -> void:
	_time += delta
	_toast_time = maxf(_toast_time - delta, 0.0)
	_press_pop = maxf(_press_pop - delta * 7.0, 0.0)
	_blocked_time = maxf(_blocked_time - delta, 0.0)
	_since_press += delta
	queue_redraw()


func _draw() -> void:
	var c := (size * 0.5).round()
	_draw_kit_bar()
	match crafter.scheme:
		SpellCrafter.Scheme.MENU:
			if crafter.menu_open:
				_draw_mix_menu()
		SpellCrafter.Scheme.RADIAL:
			if crafter.menu_open:
				_draw_radial(c)
		_:
			_draw_code_strip(c)
			if crafter.menu_open or (not crafter.code.is_empty() and _since_press < RECIPE_LINGER):
				_draw_recipe_panel()
	if not crafter.look_locked():
		_draw_ready(c)
	_draw_toast(c)


func _on_spell_crafted(spell: Dictionary) -> void:
	var sub := "passive switched on" if SpellBook.is_passive(spell) else "crafted: %s" % SpellBook.tag(spell)
	show_toast(str(spell["name"]).to_upper(), sub, SpellBook.color_of(spell))


# --- Always on -------------------------------------------------------------------

func _draw_kit_bar() -> void:
	var y := size.y - 112.0
	_text(Vector2(26.0, size.y - 148.0), "SPELL KIT", 14, UiTheme.DIM, 3)
	_text(Vector2(112.0, size.y - 148.0), "%s   %s" % [SpellCrafter.SCHEME_NAMES[crafter.scheme].to_upper(),
		SpellCrafter.LOADOUT_NAMES[crafter.loadout].to_upper()], 14, UiTheme.ACCENT, 3)
	for i in crafter.kit.size():
		var p := Vector2(46.0 + i * 56.0, y)
		var e: int = crafter.kit[i]
		draw_circle(p, BADGE_RADIUS + 3.0, Color(0, 0, 0, 0.4))
		draw_circle(p, BADGE_RADIUS, Color(INK, 0.88))
		draw_arc(p, BADGE_RADIUS, 0.0, TAU, 32, SpellBook.ELEMENT_COLORS[e], 2.0, true)
		_draw_element(e, p, BADGE_RADIUS * 0.6)
		var under := p + Vector2(0.0, BADGE_RADIUS + 14.0)
		if crafter.scheme == SpellCrafter.Scheme.RADIAL:
			_draw_arrow(under, i, 6.0, UiTheme.TEXT)
		else:
			_text_center(under.x, under.y + 5.0, _key(SpellCrafter.RUNE_ACTIONS[i]), 15, UiTheme.TEXT, 3)
	match crafter.loadout:
		SpellCrafter.Loadout.TWO_HANDS:
			_draw_hands(y)
		SpellCrafter.Loadout.HOTBAR:
			_draw_hotbar()
		_:
			_draw_slot_line(Vector2(SLOTS_X, y - 24.0), "IN HAND", crafter.hands[0])
			_draw_slot_line(Vector2(SLOTS_X, y + 16.0), "PASSIVE", crafter.passive)
	_text(Vector2(26.0, size.y - 52.0), scheme_hint() + "     F2 / F5: switch", 14, UiTheme.DIM, 3)


## A slot's label and the spell in it, right of the kit badges.
func _draw_slot_line(at: Vector2, label: String, spell: Dictionary, note := "") -> void:
	_text(at, label, 12, UiTheme.DIM, 3)
	if not note.is_empty():
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(at + Vector2(w + 8.0, 0.0), note, 11, UiTheme.ACCENT, 3)
	if spell.is_empty():
		_text(at + Vector2(0.0, 20.0), "none", 16, Color(UiTheme.DIM, 0.6), 4)
	else:
		_text(at + Vector2(0.0, 20.0), str(spell["name"]), 16, SpellBook.color_of(spell), 4)


## Two hands: each hand with its cast key, the one the next spell replaces
## marked, then the passive.
func _draw_hands(y: float) -> void:
	for hand in 2:
		var label := "%s HAND (%s)" % ["LEFT" if hand == 0 else "RIGHT", _key(SpellCrafter.HAND_ACTIONS[hand]).to_upper()]
		var note := "NEXT" if crafter.next_hand == hand else ""
		_draw_slot_line(Vector2(SLOTS_X + hand * 190.0, y - 24.0), label, crafter.hands[hand], note)
	_draw_slot_line(Vector2(SLOTS_X, y + 16.0), "PASSIVE", crafter.passive)


## Hotbar: four boxes centered at the bottom, under the speed readout
## (Hud.HOTBAR_LIFT moves that up), each with its key, the selected one
## raised. Passives show ON; actives darken while cooling down.
func _draw_hotbar() -> void:
	var x0 := roundf((size.x - HOTBAR_WIDTH) * 0.5)
	var y0 := size.y - HOTBAR_BOX - 18.0
	for i in SpellCrafter.HOTBAR_SIZE:
		var r := Rect2(x0 + i * (HOTBAR_BOX + HOTBAR_GAP), y0, HOTBAR_BOX, HOTBAR_BOX)
		var is_selected := i == crafter.selected
		if is_selected:
			r.position.y -= 8.0
		_draw_hotbar_slot(r, i, is_selected)


func _draw_hotbar_slot(r: Rect2, i: int, is_selected: bool) -> void:
	var spell := crafter.bar[i]
	draw_style_box(_panel_box, r)
	var col := UiTheme.ACCENT if is_selected else Color(1, 1, 1, 0.16)
	draw_rect(r, col, false, 3.0 if is_selected else 1.5)
	_text(r.position + Vector2(6.0, 15.0), _key(SpellCrafter.HOTBAR_ACTIONS[i]), 12, UiTheme.DIM, 2)
	if spell.is_empty():
		_text_center(r.get_center().x, r.get_center().y + 6.0, "empty", 12, Color(UiTheme.DIM, 0.5))
		return
	var spell_col := SpellBook.color_of(spell)
	var cooling := crafter.cooldown_fraction(spell)
	if cooling > 0.0:
		var h := (r.size.y - 4.0) * cooling
		draw_rect(Rect2(r.position.x + 2.0, r.end.y - 2.0 - h, r.size.x - 4.0, h), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(r.position.x + 4.0, r.end.y - 8.0, r.size.x - 8.0, 4.0), Color(spell_col, 0.8))
	var words := str(spell["name"]).split(" ")
	for w in words.size():
		var line_y := r.get_center().y + 2.0 + (w - (words.size() - 1) * 0.5) * 15.0
		_text_center(r.get_center().x, line_y, words[w], 13, spell_col.lightened(0.2), 3)
	if SpellBook.is_passive(spell):
		_text(Vector2(r.end.x - 26.0, r.position.y + 15.0), "ON", 11, UiTheme.CYAN, 2)


## By the crosshair: the spell the code being typed would craft and where it
## would go, otherwise the spell ready for left click, with a sweep around
## the ring for its cooldown. With two hands the right hand's spell is named
## underneath.
func _draw_ready(c: Vector2) -> void:
	var typing := not crafter.code.is_empty()
	if not typing and crafter.loadout == SpellCrafter.Loadout.TWO_HANDS:
		_draw_right_hand(c)
	if typing and _draw_unfinished(c):
		return
	var spell := crafter.preview() if typing else crafter.ready_spell(0)
	if spell.is_empty():
		return
	var col := SpellBook.color_of(spell)
	var how := _cast_how(spell, typing)
	var how_col := UiTheme.TEXT
	# Crafting ignores cooldowns and targets, so only show them for a cast.
	var cooling := 0.0 if typing else crafter.cooldown_fraction(spell)
	if cooling > 0.0:
		how = "READY IN %.1f s" % crafter.cooldown_left(spell)
		how_col = UiTheme.DIM
	elif not typing and _no_target(spell):
		how = "NO TARGET IN RANGE"
		how_col = RED
		col = col.lerp(RED, 0.5)
	if _blocked_time > 0.0:
		col = RED
	var shake := Vector2(sin(_time * 70.0), 0.0) * 5.0 * _blocked_time
	var r := 40.0 + _press_pop * 8.0
	draw_arc(c, r, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 5.0, true)
	if cooling > 0.0:
		# The ring refills clockwise from the top as the cooldown runs out.
		var ready_part := 1.0 - cooling
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * ready_part, 48, Color(col, 0.85), 2.4, true)
		draw_arc(c, r, -PI * 0.5 + TAU * ready_part, PI * 1.5, 48, Color(col, 0.18), 2.4, true)
	else:
		draw_arc(c, r, 0.0, TAU, 48, Color(col, 0.65 + 0.25 * sin(_time * 6.0)), 2.4, true)
	# The spell in hand is shown smaller than a code being typed.
	var size_name := 18 if typing else 15
	_text_center(c.x + shake.x, c.y + 68.0, str(spell["name"]).to_upper(), size_name, col, 5)
	_text_center(c.x + shake.x, c.y + 86.0, how, 12, how_col, 3)


## A code typed so far that casts nothing yet: how many presses are left, or
## that it makes nothing. False if it makes a spell.
func _draw_unfinished(c: Vector2) -> bool:
	var left := SpellBook.CODE_LENGTH - crafter.code.size()
	if left > 0:
		var col := RED if _blocked_time > 0.0 else UiTheme.TEXT
		var shake := sin(_time * 70.0) * 5.0 * _blocked_time
		_text_center(c.x + shake, c.y + 68.0, "%d MORE" % left, 18, col, 5)
		_text_center(c.x + shake, c.y + 86.0, "ELEMENT" if left == 1 else "ELEMENTS", 12, UiTheme.DIM, 3)
		return true
	if not crafter.preview().is_empty():
		return false
	draw_arc(c, 40.0, 0.0, TAU, 48, Color(RED, 0.6), 2.4, true)
	_text_center(c.x, c.y + 68.0, "NOTHING", 18, RED, 5)
	_text_center(c.x, c.y + 86.0, "MAKES NO SPELL", 12, UiTheme.TEXT, 3)
	return true


func _no_target(spell: Dictionary) -> bool:
	var cast := crafter.resolve(spell)
	return not cast.is_empty() and SpellBook.is_aimed(cast) and not _pending(cast) 		and crafter.can_cast.is_valid() and not crafter.can_cast.call(cast)


## A two-click spell waiting for its second click.
func _pending(cast: Dictionary) -> bool:
	return not cast.is_empty() and crafter.is_pending.is_valid() and crafter.is_pending.call(cast["id"])


## The words under the ring: which key casts, or which crafts and where the
## crafted spell goes.
func _cast_how(spell: Dictionary, typing: bool) -> String:
	var key := _key(&"spell_cast").to_upper()
	if not typing:
		return _cast_note(spell, key)
	var two_hands := crafter.loadout == SpellCrafter.Loadout.TWO_HANDS
	if two_hands:
		key = "%s / %s" % [key, _key(&"spell_cast_2").to_upper()]
	if SpellBook.is_passive(spell):
		return "%s: SWITCH ON" % key
	if two_hands:
		return _two_hands_how(spell, key)
	return "%s: CRAFT" % key


## Under a spell ready to cast: its key, what Carbon Copy would cast, or that
## a two-click spell is waiting for its second click.
func _cast_note(spell: Dictionary, key: String) -> String:
	var cast := crafter.resolve(spell)
	if cast.is_empty():
		return "NOTHING CAST YET TO COPY"
	if _pending(cast):
		return "%s AGAIN: FINISH %s" % [key, str(cast["name"]).to_upper()]
	if cast != spell:
		return "%s: %s" % [key, str(cast["name"]).to_upper()]
	return key


## Two hands, while typing: where each click would put the spell.
func _two_hands_how(spell: Dictionary, keys: String) -> String:
	var held := crafter.hand_holding(spell)
	if held < 0:
		return "%s: INTO %s HAND" % [keys, "LEFT" if crafter.next_hand == 0 else "RIGHT"]
	var here := _key(SpellCrafter.HAND_ACTIONS[held]).to_upper()
	var other := _key(SpellCrafter.HAND_ACTIONS[1 - held]).to_upper()
	return "%s: KEEP   %s: SWAP HANDS" % [here, other]


func _draw_right_hand(c: Vector2) -> void:
	var spell := crafter.ready_spell(1)
	if spell.is_empty():
		return
	var col := SpellBook.color_of(spell)
	var line := str(spell["name"]).to_upper()
	var left := crafter.cooldown_left(spell)
	if left > 0.0:
		line += "  %.1f s" % left
		col = Color(col, 0.5)
	_text_center(c.x, c.y + 108.0, "%s: %s" % [_key(&"spell_cast_2").to_upper(), line], 12, col, 3)


func _draw_toast(c: Vector2) -> void:
	if _toast_time <= 0.0:
		return
	var a := clampf(_toast_time / minf(_toast_length, 0.5), 0.0, 1.0)
	var y := size.y * 0.36
	var grow := 1.0 - clampf((_toast_length - _toast_time) / 0.12, 0.0, 1.0)
	_text_center(c.x, y, _toast, int(40.0 + grow * 10.0), Color(_toast_color, a), 10)
	_text_center(c.x, y + 30.0, _toast_sub, 16, Color(UiTheme.TEXT, a * 0.9), 5)


# --- Menu first: the mix menu ------------------------------------------------------

func _draw_mix_menu() -> void:
	var spells := SpellBook.spells_for_kit(crafter.kit)
	# A kit makes 20 spells: rows shrink to fit short screens.
	var row_h := clampf((size.y * 0.76 - 170.0) / spells.size(), 17.0, 28.0)
	var rect := Rect2(26.0, size.y * 0.2, 420.0, 170.0 + spells.size() * row_h)
	draw_style_box(_panel_box, rect)
	var x := rect.position.x + 20.0
	var y := rect.position.y + 34.0
	_text(Vector2(x, y), "SPELL MIX", 20, UiTheme.ACCENT)
	_text(Vector2(x + 128.0, y), "%s closes" % _key(&"spell_menu"), 13, UiTheme.DIM)
	var slots_y := y + 18.0
	var failed := crafter.fizzle_time > 0.0 and crafter.code.is_empty()
	var shown := crafter.fizzle_code if failed else crafter.code
	var next := -1 if failed else mini(crafter.code.size(), SpellBook.CODE_LENGTH - 1)
	for i in SpellBook.CODE_LENGTH:
		var r := Rect2(x + i * 60.0, slots_y, 50.0, 50.0)
		draw_style_box(_slot_box, r.grow(2.0 + _press_pop * 2.0) if i == next and crafter.code.size() < SpellBook.CODE_LENGTH else r)
		if i < shown.size():
			var slot: int = shown[i]
			if failed:
				_draw_element(crafter.kit[slot], r.get_center() + Vector2(0.0, -4.0), 14.0, crafter.fizzle_time, RED)
			else:
				_draw_element(crafter.kit[slot], r.get_center() + Vector2(0.0, -4.0), 14.0)
			_text_center(r.get_center().x, r.end.y - 5.0, _key(SpellCrafter.RUNE_ACTIONS[slot]), 12, Color(UiTheme.TEXT, 0.8))
	_draw_mix_status(Vector2(x + 196.0, slots_y), failed)
	var list_y := slots_y + 92.0
	_text(Vector2(x, list_y), "YOUR SPELLS", 13, UiTheme.CYAN)
	_draw_recipe_rows(spells, Vector2(x, list_y + 10.0), rect.size.x - 40.0, row_h, 1.0)


## Beside the mix menu's code slots: what the code makes, how many presses
## are left, or why it fizzled.
func _draw_mix_status(at: Vector2, failed: bool) -> void:
	var spell := crafter.preview()
	var left := SpellBook.CODE_LENGTH - crafter.code.size()
	if failed:
		_text(at + Vector2(0.0, 20.0), "FIZZLE", 20, Color(RED, crafter.fizzle_time), 5)
		_text(at + Vector2(0.0, 42.0), "makes no spell", 13, Color(UiTheme.DIM, crafter.fizzle_time))
	elif not spell.is_empty():
		_text(at + Vector2(0.0, 20.0), str(spell["name"]), 20, SpellBook.color_of(spell), 5)
		_text(at + Vector2(0.0, 42.0), "%s   %s: craft" % [SpellBook.tag(spell), _key(&"spell_cast").to_lower()], 13, UiTheme.TEXT)
	elif crafter.code.is_empty():
		_text(at + Vector2(0.0, 30.0), "press 3 element keys", 14, UiTheme.DIM)
	elif left > 0:
		_text(at + Vector2(0.0, 30.0), "%d more" % left, 18, UiTheme.TEXT, 4)
	else:
		_text(at + Vector2(0.0, 20.0), "NOTHING", 20, RED, 5)
		_text(at + Vector2(0.0, 42.0), "makes no spell", 13, UiTheme.DIM)


# --- B. Radial: a wheel per pick, opening further out ---------------------------

func _draw_radial(c: Vector2) -> void:
	var depth := crafter.code.size()
	var center := c + crafter.radial_center
	_draw_radial_crumbs(c, center)
	var outer := WHEEL_RADIUS + 14.0
	draw_circle(center, outer, Color(0.04, 0.02, 0.1, 0.8))
	draw_arc(center, outer, 0.0, TAU, 64, Color(1, 1, 1, 0.14), 2.0, true)
	for k in 4:
		var d := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
		draw_line(center + d * 36.0, center + d * (outer - 6.0), Color(1, 1, 1, 0.1), 2.0, true)
	var hover := -1
	if crafter.radial_cursor.length() > SpellCrafter.RADIAL_PICK_DEGREES * 0.2:
		hover = SpellCrafter.direction_slot(crafter.radial_cursor)
	for slot in 4:
		_draw_radial_slot(center, outer, slot, hover)
	draw_circle(center, 30.0 + _press_pop * 4.0, Color(INK, 0.95))
	draw_arc(center, 30.0 + _press_pop * 4.0, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 2.0, true)
	# The picks so far, in the middle: a wheel opened back toward an earlier
	# one can cover that one's breadcrumb.
	for i in depth:
		var picked: int = crafter.kit[crafter.code[i]]
		_draw_element(picked, center + Vector2((i - (depth - 1) * 0.5) * 20.0, 0.0), 8.0)
	var cursor := crafter.radial_cursor.limit_length(SpellCrafter.RADIAL_PICK_DEGREES) / SpellCrafter.RADIAL_PICK_DEGREES
	if cursor.length() > 0.08: # at rest it would sit on the picks in the middle
		draw_circle(center + cursor * WHEEL_RADIUS * 0.4, 5.0, UiTheme.ACCENT)
	_text_center(center.x, center.y - outer - 12.0, "WHEEL %d OF 3" % (depth + 1), 13, UiTheme.ACCENT, 3)
	# What letting go and clicking would cast, under the wheel.
	var now := crafter.preview()
	var line := "let go of %s to cancel" % _key(&"spell_radial")
	var line_col := UiTheme.DIM
	if depth > 0 and now.is_empty():
		line = "%d more to pick" % (SpellBook.CODE_LENGTH - depth)
	if not now.is_empty():
		line = "let go, then %s: craft %s" % [_key(&"spell_cast").to_lower(), str(now["name"])]
		line_col = SpellBook.color_of(now).lightened(0.3)
	_text_center(center.x, center.y + outer + 22.0, line, 14, line_col, 3)


## Earlier wheels shrink to a disc showing what was picked there.
func _draw_radial_crumbs(c: Vector2, center: Vector2) -> void:
	var crumbs: Array[Vector2] = []
	for offset in crafter.radial_trail:
		crumbs.append(c + offset)
	for i in crumbs.size():
		var to := crumbs[i + 1] if i + 1 < crumbs.size() else center
		draw_line(crumbs[i], to, Color(1, 1, 1, 0.3), 3.0, true)
	for i in crumbs.size():
		var e: int = crafter.kit[crafter.code[i]]
		draw_circle(crumbs[i], 25.0, Color(INK, 0.92))
		draw_arc(crumbs[i], 25.0, 0.0, TAU, 32, SpellBook.ELEMENT_COLORS[e], 2.5, true)
		_draw_element(e, crumbs[i], 14.0)


## One of the open wheel's four picks, labelled with the spell it leads to,
## or with its element while it could still lead to more than one.
func _draw_radial_slot(center: Vector2, outer: float, slot: int, hover: int) -> void:
	var p := center + DIRS[slot] * WHEEL_RADIUS * 0.64
	if slot >= crafter.kit.size():
		draw_arc(p, 20.0, 0.0, TAU, 24, Color(1, 1, 1, 0.12), 2.0, true)
		return
	var e: int = crafter.kit[slot]
	var col: Color = SpellBook.ELEMENT_COLORS[e]
	var options := crafter.spells_if_added(slot)
	var blocked := options.is_empty()
	var hovered := hover == slot and not blocked
	var a := 0.3 if blocked else 1.0
	if hovered:
		_draw_sector(center, 36.0, outer - 4.0, DIRS[slot].angle(), Color(col, 0.22))
	var r := 22.0 * (1.18 if hovered else 1.0)
	draw_circle(p, r, Color(INK, 0.92 * a))
	draw_arc(p, r, 0.0, TAU, 32, Color(col, a), 2.0, true)
	_draw_element(e, p, r * 0.6, a)
	# Labels go under the icon, except at the top, where under would run into
	# the middle of the wheel.
	var label_y := p.y + r + 17.0 if slot != 0 else p.y - r - 9.0
	if blocked:
		_text_center(p.x, label_y, "nothing", 13, Color(UiTheme.DIM, 0.6), 3)
	elif options.size() == 1:
		_text_center(p.x, label_y, str(options[0]["name"]), 15, SpellBook.color_of(options[0]).lightened(0.2), 4)
	else:
		_text_center(p.x, label_y, SpellBook.ELEMENT_NAMES[e], 13, Color(col, 0.8), 3)


func _draw_sector(c: Vector2, r_in: float, r_out: float, mid: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 12
	for i in steps + 1:
		pts.append(c + Vector2.from_angle(mid - PI * 0.25 + PI * 0.5 * i / steps) * r_out)
	for i in steps + 1:
		pts.append(c + Vector2.from_angle(mid + PI * 0.25 - PI * 0.5 * i / steps) * r_in)
	draw_colored_polygon(pts, col)


# --- Keys always live: code strip by the crosshair ------------------------------

func _draw_code_strip(c: Vector2) -> void:
	var failed := crafter.fizzle_time > 0.0 and crafter.code.is_empty()
	var shown := crafter.fizzle_code if failed else crafter.code
	if shown.is_empty():
		return
	var y := c.y - 74.0
	for i in SpellBook.CODE_LENGTH:
		var r := Rect2(c.x - 50.0 + i * 34.0, y, 30.0, 30.0)
		draw_style_box(_slot_box, r)
		if i < shown.size():
			var slot: int = shown[i]
			if failed:
				_draw_element(crafter.kit[slot], r.get_center(), 9.0, crafter.fizzle_time, RED)
			else:
				_draw_element(crafter.kit[slot], r.get_center(), 9.0)
	if failed:
		_text_center(c.x, y - 8.0, "FIZZLE", 14, Color(RED, crafter.fizzle_time), 3)


func _draw_recipe_panel() -> void:
	var spells := SpellBook.spells_for_kit(crafter.kit)
	var row_h := clampf((size.y * 0.72 - 56.0) / spells.size(), 16.0, 24.0)
	var rect := Rect2(26.0, size.y * 0.2, 360.0, 56.0 + spells.size() * row_h)
	draw_style_box(_panel_box, rect)
	_text(rect.position + Vector2(18.0, 28.0), "YOUR SPELLS", 14, UiTheme.CYAN)
	_text(rect.position + Vector2(140.0, 28.0), "%s crafts" % _key(&"spell_cast").to_lower(), 12, UiTheme.DIM)
	_draw_recipe_rows(spells, rect.position + Vector2(18.0, 38.0), rect.size.x - 36.0, row_h, 0.95)


## One row per spell: the three keys that make it (a colored badge per
## press: a pure spell's key three times, a pair's first key twice), its name
## and its type. Rows the code typed so far can no longer reach are dimmed.
func _draw_recipe_rows(spells: Array[Dictionary], origin: Vector2, width: float, row_h: float, alpha: float) -> void:
	var partial := crafter.elements_of(crafter.code)
	var now := crafter.preview()
	for i in spells.size():
		var spell := spells[i]
		var mid := origin.y + i * row_h + row_h * 0.5
		var reachable := partial.is_empty() or SpellBook.can_finish(partial, spell)
		var a := alpha * (1.0 if reachable else 0.25)
		var is_now: bool = not now.is_empty() and now["id"] == spell["id"]
		if is_now:
			draw_rect(Rect2(origin.x - 8.0, mid - row_h * 0.5 + 1.0, width + 16.0, row_h - 2.0), Color(SpellBook.color_of(spell), 0.2))
		var slots := SpellBook.recipe_slots(spell, crafter.kit)
		var r := minf(row_h * 0.34, 9.0)
		for k in slots.size():
			_draw_key(slots[k], Vector2(origin.x + r + k * (r * 2.0 + 3.0), mid), r, a)
		var name_x := origin.x + r * 6.0 + 18.0
		var name_col := SpellBook.color_of(spell).lightened(0.25)
		_text(Vector2(name_x, mid + 6.0), str(spell["name"]), 16, Color(name_col, a))
		_text(Vector2(origin.x, mid + 5.0), SpellBook.tag(spell), 12, Color(UiTheme.DIM, a), 0, HORIZONTAL_ALIGNMENT_RIGHT, width)


# --- Drawing helpers -------------------------------------------------------------

## A key badge: the element's color, with the key or radial arrow that
## types it.
func _draw_key(slot: int, at: Vector2, r: float, alpha: float) -> void:
	draw_circle(at, r, Color(SpellBook.ELEMENT_COLORS[crafter.kit[slot]], alpha))
	if crafter.scheme == SpellCrafter.Scheme.RADIAL:
		_draw_arrow(at, slot, r * 0.6, Color(INK, alpha))
	else:
		var label := _key(SpellCrafter.RUNE_ACTIONS[slot])
		var font_size := int(r * 1.45) if label.length() <= 1 else int(r * 0.9)
		_text_center(at.x, at.y + r * 0.5, label, font_size, Color(INK, alpha))


## The first key bound to an action, for labels.
func _key(action: StringName) -> String:
	return GameSettings.key_label(action).get_slice(" / ", 0)


func _rune_keys() -> String:
	var keys := PackedStringArray()
	for a in SpellCrafter.RUNE_ACTIONS:
		keys.append(_key(a))
	return " ".join(keys)


func _draw_arrow(at: Vector2, slot: int, s: float, col: Color) -> void:
	var d := DIRS[slot]
	var side := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([at + d * s, at - d * s * 0.6 + side * s * 0.85, at - d * s * 0.6 - side * s * 0.85]), col)


## Element symbols: Fire and Water are triangles pointing up and down, Air and
## Ground are the same triangles with a bar, Light is a sun, Dark a crescent.
## `tint`, when opaque, replaces the element's color (used for fizzles).
func _draw_element(e: int, at: Vector2, r: float, alpha := 1.0, tint := Color(0, 0, 0, 0)) -> void:
	var col: Color = SpellBook.ELEMENT_COLORS[e] if tint.a <= 0.0 else tint
	col.a = alpha
	var fill := Color(col, alpha * 0.28)
	var w := maxf(r * 0.17, 1.6)
	var up := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.87, r * 0.5), at + Vector2(-r * 0.87, r * 0.5)])
	var down := PackedVector2Array([at + Vector2(0, r), at + Vector2(-r * 0.87, -r * 0.5), at + Vector2(r * 0.87, -r * 0.5)])
	match e:
		SpellBook.Element.FIRE, SpellBook.Element.AIR:
			draw_colored_polygon(up, fill)
			draw_polyline(_closed(up), col, w, true)
			if e == SpellBook.Element.AIR:
				draw_line(at + Vector2(-r * 0.78, 0.0), at + Vector2(r * 0.78, 0.0), col, w, true)
		SpellBook.Element.WATER, SpellBook.Element.GROUND:
			draw_colored_polygon(down, fill)
			draw_polyline(_closed(down), col, w, true)
			if e == SpellBook.Element.GROUND:
				draw_line(at + Vector2(-r * 0.78, 0.0), at + Vector2(r * 0.78, 0.0), col, w, true)
		SpellBook.Element.LIGHT:
			draw_circle(at, r * 0.45, fill)
			draw_arc(at, r * 0.45, 0.0, TAU, 20, col, w, true)
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				draw_line(at + d * r * 0.66, at + d * r * 0.98, col, w * 0.9, true)
		_:
			var pts := PackedVector2Array()
			var big := r * 0.9
			for i in 17:
				pts.append(at + Vector2.from_angle(deg_to_rad(lerpf(40.0, 320.0, i / 16.0))) * big)
			# Inner arc: a circle through both tips, bulging the same way.
			var inner_c := at + Vector2(big * 0.35, 0.0)
			var inner_r := big * 0.766
			var tip := deg_to_rad(57.1)
			# Skip the arc's ends: they are the tips already added above, and a
			# repeated point can make the fill fail.
			for i in range(1, 16):
				pts.append(inner_c + Vector2.from_angle(lerpf(TAU - tip, tip, i / 16.0)) * inner_r)
			draw_colored_polygon(pts, fill)
			draw_polyline(_closed(pts), col, w, true)


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


func _text(pos: Vector2, text: String, font_size: int, color: Color, outline := 0,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if outline > 0:
		draw_string_outline(_font, pos, text, align, width, font_size, outline, Color(UiTheme.OUTLINE, color.a))
	draw_string(_font, pos, text, align, width, font_size, color)


func _text_center(cx: float, baseline: float, text: String, font_size: int, color: Color, outline := 0) -> void:
	_text(Vector2(cx - 300.0, baseline), text, font_size, color, outline, HORIZONTAL_ALIGNMENT_CENTER, 600.0)
