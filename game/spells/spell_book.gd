class_name SpellBook
## The six elements and every crafted spell. docs/SPELLS.md is the readable
## version of this table (docs/spell_combos.html the design tracker); keep
## them in step.
##
## A code is three presses, each naming one element, confirmed with a click.
## How many of each element it holds decides the spell; order does not. So
## Fire, Fire, Water and Water, Fire, Fire are the same spell, and Fire,
## Water, Water is a different one. Every one of the 56 codes makes a spell:
## 6 pure spells (one element three times), 30 ratio spells (one element
## twice, another once) and 20 triples (three different elements).
##
## Flags on a spell:
## - "aimed": needs a spot in range under the crosshair to cast.
## - "damage": deals damage, so Forge's bonus waits for it.
## - "area": hits an area, so Ripple's bonus waits for it.
## - "two_click": the first cast starts it and the next one finishes it
##   (Crush, Recall Tower); its cooldown starts when it finishes.

enum Element { FIRE, WATER, GROUND, AIR, LIGHT, DARK }
enum Kind { ACTIVE, PASSIVE }
enum Role { ATTACK, MOVEMENT, UTILITY }

const CODE_LENGTH := 3
const KIT_SIZE := 4
const ELEMENT_COUNT := 6

const ELEMENT_NAMES: PackedStringArray = ["Fire", "Water", "Ground", "Air", "Light", "Dark"]
const ELEMENT_LETTERS := "FWGALD"
const ELEMENT_COLORS: Array[Color] = [
	Color(1.0, 0.45, 0.2),
	Color(0.3, 0.62, 1.0),
	Color(0.8, 0.62, 0.38),
	Color(0.7, 1.0, 0.86),
	Color(1.0, 0.9, 0.45),
	Color(0.7, 0.45, 1.0),
]

const F := Element.FIRE
const W := Element.WATER
const G := Element.GROUND
const A := Element.AIR
const L := Element.LIGHT
const D := Element.DARK
const ACT := Kind.ACTIVE
const PAS := Kind.PASSIVE
const ATK := Role.ATTACK
const MOV := Role.MOVEMENT
const UTI := Role.UTILITY

