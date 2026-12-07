class_name SpellBook
## The six elements and every crafted spell. docs/SPELLS.md is the readable
## version of this table; keep the two in step.
##
## A code is three presses, each naming one element, confirmed with a click.
## Which elements are in it decides the spell; order does not. The same
## element three times makes its pure spell, two different elements (either
## one twice) make their pair spell, and three different elements make
## nothing yet.
##
## "aimed" spells need something in range under the crosshair: a surface to
## latch onto, land on or spread across.

enum Element { FIRE, WATER, GROUND, AIR, LIGHT, DARK }
enum Kind { ACTIVE, PASSIVE }
enum Role { ATTACK, MOVEMENT }

const CODE_LENGTH := 3
const KIT_SIZE := 4
const ELEMENT_COUNT := 6

const ELEMENT_NAMES: PackedStringArray = ["Fire", "Water", "Ground", "Air", "Light", "Dark"]
const ELEMENT_COLORS: Array[Color] = [
	Color(1.0, 0.45, 0.2),
	Color(0.3, 0.62, 1.0),
	Color(0.8, 0.62, 0.38),
	Color(0.7, 1.0, 0.86),
	Color(1.0, 0.9, 0.45),
	Color(0.7, 0.45, 1.0),
]

## "elements" lists each element once, lowest enum value first.
const SPELLS: Array[Dictionary] = [
	# Pure spells: one element.
	{"id": &"fireball", "name": "Fireball", "elements": [Element.FIRE],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Bolt that explodes where it hits"},
	{"id": &"tidal_wave", "name": "Tidal Wave", "elements": [Element.WATER],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Wave that shoves enemies back"},
	{"id": &"quake", "name": "Quake", "elements": [Element.GROUND],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Shockwave around you"},
	{"id": &"updraft", "name": "Updraft", "elements": [Element.AIR],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Wind throws you 9 m up"},
	{"id": &"sunlance", "name": "Sunlance", "elements": [Element.LIGHT],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Beam that pierces a line"},
	{"id": &"black_hole", "name": "Black Hole", "elements": [Element.DARK],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Orb that pulls enemies in"},
	# Pair spells: any code that uses both elements.
	{"id": &"steam_jet", "name": "Steam Jet", "elements": [Element.FIRE, Element.WATER],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Jet-pack burst where you look"},
	{"id": &"meteor_dive", "name": "Meteor Dive", "elements": [Element.FIRE, Element.GROUND],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Dive at a spot and explode", "aimed": true},
	{"id": &"blast_jump", "name": "Blast Jump", "elements": [Element.FIRE, Element.AIR],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Explosion throws you forward"},
	{"id": &"radiant_aura", "name": "Radiant Aura", "elements": [Element.FIRE, Element.LIGHT],
		"kind": Kind.PASSIVE, "role": Role.ATTACK, "summary": "Burn enemies near you"},
	{"id": &"kindled_souls", "name": "Kindled Souls", "elements": [Element.FIRE, Element.DARK],
		"kind": Kind.PASSIVE, "role": Role.ATTACK, "summary": "Kills explode"},
	{"id": &"quagmire", "name": "Quagmire", "elements": [Element.WATER, Element.GROUND],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Mud that slows enemies", "aimed": true},
	{"id": &"slipstream", "name": "Slipstream", "elements": [Element.WATER, Element.AIR],
		"kind": Kind.PASSIVE, "role": Role.MOVEMENT, "summary": "Slides keep their speed"},
	{"id": &"mirage", "name": "Mirage", "elements": [Element.WATER, Element.LIGHT],
		"kind": Kind.PASSIVE, "role": Role.MOVEMENT, "summary": "Extra blink, blinks leave decoys"},
	{"id": &"undertow", "name": "Undertow", "elements": [Element.WATER, Element.DARK],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Whirlpool drags enemies in", "aimed": true},
	{"id": &"stone_spring", "name": "Stone Spring", "elements": [Element.GROUND, Element.AIR],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Pillar launches you"},
	{"id": &"crystal_sentry", "name": "Crystal Sentry", "elements": [Element.GROUND, Element.LIGHT],
		"kind": Kind.ACTIVE, "role": Role.ATTACK, "summary": "Crystal turret"},
	{"id": &"burrow", "name": "Burrow", "elements": [Element.GROUND, Element.DARK],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Tunnel 15 m ahead"},
	{"id": &"flash_step", "name": "Flash Step", "elements": [Element.AIR, Element.LIGHT],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "15 m dash through enemies"},
	{"id": &"void_tether", "name": "Void Tether", "elements": [Element.AIR, Element.DARK],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Grapple to a surface", "aimed": true},
	{"id": &"eclipse_step", "name": "Eclipse Step", "elements": [Element.LIGHT, Element.DARK],
		"kind": Kind.ACTIVE, "role": Role.MOVEMENT, "summary": "Teleport where you aim", "aimed": true},
]


## The spell a code makes, or {} if it makes none. `elements` holds one
## element per press, so it is the code already translated through a kit.
## A code shorter than three presses makes nothing.
static func spell_for(elements: Array) -> Dictionary:
	if elements.size() != CODE_LENGTH:
		return {}
	var key := distinct(elements)
	for spell: Dictionary in SPELLS:
		if distinct(spell["elements"]) == key:
			return spell
	return {}


static func by_id(id: StringName) -> Dictionary:
	for spell: Dictionary in SPELLS:
		if spell["id"] == id:
			return spell
	return {}


## Could a code that starts with `partial` still finish as `spell`?
static func can_finish(partial: Array, spell: Dictionary) -> bool:
	var have := distinct(partial)
	var need: Array = spell["elements"]
	for e: int in have:
		if not need.has(e):
			return false
	var missing := 0
	for e: int in need:
		if not have.has(e):
			missing += 1
	return missing <= CODE_LENGTH - partial.size()


## Every spell `kit` can make: pure spells in kit order, then pairs.
static func spells_for_kit(kit: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spell: Dictionary in SPELLS:
		var slots := slots_of(spell, kit)
		if not slots.is_empty():
			out.append(spell)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _order_key(a, kit) < _order_key(b, kit))
	return out


## The kit slots holding the spell's elements, lowest first, or [] if the
## kit lacks one of them.
static func slots_of(spell: Dictionary, kit: Array) -> Array:
	var slots := []
	for e: int in spell["elements"]:
		var slot := kit.find(e)
		if slot < 0:
			return []
		slots.append(slot)
	slots.sort()
	return slots


## The three kit slots to press for a spell, as the recipe lists show it:
## [a, a, a] for a pure spell, [a, a, b] for a pair (b, b, a works too).
## [] if the kit lacks one of its elements.
static func recipe_slots(spell: Dictionary, kit: Array) -> Array:
	var out := slots_of(spell, kit)
	while not out.is_empty() and out.size() < CODE_LENGTH:
		out.push_front(out[0])
	return out


## Sorted, without repeats.
static func distinct(elements: Array) -> Array:
	var out := []
	for e: int in elements:
		if not out.has(e):
			out.append(e)
	out.sort()
	return out


static func color_of(spell: Dictionary) -> Color:
	var elements: Array = spell["elements"]
	var c: Color = ELEMENT_COLORS[elements[0]]
	if elements.size() > 1:
		c = c.lerp(ELEMENT_COLORS[elements[1]], 0.5)
	return c


static func is_passive(spell: Dictionary) -> bool:
	return spell.get("kind", Kind.ACTIVE) == Kind.PASSIVE


static func is_aimed(spell: Dictionary) -> bool:
	return bool(spell.get("aimed", false))


static func tag(spell: Dictionary) -> String:
	var kind := "passive" if is_passive(spell) else "active"
	var role := "movement" if spell["role"] == Role.MOVEMENT else "attack"
	return "%s %s" % [kind, role]


static func _order_key(spell: Dictionary, kit: Array) -> int:
	var slots := slots_of(spell, kit)
	if slots.size() == 1:
		return slots[0]
	return 10 + slots[0] * 10 + slots[1]
