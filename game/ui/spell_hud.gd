class_name SpellHud
extends Control
## Spell crafting overlay, drawn in code like the HUD. Always shows the kit
## bar and passive slot (bottom left) and, by the crosshair, what a left click
## would cast right now (for aimed spells, whether anything is in range). On
## top of that, the live prototype's view: the mix menu (number code), the
## radial's wheels, or the code strip and recipe list (arrow keys).

const BADGE_RADIUS := 20.0
## The open radial wheel's radius; earlier wheels shrink to breadcrumbs.
const WHEEL_RADIUS := 92.0
## Screen directions for slots 1 to 4: up, right, down, left.
const DIRS: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const INK := Color(0.07, 0.05, 0.13)
const RED := Color(1.0, 0.4, 0.38)
## Arrow keys: the recipe list stays up this long after a press.
const RECIPE_LINGER := 2.5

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
	crafter.spell_created.connect(_on_spell_created)


func show_toast(text: String, sub: String, color: Color, seconds := 1.6) -> void:
	_toast = text
	_toast_sub = sub
	_toast_color = color
	_toast_time = seconds
	_toast_length = seconds


func scheme_hint() -> String:
	match crafter.scheme:
		SpellCrafter.Scheme.NUMBER_MENU:
			return "Right click: mix menu     1 2 3 4: add element     Left click: cast"
		SpellCrafter.Scheme.RADIAL:
			return "Hold Tab: flick to pick     let go     Left click: cast"
		_:
			return "Arrow keys: add element     Left click: cast"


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
		SpellCrafter.Scheme.NUMBER_MENU:
			if crafter.menu_open:
				_draw_mix_menu()
		SpellCrafter.Scheme.RADIAL:
			if crafter.menu_open:
				_draw_radial(c)
		_:
			_draw_code_strip(c)
			if not crafter.code.is_empty() and _since_press < RECIPE_LINGER:
				_draw_recipe_panel()
	if not crafter.look_locked():
		_draw_ready(c)
	_draw_toast(c)


func _on_spell_created(spell: Dictionary) -> void:
	var sub := "passive switched on" if SpellBook.is_passive(spell) else SpellBook.tag(spell)
	if not SpellBook.is_built(spell):
		sub += "   (stand-in effect)"
	show_toast(str(spell["name"]).to_upper(), sub, SpellBook.color_of(spell))


# --- Always on -------------------------------------------------------------------

func _draw_kit_bar() -> void:
	var y := size.y - 112.0
	_text(Vector2(26.0, size.y - 148.0), "SPELL KIT", 14, UiTheme.DIM, 3)
	_text(Vector2(112.0, size.y - 148.0), "%s   F2 to switch" % SpellCrafter.SCHEME_NAMES[crafter.scheme].to_upper(), 14, UiTheme.ACCENT, 3)
	for i in crafter.kit.size():
		var p := Vector2(46.0 + i * 56.0, y)
		var e: int = crafter.kit[i]
		draw_circle(p, BADGE_RADIUS + 3.0, Color(0, 0, 0, 0.4))
		draw_circle(p, BADGE_RADIUS, Color(INK, 0.88))
		draw_arc(p, BADGE_RADIUS, 0.0, TAU, 32, SpellBook.ELEMENT_COLORS[e], 2.0, true)
		_draw_element(e, p, BADGE_RADIUS * 0.6)
		var under := p + Vector2(0.0, BADGE_RADIUS + 14.0)
		if crafter.scheme == SpellCrafter.Scheme.NUMBER_MENU:
			_text_center(under.x, under.y + 5.0, str(i + 1), 15, UiTheme.TEXT, 3)
		else:
			_draw_arrow(under, i, 6.0, UiTheme.TEXT)
	# Right of the badges and clear of the header line above them.
	var px := 330.0
	_text(Vector2(px, y - 34.0), "IN HAND", 12, UiTheme.DIM, 3)
	if crafter.in_hand.is_empty():
		_text(Vector2(px, y - 14.0), "none", 16, Color(UiTheme.DIM, 0.6), 4)
	else:
		_text(Vector2(px, y - 14.0), str(crafter.in_hand["name"]), 16, SpellBook.color_of(crafter.in_hand), 4)
	y += 18.0
	_text(Vector2(px, y - 8.0), "PASSIVE", 12, UiTheme.DIM, 3)
	if crafter.passive.is_empty():
		_text(Vector2(px, y + 12.0), "none", 16, Color(UiTheme.DIM, 0.6), 4)
	else:
		_text(Vector2(px, y + 12.0), str(crafter.passive["name"]), 16, SpellBook.color_of(crafter.passive), 4)
	_text(Vector2(26.0, size.y - 52.0), scheme_hint(), 14, UiTheme.DIM, 3)