## "elements" is the code as the tracker writes it: a ratio spell's doubled
## element first (F F W), a triple's in element order (F W G A L D).
const SPELLS: Array[Dictionary] = [
	# Pure spells: one element three times.
	{"id": &"fireball", "name": "Fireball", "elements": [F, F, F], "kind": ACT, "role": ATK,
		"summary": "Bolt that explodes where it hits", "damage": true, "area": true},
	{"id": &"tidal_wave", "name": "Tidal Wave", "elements": [W, W, W], "kind": ACT, "role": ATK,
		"summary": "Wave that carries enemies away", "damage": true, "area": true},
	{"id": &"quake", "name": "Quake", "elements": [G, G, G], "kind": ACT, "role": ATK,
		"summary": "Shockwave around you", "damage": true, "area": true},
	{"id": &"updraft", "name": "Updraft", "elements": [A, A, A], "kind": ACT, "role": MOV,
		"summary": "Wind throws you 9 m up"},
	{"id": &"sunlance", "name": "Sunlance", "elements": [L, L, L], "kind": ACT, "role": ATK,
		"summary": "Beam that pierces a line", "damage": true},
	{"id": &"black_hole", "name": "Black Hole", "elements": [D, D, D], "kind": ACT, "role": ATK,
		"summary": "Orb pulls enemies in, then implodes", "damage": true, "area": true},
	# Ratio spells: one element twice, another once.
	{"id": &"steam_jet", "name": "Steam Jet", "elements": [W, W, F], "kind": ACT, "role": MOV,
		"summary": "Jet-pack burst where you look", "damage": true},
	{"id": &"scalding_wake", "name": "Scalding Wake", "elements": [F, F, W], "kind": PAS, "role": MOV,
		"summary": "Sprinting leaves scalding steam"},
	{"id": &"meteor", "name": "Meteor", "elements": [F, F, G], "kind": ACT, "role": ATK,
		"summary": "Meteor drops where you aim", "aimed": true, "damage": true, "area": true},
	{"id": &"meteor_dive", "name": "Meteor Dive", "elements": [G, G, F], "kind": ACT, "role": MOV,
		"summary": "Dive at a spot and explode", "aimed": true, "damage": true, "area": true},
	{"id": &"dragon_breath", "name": "Dragon Breath", "elements": [F, F, A], "kind": ACT, "role": ATK,
		"summary": "Cone of fire sets enemies ablaze", "damage": true, "area": true},
	{"id": &"blast_jump", "name": "Blast Jump", "elements": [A, A, F], "kind": ACT, "role": MOV,
		"summary": "Explosion throws you where you look", "damage": true, "area": true},
	{"id": &"radiant_aura", "name": "Radiant Aura", "elements": [F, F, L], "kind": PAS, "role": MOV,
		"summary": "Faster walk, sprint, slide, wall run"},
	{"id": &"lightning_bolt", "name": "Lightning Bolt", "elements": [L, L, F], "kind": ACT, "role": ATK,
		"summary": "Bolt that bounces between enemies", "damage": true},
	{"id": &"eruption", "name": "Eruption", "elements": [F, F, D], "kind": ACT, "role": ATK,
		"summary": "Huge blast from you after 10 s", "damage": true, "area": true},
	{"id": &"haste", "name": "Haste", "elements": [D, D, F], "kind": PAS, "role": UTI,
		"summary": "Each cast cuts cooldowns, stacking"},
	{"id": &"quicksand", "name": "Quicksand", "elements": [W, W, G], "kind": ACT, "role": ATK,
		"summary": "Puddle slows and hurts enemies", "aimed": true, "damage": true, "area": true},
	{"id": &"geyser", "name": "Geyser", "elements": [G, G, W], "kind": ACT, "role": MOV,
		"summary": "Launch pad that throws anything up", "aimed": true},
	{"id": &"body_surf", "name": "Body Surf", "elements": [W, W, A], "kind": PAS, "role": MOV,
		"summary": "Slides barely lose speed"},
	{"id": &"blizzard", "name": "Blizzard", "elements": [A, A, W], "kind": ACT, "role": ATK,
		"summary": "Freezes and hurts enemies in an area", "aimed": true, "damage": true, "area": true},
	{"id": &"splash_aura", "name": "Splash Aura", "elements": [W, W, L], "kind": PAS, "role": ATK,
		"summary": "Splashes knock nearby enemies back"},
	{"id": &"afterimage", "name": "Afterimage", "elements": [L, L, W], "kind": PAS, "role": MOV,
		"summary": "One extra blink charge"},
	{"id": &"from_the_depths", "name": "From the Depths", "elements": [W, W, D], "kind": ACT, "role": ATK,
		"summary": "Leviathan eats the enemies in an area", "aimed": true, "damage": true, "area": true},
	{"id": &"life_drain", "name": "Life Drain", "elements": [D, D, W], "kind": PAS, "role": ATK,
		"summary": "Drain nearby enemies to heal"},
	{"id": &"stone_spring", "name": "Stone Spring", "elements": [G, G, A], "kind": ACT, "role": MOV,
		"summary": "Pyramid launches you up"},
	{"id": &"tornado", "name": "Tornado", "elements": [A, A, G], "kind": PAS, "role": ATK,
		"summary": "A tornado circles you now and then"},
	{"id": &"diamond_skin", "name": "Diamond Skin", "elements": [G, G, L], "kind": PAS, "role": ATK,
		"summary": "Enemies you touch are knocked back"},
	{"id": &"mirror_burst", "name": "Mirror Burst", "elements": [L, L, G], "kind": ACT, "role": ATK,
		"summary": "Panel bursts, pushing both ways", "damage": true, "area": true},
	{"id": &"rolling_boulder", "name": "Rolling Boulder", "elements": [G, G, D], "kind": ACT, "role": MOV,
		"summary": "Roll ahead, ramming enemies", "damage": true},
	{"id": &"burrow", "name": "Burrow", "elements": [D, D, G], "kind": ACT, "role": MOV,
		"summary": "Tunnel 15 m ahead", "damage": true, "area": true},
	{"id": &"air_slash", "name": "Air Slash", "elements": [A, A, L], "kind": ACT, "role": ATK,
		"summary": "Heavy slice in front of you", "damage": true, "area": true},
	{"id": &"flash_step", "name": "Flash Step", "elements": [L, L, A], "kind": ACT, "role": MOV,
		"summary": "15 m dash through enemies", "damage": true},
	{"id": &"crush", "name": "Crush", "elements": [A, A, D], "kind": ACT, "role": ATK,
		"summary": "Lift enemies, click again to smash", "aimed": true, "damage": true, "area": true, "two_click": true},
	{"id": &"void_tether", "name": "Void Tether", "elements": [D, D, A], "kind": ACT, "role": MOV,
		"summary": "Grapple to a surface", "aimed": true},
	{"id": &"starfall", "name": "Starfall", "elements": [L, L, D], "kind": ACT, "role": ATK,
		"summary": "Stars rain on an area", "aimed": true, "damage": true, "area": true},
	{"id": &"eclipse_step", "name": "Eclipse Step", "elements": [D, D, L], "kind": ACT, "role": MOV,
		"summary": "Teleport where you aim", "aimed": true},
	# Triples: three different elements.
	{"id": &"steam_vent", "name": "Steam Vent", "elements": [F, W, A], "kind": ACT, "role": ATK,
		"summary": "Six steam jets around you", "damage": true, "area": true},
	{"id": &"obsidian_wall", "name": "Obsidian Wall", "elements": [F, W, G], "kind": ACT, "role": ATK,
		"summary": "Lava wall blocks and burns", "damage": true},
	{"id": &"decoy", "name": "Decoy", "elements": [F, W, L], "kind": ACT, "role": ATK,
		"summary": "Copy draws enemies, then explodes", "damage": true, "area": true},
	{"id": &"oil_spray", "name": "Oil Spray", "elements": [F, W, D], "kind": ACT, "role": ATK,
		"summary": "Oiled enemies take more Fire damage", "area": true},
	{"id": &"steadfast", "name": "Steadfast", "elements": [F, G, A], "kind": PAS, "role": MOV,
		"summary": "Straight lines build speed and damage"},
	{"id": &"carbon_copy", "name": "Carbon Copy", "elements": [F, G, L], "kind": ACT, "role": UTI,
		"summary": "Recast your last spell"},
	{"id": &"forge", "name": "Forge", "elements": [F, G, D], "kind": ACT, "role": UTI,
		"summary": "Your next spell deals more damage"},
	{"id": &"sunflare", "name": "Sunflare", "elements": [F, A, L], "kind": ACT, "role": ATK,
		"summary": "Flash stuns enemies near you", "area": true},
	{"id": &"firestorm", "name": "Firestorm", "elements": [F, A, D], "kind": ACT, "role": ATK,
		"summary": "Burning aura, hotter the faster you go", "damage": true, "area": true},
	{"id": &"magic_missile", "name": "Magic Missile", "elements": [F, L, D], "kind": PAS, "role": ATK,
		"summary": "Homing missiles every so often"},
	{"id": &"sand_blast", "name": "Sand Blast", "elements": [W, G, A], "kind": ACT, "role": ATK,
		"summary": "Arc of sand; enemies hit flee", "damage": true, "area": true},
	{"id": &"healing_spring", "name": "Healing Spring", "elements": [W, G, L], "kind": ACT, "role": UTI,
		"summary": "Spring that heals you in it", "aimed": true},
	{"id": &"parasite", "name": "Parasite", "elements": [W, G, D], "kind": ACT, "role": ATK,
		"summary": "Eats one enemy; bursts if it dies", "damage": true},
	{"id": &"ripple", "name": "Ripple", "elements": [W, A, L], "kind": ACT, "role": UTI,
		"summary": "Your next area spell grows"},
	{"id": &"storm", "name": "Storm", "elements": [W, A, D], "kind": ACT, "role": ATK,
		"summary": "Lightning strikes around; boosts you", "damage": true, "area": true},
	{"id": &"rip_current", "name": "Rip Current", "elements": [W, L, D], "kind": ACT, "role": ATK,
		"summary": "Lasting whirlpool that pulls and hurts", "aimed": true, "damage": true, "area": true},
	{"id": &"lightrail", "name": "Lightrail", "elements": [G, A, L], "kind": ACT, "role": MOV,
		"summary": "Strip of light to slide on"},
	{"id": &"poison_cloud", "name": "Poison Cloud", "elements": [G, A, D], "kind": ACT, "role": ATK,
		"summary": "Poisons every enemy near you", "damage": true, "area": true},
	{"id": &"recall_tower", "name": "Recall Tower", "elements": [G, L, D], "kind": ACT, "role": MOV,
		"summary": "Place a tower, cast again to warp to it", "aimed": true, "two_click": true},
	{"id": &"void_form", "name": "Void Form", "elements": [A, L, D], "kind": ACT, "role": MOV,
		"summary": "Ethereal: untouchable, enemies lose you"},
]


