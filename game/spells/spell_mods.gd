class_name SpellMods
extends RefCounted
## How hard and how wide each cast hits:
## - Forge: the next spell that deals damage deals forge_bonus times as much.
##   It waits for one; casting Forge again while it waits does not stack.
## - Ripple: the next spell that hits an area is ripple_bonus times as big,
##   the same way.
## - Steadfast: every damage multiplied by 1 + steadfast_damage per stack.
##
## SpellCombat calls on_cast for every cast, so a bonus belongs to that cast
## of that spell: power() and area() read it until the spell is cast again.

var player: Player
var settings: SpellSettings
## Forge or Ripple cast and waiting for a spell to boost.
var forge_ready := false
var ripple_ready := false

## Spell id to the bonus its last cast got.
var _power: Dictionary = {}
var _area: Dictionary = {}


## A spell was cast: Forge and Ripple get ready, and any other spell takes a
## waiting bonus if it can use it.
func on_cast(spell: Dictionary) -> void:
	var id: StringName = spell["id"]
	if id == &"forge":
		forge_ready = true
		return
	if id == &"ripple":
		ripple_ready = true
		return
	_power[id] = 1.0
	_area[id] = 1.0
	if forge_ready and SpellBook.deals_damage(spell):
		forge_ready = false
		_power[id] = settings.forge_bonus
	if ripple_ready and SpellBook.is_area(spell):
		ripple_ready = false
		_area[id] = settings.ripple_bonus


## Damage multiplier for `id` right now: its Forge bonus and Steadfast.
func power(id: StringName) -> float:
	return float(_power.get(id, 1.0)) * steadfast()


## Size multiplier for `id`'s last cast (Ripple).
func area(id: StringName) -> float:
	return float(_area.get(id, 1.0))


func steadfast() -> float:
	if player == null:
		return 1.0
	return 1.0 + player.steadfast_count() * settings.steadfast_damage