## What a left click would cast right now, by the crosshair: the code being
## typed if there is one, otherwise the spell in hand. A sweep around the ring
## shows the cooldown.
func _draw_ready(c: Vector2) -> void:
	var typing := not crafter.code.is_empty()
	var spell := crafter.preview() if typing else crafter.in_hand
	if typing and spell.is_empty():
		draw_arc(c, 40.0, 0.0, TAU, 48, Color(RED, 0.6), 2.4, true)
		_text_center(c.x, c.y + 68.0, "NOTHING", 18, RED, 5)
		_text_center(c.x, c.y + 86.0, "THREE DIFFERENT ELEMENTS", 12, UiTheme.TEXT, 3)
		return
	if spell.is_empty():
		return
	var col := SpellBook.color_of(spell)
	var how := "LEFT CLICK: SWITCH ON" if SpellBook.is_passive(spell) else "LEFT CLICK"
	var how_col := UiTheme.TEXT
	var cooling := crafter.cooldown_fraction(spell)
	if cooling > 0.0:
		how = "READY IN %.1f s" % crafter.cooldown_left(spell)
		how_col = UiTheme.DIM
	elif SpellBook.is_aimed(spell) and crafter.can_cast.is_valid() and not crafter.can_cast.call(spell):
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


func _draw_toast(c: Vector2) -> void:
	if _toast_time <= 0.0:
		return
	var a := clampf(_toast_time / minf(_toast_length, 0.5), 0.0, 1.0)
	var y := size.y * 0.36
	var grow := 1.0 - clampf((_toast_length - _toast_time) / 0.12, 0.0, 1.0)
	_text_center(c.x, y, _toast, int(40.0 + grow * 10.0), Color(_toast_color, a), 10)
	_text_center(c.x, y + 30.0, _toast_sub, 16, Color(UiTheme.TEXT, a * 0.9), 5)


# --- A. Number code: the mix menu ------------------------------------------------

func _draw_mix_menu() -> void:
	var spells := SpellBook.spells_for_kit(crafter.kit)
	var row_h := 28.0
	var rect := Rect2(26.0, size.y * 0.22, 420.0, 170.0 + spells.size() * row_h)
	draw_style_box(_panel_box, rect)
	var x := rect.position.x + 20.0
	var y := rect.position.y + 34.0
	_text(Vector2(x, y), "SPELL MIX", 20, UiTheme.ACCENT)
	_text(Vector2(x + 128.0, y), "right click closes", 13, UiTheme.DIM)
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
			_text_center(r.get_center().x, r.end.y - 5.0, str(slot + 1), 12, Color(UiTheme.TEXT, 0.8))
	var rx := x + 196.0
	var spell := crafter.preview()
	if failed:
		_text(Vector2(rx, slots_y + 20.0), "FIZZLE", 20, Color(RED, crafter.fizzle_time), 5)
		_text(Vector2(rx, slots_y + 42.0), "three different elements", 13, Color(UiTheme.DIM, crafter.fizzle_time))
	elif not spell.is_empty():
		_text(Vector2(rx, slots_y + 20.0), str(spell["name"]), 20, SpellBook.color_of(spell), 5)
		_text(Vector2(rx, slots_y + 42.0), "%s   LEFT CLICK" % SpellBook.tag(spell), 13, UiTheme.TEXT)
	elif not crafter.code.is_empty():
		_text(Vector2(rx, slots_y + 20.0), "NOTHING", 20, RED, 5)
		_text(Vector2(rx, slots_y + 42.0), "three different elements", 13, UiTheme.DIM)
	else:
		_text(Vector2(rx, slots_y + 30.0), "type 1 to 3 digits", 14, UiTheme.DIM)
	var list_y := slots_y + 92.0
	_text(Vector2(x, list_y), "YOUR SPELLS", 13, UiTheme.CYAN)
	_text(Vector2(x + 128.0, list_y), "LIVE = built, the rest are stand-ins", 12, UiTheme.DIM)
	_draw_recipe_rows(spells, Vector2(x, list_y + 10.0), rect.size.x - 40.0, row_h, 1.0)


# --- B. Radial: a wheel per pick, opening further out ---------------------------