## The spell a code makes, or {} if it makes none. `elements` holds one
## element per press, so it is the code already translated through a kit.
## A code shorter than three presses makes nothing.
static func spell_for(elements: Array) -> Dictionary:
	if elements.size() != CODE_LENGTH:
		return {}
	var key := sorted(elements)
	for spell: Dictionary in SPELLS:
		if sorted(spell["elements"]) == key:
			return spell
	return {}


static func by_id(id: StringName) -> Dictionary:
	for spell: Dictionary in SPELLS:
		if spell["id"] == id:
			return spell
	return {}


## Could a code that starts with `partial` still finish as `spell`? It can
## while every element pressed so far is still needed that many times.
static func can_finish(partial: Array, spell: Dictionary) -> bool:
	var need: Array = (spell["elements"] as Array).duplicate()
	for e: int in partial:
		var at := need.find(e)
		if at < 0:
			return false
		need.remove_at(at)
	return true


## Every spell `kit` can make: pure spells in kit order, then ratio spells,
## then triples.
static func spells_for_kit(kit: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spell: Dictionary in SPELLS:
		if not recipe_slots(spell, kit).is_empty():
			out.append(spell)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _order_key(a, kit) < _order_key(b, kit))
	return out


## The three kit slots to press for a spell, as the recipe lists show it:
## [a, a, a] for a pure spell, [a, a, b] for a ratio spell (its doubled
## element first), [a, b, c] lowest first for a triple. [] if the kit lacks
## one of its elements.
static func recipe_slots(spell: Dictionary, kit: Array) -> Array:
	var out := []
	for e: int in spell["elements"]:
		var slot := kit.find(e)
		if slot < 0:
			return []
		out.append(slot)
	if distinct(spell["elements"]).size() == CODE_LENGTH:
		out.sort()
	return out