func _draw_radial(c: Vector2) -> void:
	var depth := crafter.code.size()
	var center := c + crafter.radial_center
	# Earlier wheels shrink to a disc showing what was picked there.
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
		var p := center + DIRS[slot] * WHEEL_RADIUS * 0.64
		if slot >= crafter.kit.size():
			draw_arc(p, 20.0, 0.0, TAU, 24, Color(1, 1, 1, 0.12), 2.0, true)
			continue
		var e: int = crafter.kit[slot]
		var col: Color = SpellBook.ELEMENT_COLORS[e]
		var result := crafter.spell_if_added(slot)
		var blocked := result.is_empty()
		var hovered := hover == slot and not blocked
		var a := 0.3 if blocked else 1.0
		if hovered:
			_draw_sector(center, 36.0, outer - 4.0, DIRS[slot].angle(), Color(col, 0.22))
		var r := 22.0 * (1.18 if hovered else 1.0)
		draw_circle(p, r, Color(INK, 0.92 * a))
		draw_arc(p, r, 0.0, TAU, 32, Color(col, a), 2.0, true)
		_draw_element(e, p, r * 0.6, a)
		# Labels go under the icon, except at the top, where under would run
		# into the middle of the wheel.
		var label_y := p.y + r + 17.0 if slot != 0 else p.y - r - 9.0
		if blocked:
			_text_center(p.x, label_y, "nothing", 13, Color(UiTheme.DIM, 0.6), 3)
		else:
			_text_center(p.x, label_y, str(result["name"]), 15, SpellBook.color_of(result).lightened(0.2), 4)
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
	var line := "let go of Tab to cancel"
	var line_col := UiTheme.DIM
	if not now.is_empty():
		line = "let go, then left click: %s" % str(now["name"])
		line_col = SpellBook.color_of(now).lightened(0.3)
	_text_center(center.x, center.y + outer + 22.0, line, 14, line_col, 3)


func _draw_sector(c: Vector2, r_in: float, r_out: float, mid: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 12
	for i in steps + 1:
		pts.append(c + Vector2.from_angle(mid - PI * 0.25 + PI * 0.5 * i / steps) * r_out)
	for i in steps + 1:
		pts.append(c + Vector2.from_angle(mid + PI * 0.25 - PI * 0.5 * i / steps) * r_in)
	draw_colored_polygon(pts, col)


# --- C. Arrow keys: code strip by the crosshair --------------------------------------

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
	var row_h := 24.0
	var rect := Rect2(26.0, size.y * 0.24, 360.0, 56.0 + spells.size() * row_h)
	draw_style_box(_panel_box, rect)
	_text(rect.position + Vector2(18.0, 28.0), "YOUR SPELLS", 14, UiTheme.CYAN)
	_text(rect.position + Vector2(140.0, 28.0), "left click casts", 12, UiTheme.DIM)
	_draw_recipe_rows(spells, rect.position + Vector2(18.0, 38.0), rect.size.x - 36.0, row_h, 0.95)


## One row per spell: the keys that make it (a colored badge per element, so
## one for a pure spell, two for a pair), its name and its type. Rows the code
## typed so far can no longer reach are dimmed.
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
		var slots := SpellBook.slots_of(spell, crafter.kit)
		var r := minf(row_h * 0.34, 9.0)
		_draw_key(slots[0], Vector2(origin.x + r, mid), r, a)
		if slots.size() > 1:
			_text_center(origin.x + r * 3.0 + 1.5, mid + 5.0, "+", 14, Color(UiTheme.TEXT, a))
			_draw_key(slots[1], Vector2(origin.x + r * 5.0 + 3.0, mid), r, a)
		var name_x := origin.x + r * 6.0 + 18.0
		var name_col := SpellBook.color_of(spell).lightened(0.25)
		_text(Vector2(name_x, mid + 6.0), str(spell["name"]), 16, Color(name_col, a))
		if SpellBook.is_built(spell):
			var w := _font.get_string_size(str(spell["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_text(Vector2(name_x + w + 8.0, mid + 5.0), "LIVE", 11, Color(UiTheme.ACCENT, a), 3)
		_text(Vector2(origin.x, mid + 5.0), SpellBook.tag(spell), 12, Color(UiTheme.DIM, a), 0, HORIZONTAL_ALIGNMENT_RIGHT, width)


# --- Drawing helpers -------------------------------------------------------------

## A key badge: the element's color, with the digit or arrow that types it.
func _draw_key(slot: int, at: Vector2, r: float, alpha: float) -> void:
	draw_circle(at, r, Color(SpellBook.ELEMENT_COLORS[crafter.kit[slot]], alpha))
	if crafter.scheme == SpellCrafter.Scheme.NUMBER_MENU:
		_text_center(at.x, at.y + r * 0.5, str(slot + 1), int(r * 1.45), Color(INK, alpha))
	else:
		_draw_arrow(at, slot, r * 0.6, Color(INK, alpha))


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