## Sorted, without repeats.
static func distinct(elements: Array) -> Array:
	var out := []
	for e: int in elements:
		if not out.has(e):
			out.append(e)
	out.sort()
	return out


static func sorted(elements: Array) -> Array:
	var out := elements.duplicate()
	out.sort()
	return out


## The code as letters, the way the tracker writes it: "FFW".
static func code_text(spell: Dictionary) -> String:
	var out := ""
	for e: int in spell["elements"]:
		out += ELEMENT_LETTERS[e]
	return out


## The elements' colors mixed by how many times each is pressed.
static func color_of(spell: Dictionary) -> Color:
	var sum := Color(0, 0, 0)
	for e: int in spell["elements"]:
		sum += ELEMENT_COLORS[e]
	return Color(sum.r / CODE_LENGTH, sum.g / CODE_LENGTH, sum.b / CODE_LENGTH)


static func is_passive(spell: Dictionary) -> bool:
	return spell.get("kind", Kind.ACTIVE) == Kind.PASSIVE


static func is_aimed(spell: Dictionary) -> bool:
	return bool(spell.get("aimed", false))


static func deals_damage(spell: Dictionary) -> bool:
	return bool(spell.get("damage", false))


static func is_area(spell: Dictionary) -> bool:
	return bool(spell.get("area", false))


static func is_two_click(spell: Dictionary) -> bool:
	return bool(spell.get("two_click", false))


## True if the spell's code has `element` in it (Oil Spray's "Fire spell").
static func has_element(spell_id: StringName, element: int) -> bool:
	var spell := by_id(spell_id)
	return not spell.is_empty() and (spell["elements"] as Array).has(element)


static func tag(spell: Dictionary) -> String:
	var kind := "passive" if is_passive(spell) else "active"
	var role: String = ["attack", "movement", "utility"][spell["role"]]
	return "%s %s" % [kind, role]


static func _order_key(spell: Dictionary, kit: Array) -> int:
	var slots := recipe_slots(spell, kit)
	var kinds := distinct(slots).size()
	if kinds == 1:
		return slots[0]
	if kinds == 2:
		return 10 + slots[0] * 10 + slots[2]
	return 100 + slots[0] * 100 + slots[1] * 10 + slots[2]
