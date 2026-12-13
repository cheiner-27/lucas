class_name SpellAreas
extends SpellNode
## Spells that are placed or that last a while: SpellCombat makes this node
## and hands it every cast it doesn't carry out itself.
##
## - Placed where you aim: Meteor, Quicksand, Blizzard, Starfall, Rip Current,
##   Healing Spring, Geyser, From the Depths, Crush and Recall Tower.
## - Placed by you: Storm (where you stand), Lightrail (ahead of you),
##   Obsidian Wall and Mirror Burst (in front of you), Decoy (where you are).
## - On you: Eruption, Firestorm, Steam Vent and Void Form.
##
## Each one is an "effect": a dictionary with its node, its age and the
## function that runs it every tick (returning false when it is over).
## Crush and Recall Tower take two clicks: the first cast makes the effect
## and leaves it pending, the next one finishes it. Their cooldown starts
## when they are over (two_click_ended).

## A spell was placed or started at `at`.
signal placed(spell_id: StringName, at: Vector3)
## A two-click spell is over: finished by its second click, or ran out.
signal two_click_ended(spell_id: StringName)
## A Starfall star or a Storm strike came down at `at`.
signal struck(spell_id: StringName, at: Vector3, hits: int)
## From the Depths rose and ate `eaten` enemies.
signal depths_rose(at: Vector3, eaten: int)
## Crush lifted `lifted` enemies, or smashed them down, hitting `hits`.
signal crush_lifted(lifted: int)
signal crush_smashed(hits: int)
## Recall Tower took you back to its tower.
signal recalled(to: Vector3)

const STAR := Color(1.0, 0.95, 0.7)
const DEEP := Color(0.1, 0.25, 0.45)
const HEAL := Color(0.5, 1.0, 0.6)
const RAIL := Color(1.0, 0.95, 0.6)
## From the Depths: what "eats" deals, enough to kill anything.
const EAT_DAMAGE := 1.0e9

var combat: SpellCombat

## Each: {"id", "tick": Callable(effect, delta) -> bool, "node", "age", and
## whatever the spell keeps}.
var _effects: Array[Dictionary] = []
## Two-click spells waiting for their second click: id to effect.
var _pending: Dictionary = {}
## The Rip Current that is up, until you cast another.
var _rip: Dictionary = {}
var _casts: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_rng.seed = 56
	_casts = {
		&"meteor": _meteor, &"quicksand": _quicksand, &"blizzard": _blizzard, &"starfall": _starfall,
		&"storm": _storm, &"rip_current": _rip_current, &"healing_spring": _healing_spring,
		&"geyser": _geyser, &"lightrail": _lightrail, &"obsidian_wall": _obsidian_wall,
		&"recall_tower": _recall_tower, &"crush": _crush, &"decoy": _decoy,
		&"from_the_depths": _from_the_depths, &"eruption": _eruption, &"firestorm": _firestorm,
		&"steam_vent": _steam_vent, &"mirror_burst": _mirror_burst, &"void_form": _void_form,
	}


func cast(spell: Dictionary) -> void:
	var id: StringName = spell["id"]
	if _casts.has(id):
		(_casts[id] as Callable).call()


func is_pending(id: StringName) -> bool:
	return _pending.has(id)


## The second click of a two-click spell.
func finish(id: StringName) -> void:
	var e: Dictionary = _pending.get(id, {})
	if not e.is_empty():
		(e["finish"] as Callable).call(e)


func effect_count(id: StringName) -> int:
	var n := 0
	for e in _effects:
		if e["id"] == id:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	super(delta)
	for i in range(_effects.size() - 1, -1, -1):
		var e := _effects[i]
		e["age"] = float(e["age"]) + delta
		if not bool(e.get("over", false)) and (e["tick"] as Callable).call(e, delta):
			continue
		_drop(i)


func _drop(i: int) -> void:
	var e := _effects[i]
	_effects.remove_at(i)
	var node: Node = e.get("node")
	if is_instance_valid(node):
		node.queue_free()
	if is_same(_pending.get(e["id"]), e):
		_pending.erase(e["id"])
		two_click_ended.emit(e["id"])
	if is_same(_rip, e):
		_rip = {}


## Start an effect: `tick` runs it, `node` (already in the scene) goes when
## it is over.
func _add(id: StringName, tick: Callable, node: Node3D, data := {}) -> Dictionary:
	var e := data
	e["id"] = id
	e["tick"] = tick
	e["node"] = node
	e["age"] = 0.0
	_effects.append(e)
	return e


## The ground under the crosshair within `id`'s range (SpellSettings.AIM_AREAS).
func _target(id: StringName) -> Vector3:
	return player.ground_target(settings.aim_range(id))


## A root node at `at` with a flat disc of `radius` in `color` on the ground.
func _pool(at: Vector3, radius: float, color: Color) -> Node3D:
	var disc := _mesh(_disc(), _flat_material(color))
	disc.scale = Vector3(radius, 1.0, radius)
	disc.position = Vector3.UP * 0.04
	var node := _place(disc, at)
	var ring := _mesh(_torus(0.94, 1.0), SpellFx.glow(Color(color.lightened(0.4), 1.0), 0.7))
	ring.scale = Vector3(radius, 1.0, radius)
	ring.position = Vector3.UP * 0.06
	node.add_child(ring)
	return node


## Fade the first mesh's material in over 0.2 s and out over the last 0.5 s.
func _fade_in_out(e: Dictionary, life: float, alpha: float) -> void:
	var node: Node3D = e["node"]
	var mesh := node.get_child(0) as MeshInstance3D
	var mat := mesh.material_override as StandardMaterial3D
	var age := float(e["age"])
	mat.albedo_color.a = alpha * clampf(age / 0.2, 0.0, 1.0) * clampf((life - age) / 0.5, 0.0, 1.0)


# --- Meteor: drops on the spot you aim at after a short delay ---------------------

func _meteor() -> void:
	var at := _target(&"meteor")
	if not at.is_finite():
		return
	var r := settings.strike_radius * mods.area(&"meteor")
	var node := _pool(at, r, Color(SpellNode.FIRE, 0.25))
	var rock := _mesh(SpellFx.sphere_mesh(1.2), SpellFx.glow(SpellNode.FIRE, 0.9))
	node.add_child(rock)
	rock.position = Vector3(6.0, 34.0, 4.0)
	_add(&"meteor", _tick_meteor, node, {"at": at, "radius": r, "rock": rock})
	placed.emit(&"meteor", at)


func _tick_meteor(e: Dictionary, _delta: float) -> bool:
	var t := clampf(float(e["age"]) / settings.strike_delay, 0.0, 1.0)
	(e["rock"] as Node3D).position = Vector3(6.0, 34.0, 4.0) * (1.0 - t)
	if t < 1.0:
		return true
	var at: Vector3 = e["at"]
	var r := float(e["radius"])
	combat._explode(&"meteor", at + Vector3.UP * 0.4, r, settings.strike_damage, settings.strike_knockback, 6.0, SpellNode.FIRE)
	fx.burst_ring(at + Vector3.UP * 0.08, SpellNode.EARTH, 0.5, r * 1.1, 0.4)
	return false


# --- Quicksand and Blizzard: zones on the ground -----------------------------------

func _quicksand() -> void:
	var at := _target(&"quicksand")
	if not at.is_finite():
		return
	var r := settings.quicksand_radius * mods.area(&"quicksand")
	if swarm:
		swarm.add_slow_zone(at, r, 1.0 - settings.quicksand_slow, settings.quicksand_duration)
	_add(&"quicksand", _tick_quicksand, _pool(at, r, Color(SpellNode.MUD.lightened(0.2), 0.8)),
		{"at": at, "radius": r})
	placed.emit(&"quicksand", at)


func _tick_quicksand(e: Dictionary, delta: float) -> bool:
	var at: Vector3 = e["at"]
	var r := float(e["radius"])
	_burn(&"quicksand", at + Vector3.UP * 0.5, r, settings.quicksand_dps * mods.power(&"quicksand"), delta)
	_fade_in_out(e, settings.quicksand_duration, 0.8)
	if _rng.randf() < delta * 6.0:
		var d := sqrt(_rng.randf()) * r
		var a := _rng.randf() * TAU
		fx.burst_sphere(at + Vector3(cos(a) * d, 0.1, sin(a) * d), SpellNode.MUD.lightened(0.35), 0.1, 0.45, 0.4)
	return float(e["age"]) < settings.quicksand_duration


## Blizzard: every enemy in it, even one that walks in later, is frozen
## while it is there, and hurt.
func _blizzard() -> void:
	var at := _target(&"blizzard")
	if not at.is_finite():
		return
	var r := settings.blizzard_radius * mods.area(&"blizzard")
	_add(&"blizzard", _tick_blizzard, _pool(at, r, Color(SpellNode.ICE, 0.45)), {"at": at, "radius": r})
	placed.emit(&"blizzard", at)


func _tick_blizzard(e: Dictionary, delta: float) -> bool:
	var at: Vector3 = e["at"]
	var r := float(e["radius"])
	if swarm:
		for i in swarm.query_sphere(at + Vector3.UP * 0.5, r):
			swarm.stun(i, 0.15)
		_burn(&"blizzard", at + Vector3.UP * 0.5, r, settings.blizzard_dps * mods.power(&"blizzard"), delta)
	_fade_in_out(e, settings.blizzard_duration, 0.45)
	if _rng.randf() < delta * 20.0:
		var d := sqrt(_rng.randf()) * r
		var a := _rng.randf() * TAU
		fx.burst_sphere(at + Vector3(cos(a) * d, _rng.randf_range(0.5, 4.0), sin(a) * d), SpellNode.ICE, 0.05, 0.25, 0.5)
	return float(e["age"]) < settings.blizzard_duration


# --- Starfall and Storm: strikes coming down in an area ----------------------------

## Starfall: stars fall in the area, each on one enemy; running through it
## speeds you up.
func _starfall() -> void:
	var at := _target(&"starfall")
	if not at.is_finite():
		return
	var r := settings.starfall_radius * mods.area(&"starfall")
	_add(&"starfall", _tick_starfall, _pool(at, r, Color(STAR, 0.2)), {"at": at, "radius": r, "next": 0.0})
	placed.emit(&"starfall", at)


func _tick_starfall(e: Dictionary, delta: float) -> bool:
	var at: Vector3 = e["at"]
	var r := float(e["radius"])
	if _player_in(at, r, 4.0):
		player.boost_speed(settings.starfall_boost, 0.15)
	e["next"] = float(e["next"]) - delta
	while float(e["next"]) <= 0.0:
		e["next"] = float(e["next"]) + settings.starfall_interval
		_drop_star(at, r)
	_fade_in_out(e, settings.starfall_duration, 0.2)
	return float(e["age"]) < settings.starfall_duration


func _drop_star(at: Vector3, r: float) -> void:
	var hits := swarm.query_sphere(at + Vector3.UP * 0.5, r) if swarm else PackedInt32Array()
	var spot := at + _random_in_circle(r)
	if not hits.is_empty():
		var i := hits[_rng.randi() % hits.size()]
		spot = swarm.body_of(i)
		_hurt_each(&"starfall", PackedInt32Array([i]), settings.starfall_damage * mods.power(&"starfall"))
	_beam(spot + Vector3(2.0, 25.0, 1.0), spot, STAR, 0.05, 0.12, 0.2)
	fx.burst_sphere(spot, STAR, 0.2, 1.0, 0.2)
	struck.emit(&"starfall", spot, 0 if hits.is_empty() else 1)


func _random_in_circle(r: float) -> Vector3:
	var d := sqrt(_rng.randf()) * r
	var a := _rng.randf() * TAU
	return Vector3(cos(a) * d, 0.3, sin(a) * d)


## Storm: a thunderstorm over where you cast it. Lightning hits a random
## target under it: an enemy, or you if you are under it too, which gives you
## a burst of speed.
func _storm() -> void:
	var at := player.global_position
	var r := settings.storm_radius * mods.area(&"storm")
	var cloud := _mesh(_disc(), _flat_material(Color(0.25, 0.25, 0.35, 0.6)))
	cloud.scale = Vector3(r, 4.0, r)
	cloud.position = Vector3.UP * 9.0
	var node := _place(cloud, at)
	var ring := _mesh(_torus(0.94, 1.0), SpellFx.glow(Color(0.7, 0.8, 1.0), 0.5))
	ring.scale = Vector3(r, 1.0, r)
	ring.position = Vector3.UP * 0.06
	node.add_child(ring)
	_add(&"storm", _tick_storm, node, {"at": at, "radius": r, "next": 0.0})
	placed.emit(&"storm", at)


func _tick_storm(e: Dictionary, delta: float) -> bool:
	e["next"] = float(e["next"]) - delta
	if float(e["next"]) <= 0.0:
		e["next"] = settings.storm_interval
		_strike(e["at"], float(e["radius"]))
	return float(e["age"]) < settings.storm_duration


func _strike(at: Vector3, r: float) -> void:
	var hits := swarm.query_sphere(at + Vector3.UP * 0.5, r) if swarm else PackedInt32Array()
	var you := _player_in(at, r, 6.0)
	var total := hits.size() + (1 if you else 0)
	var spot := at + _random_in_circle(r)
	var n := 0
	var pick := _rng.randi() % total if total > 0 else -1
	if pick >= 0 and pick == hits.size():
		spot = _body()
		player.speed_burst(settings.storm_burst)
	elif pick >= 0:
		spot = swarm.body_of(hits[pick])
		n = _hit_sphere(&"storm", spot, settings.storm_strike_radius, settings.storm_damage * mods.power(&"storm"))
	_beam(at + Vector3.UP * 9.0, spot, Color(0.8, 0.9, 1.0), 0.08, 0.05, 0.15)
	_flash(spot, Color(0.8, 0.9, 1.0), 5.0, 0.15)
	struck.emit(&"storm", spot, n)


# --- Rip Current: a whirlpool that stays until you cast another --------------------

func _rip_current() -> void:
	var at := _target(&"rip_current")
	if not at.is_finite():
		return
	if not _rip.is_empty():
		_rip["over"] = true
	var r := settings.rip_radius * mods.area(&"rip_current")
	var node := _pool(at, r, Color(SpellNode.WATER, 0.35))
	var spin := _mesh(_torus(0.85, 1.0), SpellFx.glow(Color(0.1, 0.2, 0.5), 0.8))
	spin.scale = Vector3(r * 0.5, 1.0, r * 0.35)
	spin.position = Vector3.UP * 0.08
	node.add_child(spin)
	_rip = _add(&"rip_current", _tick_rip, node, {"at": at, "radius": r, "spin": spin})
	placed.emit(&"rip_current", at)


func _tick_rip(e: Dictionary, delta: float) -> bool:
	var at: Vector3 = e["at"]
	var r := float(e["radius"])
	(e["spin"] as Node3D).rotation.y = float(e["age"]) * 3.0
	if swarm:
		swarm.pull(at, r, settings.rip_pull, 0.0, delta)
		_burn(&"rip_current", at + Vector3.UP * 0.5, r, settings.rip_dps * mods.power(&"rip_current"), delta)
	return true


# --- Healing Spring and Geyser: placed where you aim -------------------------------

func _healing_spring() -> void:
	var at := _target(&"healing_spring")
	if not at.is_finite():
		return
	_add(&"healing_spring", _tick_spring, _pool(at, settings.heal_radius, Color(HEAL, 0.5)), {"at": at})
	placed.emit(&"healing_spring", at)


func _tick_spring(e: Dictionary, delta: float) -> bool:
	if health and _player_in(e["at"], settings.heal_radius, 2.5):
		health.heal(settings.heal_rate * delta)
	_fade_in_out(e, settings.heal_duration, 0.5)
	if _rng.randf() < delta * 8.0:
		fx.burst_sphere(e["at"] + _random_in_circle(settings.heal_radius), HEAL, 0.1, 0.4, 0.6)
	return float(e["age"]) < settings.heal_duration


## Geyser: after a short delay it erupts and keeps erupting for a while,
## throwing anything that stands on it high: enemies, or you if you run onto
## it.
func _geyser() -> void:
	var at := _target(&"geyser")
	if not at.is_finite():
		return
	_add(&"geyser", _tick_geyser, _pool(at, settings.geyser_radius, Color(SpellNode.WATER.lightened(0.3), 0.6)),
		{"at": at, "puff": 0.0})
	placed.emit(&"geyser", at)


func _tick_geyser(e: Dictionary, delta: float) -> bool:
	var at: Vector3 = e["at"]
	var r := settings.geyser_radius
	if float(e["age"]) < settings.geyser_delay:
		if _rng.randf() < delta * 15.0:
			fx.burst_sphere(at + _random_in_circle(r), SpellNode.WATER.lightened(0.5), 0.1, 0.4, 0.3)
		return true
	if swarm:
		swarm.launch_up(at, r, settings.geyser_enemy_up)
	if _player_in(at, r, 0.6) and player.velocity.y <= 1.0:
		player.launch_up(settings.geyser_height)
	e["puff"] = float(e["puff"]) - delta
	if float(e["puff"]) <= 0.0:
		e["puff"] = 0.05
		fx.burst_sphere(at + Vector3.UP * _rng.randf_range(0.5, 4.0), SpellNode.WATER.lightened(0.6), 0.3, r, 0.35)
	return float(e["age"]) < settings.geyser_delay + settings.geyser_duration


# --- Lightrail: a strip of light ahead of you to slide on --------------------------

func _lightrail() -> void:
	var fwd := player.forward_dir()
	var start := player.global_position
	var ground := _floor_below(start + Vector3.UP * 0.3, 4.0)
	if ground.is_finite():
		start = ground
	var end := start + fwd * settings.rail_length
	var strip := BoxMesh.new()
	strip.size = Vector3(settings.rail_width, 0.04, settings.rail_length)
	var mesh := _mesh(strip, SpellFx.glow(RAIL, 0.6))
	var node := Node3D.new()
	node.add_child(mesh)
	add_child(node)
	node.global_transform = Transform3D(Basis(fwd.cross(Vector3.UP), Vector3.UP, -fwd), (start + end) * 0.5 + Vector3.UP * 0.03)
	node.reset_physics_interpolation()
	_add(&"lightrail", _tick_rail, node, {"a": start, "b": end, "riding": 0.0})
	placed.emit(&"lightrail", start)


func _tick_rail(e: Dictionary, delta: float) -> bool:
	if _on_rail(e["a"], e["b"]) and player.rail_push(settings.rail_accel, settings.rail_max_speed, delta):
		e["riding"] = float(e["riding"]) + delta
	_fade_in_out(e, settings.rail_duration, 0.6)
	return float(e["age"]) < settings.rail_duration


func _on_rail(a: Vector3, b: Vector3) -> bool:
	var p := player.global_position
	if absf(p.y - a.y) > 0.7:
		return false
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var t := clampf(ap.dot(ab) / ab.length_squared(), 0.0, 1.0)
	return ap.distance_to(ab * t) <= settings.rail_width * 0.5


func rail_seconds_ridden() -> float:
	for e in _effects:
		if e["id"] == &"lightrail":
			return float(e["riding"])
	return 0.0


# --- Obsidian Wall: a wall of cooling lava in front of you --------------------------

const WALL_THICK := 0.8


## Blocks enemies (and you: you can wall run on it), and burns enemies that
## touch it.
func _obsidian_wall() -> void:
	var fwd := player.forward_dir()
	var side := fwd.cross(Vector3.UP)
	var guess := player.global_position + fwd * settings.wall_distance
	var base := _floor_below(guess + Vector3.UP * 2.0, 6.0)
	if not base.is_finite():
		base = guess
	var half := settings.wall_length * 0.5
	var a := base - side * half
	var b := base + side * half
	var body := StaticBody3D.new()
	body.collision_layer = Player.WORLD_MASK
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(settings.wall_length, settings.wall_height, WALL_THICK)
	shape.shape = box
	shape.position = Vector3.UP * settings.wall_height * 0.5
	body.add_child(shape)
	var block := BoxMesh.new()
	block.size = box.size
	var mat := _flat_material(SpellNode.LAVA)
	var mesh := _mesh(block, mat)
	mesh.position = shape.position
	body.add_child(mesh)
	add_child(body)
	body.global_transform = Transform3D(Basis(side, Vector3.UP, -fwd), base)
	body.reset_physics_interpolation()
	if swarm:
		_clear_wall(a, b, fwd)
		swarm.add_blocker(a, b, WALL_THICK, settings.wall_height, settings.wall_duration)
	_add(&"obsidian_wall", _tick_wall, body, {"a": a, "b": b, "mat": mat})
	placed.emit(&"obsidian_wall", base)


## Enemies standing where the wall rises are moved to whichever side of it
## they were nearer.
func _clear_wall(a: Vector3, b: Vector3, fwd: Vector3) -> void:
	var mid := (a + b) * 0.5
	for i in swarm.query_segment(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, WALL_THICK * 0.5 + EnemySwarm.RADIUS):
		var p := swarm.body_of(i)
		var out := 1.0 if (p - mid).dot(fwd) >= 0.0 else -1.0
		var on_line := p - fwd * (p - mid).dot(fwd)
		swarm.shove(i, on_line + fwd * out * (WALL_THICK * 0.5 + EnemySwarm.RADIUS + 0.3))


func _tick_wall(e: Dictionary, delta: float) -> bool:
	var a: Vector3 = e["a"]
	var b: Vector3 = e["b"]
	if swarm:
		var touching := swarm.query_segment(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, WALL_THICK * 0.5 + 0.8)
		_hurt_each(&"obsidian_wall", touching, settings.wall_dps * mods.power(&"obsidian_wall") * delta)
	# Cools from glowing lava to dark glass.
	var t := clampf(float(e["age"]) / settings.wall_duration, 0.0, 1.0)
	(e["mat"] as StandardMaterial3D).albedo_color = SpellNode.LAVA.lerp(Color(0.12, 0.08, 0.14), t)
	return float(e["age"]) < settings.wall_duration


# --- Recall Tower and Crush: two clicks ---------------------------------------------

## Recall Tower: place a tower where you aim. Cast again to warp to it with
## your speed, which destroys it. It crumbles by itself after a while.
func _recall_tower() -> void:
	var at := _target(&"recall_tower")
	if not at.is_finite():
		return
	var spire := BoxMesh.new()
	spire.size = Vector3(0.5, 3.0, 0.5)
	var mesh := _mesh(spire, SpellFx.glow(SpellNode.VOID.lerp(SpellNode.EARTH, 0.4), 0.7))
	mesh.position = Vector3.UP * 1.5
	var node := _place(mesh, at)
	var e := _add(&"recall_tower", _tick_tower, node, {"at": at, "finish": _recall})
	_pending[&"recall_tower"] = e
	placed.emit(&"recall_tower", at)


func _tick_tower(e: Dictionary, _delta: float) -> bool:
	(e["node"] as Node3D).rotation.y = float(e["age"]) * 1.5
	return float(e["age"]) < settings.tower_duration


func _recall(e: Dictionary) -> void:
	var to: Vector3 = e["at"]
	player.recall_to(to + Vector3.UP * 0.02)
	fx.burst_sphere(to + Vector3.UP * 1.5, SpellNode.VOID, 0.5, 2.5, 0.4)
	e["over"] = true
	recalled.emit(to)


## Crush: lift every enemy in the area. Cast again to smash them down; they
## come down on their own after crush_hold.
func _crush() -> void:
	var at := _target(&"crush")
	if not at.is_finite():
		return
	var r := settings.crush_radius * mods.area(&"crush")
	var lifted := PackedInt32Array()
	if swarm:
		lifted = swarm.query_sphere(at + Vector3.UP * 0.5, r)
		for i in lifted:
			swarm.lift(i, settings.crush_height)
	var e := _add(&"crush", _tick_crush, _pool(at, r, Color(SpellNode.VOID, 0.25)), {"at": at, "finish": _smash})
	_pending[&"crush"] = e
	crush_lifted.emit(lifted.size())
	placed.emit(&"crush", at)


func _tick_crush(e: Dictionary, _delta: float) -> bool:
	if float(e["age"]) >= settings.crush_hold:
		_smash(e)
	return true


## Every lifted enemy drops onto the floor under it, hurting itself and
## everything it lands on.
func _smash(e: Dictionary) -> void:
	e["over"] = true
	var hits := 0
	if swarm:
		var power := mods.power(&"crush")
		for at in swarm.smash():
			hits += _hit_sphere(&"crush", at + Vector3.UP * 0.4, settings.crush_splash, settings.crush_damage * power, 3.0, 0.0)
			fx.burst_ring(at + Vector3.UP * 0.08, SpellNode.VOID, 0.2, settings.crush_splash, 0.3)
	_shake_near(e["at"], 0.4)
	crush_smashed.emit(hits)


# --- Decoy, From the Depths, Mirror Burst: something appears, then goes off ---------

## Decoy: a still copy of you that enemies chase, until it explodes.
func _decoy() -> void:
	var at := player.global_position
	var mat := _flat_material(Color(1.0, 0.75, 0.5, 0.6))
	var body := CapsuleMesh.new()
	body.radius = 0.35
	body.height = 1.6
	var torso := _mesh(body, mat)
	torso.position = Vector3.UP * 0.8
	var node := _place(torso, at)
	if swarm:
		swarm.set_decoy(node, settings.decoy_time)
	_add(&"decoy", _tick_decoy, node, {"at": at, "radius": settings.decoy_radius * mods.area(&"decoy"), "mat": mat})
	placed.emit(&"decoy", at)


func _tick_decoy(e: Dictionary, _delta: float) -> bool:
	var age := float(e["age"])
	(e["mat"] as StandardMaterial3D).albedo_color.a = 0.5 + 0.2 * sin(age * (8.0 + age * 6.0))
	if age < settings.decoy_time:
		return true
	combat._explode(&"decoy", (e["at"] as Vector3) + Vector3.UP * 0.8, float(e["radius"]), settings.decoy_damage, 10.0, 4.0, SpellNode.FIRE)
	return false


## From the Depths: after a short delay a leviathan rises where you aimed and
## eats every enemy there; you get a burst of top speed when it rises.
func _from_the_depths() -> void:
	var at := _target(&"from_the_depths")
	if not at.is_finite():
		return
	var r := settings.depths_radius * mods.area(&"from_the_depths")
	var node := _pool(at, r, Color(DEEP, 0.6))
	var jaw := CylinderMesh.new()
	jaw.top_radius = r * 0.3
	jaw.bottom_radius = r * 0.9
	jaw.height = 6.0
	var beast := _mesh(jaw, _flat_material(DEEP.darkened(0.3)))
	beast.position = Vector3.DOWN * 3.5
	node.add_child(beast)
	_add(&"from_the_depths", _tick_depths, node, {"at": at, "radius": r, "beast": beast, "risen": false})
	placed.emit(&"from_the_depths", at)


func _tick_depths(e: Dictionary, _delta: float) -> bool:
	var age := float(e["age"])
	var beast: Node3D = e["beast"]
	if age < settings.depths_delay:
		return true
	if not bool(e["risen"]):
		e["risen"] = true
		_eat(e["at"], float(e["radius"]))
	# Up out of the ground, then back down.
	var t := (age - settings.depths_delay) / 0.9
	beast.position.y = lerpf(-3.5, 2.0, sin(clampf(t, 0.0, 1.0) * PI))
	return t < 1.0


func _eat(at: Vector3, r: float) -> void:
	var eaten := PackedInt32Array()
	if swarm:
		eaten = swarm.query_sphere(at + Vector3.UP * 0.5, r)
		_hurt_each(&"from_the_depths", eaten, EAT_DAMAGE)
	player.boost_speed(settings.depths_boost, settings.depths_boost_time)
	fx.burst_sphere(at + Vector3.UP, DEEP.lightened(0.4), 0.5, r * 1.2, 0.5)
	_shake_near(at, 0.4)
	depths_rose.emit(at, eaten.size())


## Mirror Burst: a panel appears in front of you, then bursts from both
## sides: enemies on either side are hurt and thrown away from it, and it
## pushes you back too if you are close.
func _mirror_burst() -> void:
	var fwd := player.forward_dir()
	var center := player.global_position + fwd * settings.mirror_distance + Vector3.UP * settings.mirror_height * 0.5
	var pane := BoxMesh.new()
	pane.size = Vector3(settings.mirror_width, settings.mirror_height, 0.08)
	var mesh := _mesh(pane, SpellFx.glow(SpellNode.SUN.lightened(0.3), 0.5))
	var node := Node3D.new()
	node.add_child(mesh)
	add_child(node)
	node.global_transform = Transform3D(Basis(fwd.cross(Vector3.UP), Vector3.UP, -fwd), center)
	node.reset_physics_interpolation()
	_add(&"mirror_burst", _tick_mirror, node, {"center": center, "normal": fwd, "area": mods.area(&"mirror_burst")})
	placed.emit(&"mirror_burst", center)


func _tick_mirror(e: Dictionary, _delta: float) -> bool:
	if float(e["age"]) < settings.mirror_delay:
		return true
	var center: Vector3 = e["center"]
	var n: Vector3 = e["normal"]
	var reach := settings.mirror_reach * float(e["area"])
	if swarm:
		var hits := _in_front_or_behind(center, n, reach)
		for i in hits:
			var side := 1.0 if (swarm.body_of(i) - center).dot(n) >= 0.0 else -1.0
			swarm.knock(i, n * side * settings.mirror_knockback + Vector3.UP * 3.0)
		_hurt_each(&"mirror_burst", hits, settings.mirror_damage * mods.power(&"mirror_burst"))
	var flat := Vector3(player.global_position.x - center.x, 0.0, player.global_position.z - center.z)
	if flat.length() <= settings.mirror_self_range:
		var away := flat.normalized() if flat.length() > 0.1 else -n
		player.push(away * settings.mirror_self_push + Vector3.UP * 3.0)
	fx.burst_sphere(center + n * reach * 0.5, SpellNode.SUN, 0.3, reach * 0.5, 0.3)
	fx.burst_sphere(center - n * reach * 0.5, SpellNode.SUN, 0.3, reach * 0.5, 0.3)
	_flash(center, SpellNode.SUN, 6.0, 0.3)
	return false


## Enemies within `reach` of the panel's face (on either side) and within
## its width.
func _in_front_or_behind(center: Vector3, n: Vector3, reach: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var side := n.cross(Vector3.UP)
	var half := settings.mirror_width * 0.5 + 0.5
	for i in swarm.query_sphere(center, reach + half):
		var d := swarm.body_of(i) - center
		if absf(d.dot(n)) <= reach and absf(d.dot(side)) <= half:
			out.append(i)
	return out


# --- On you: Eruption, Firestorm, Steam Vent, Void Form -----------------------------

## Eruption: after a long countdown, a huge blast goes off from wherever you
## are.
func _eruption() -> void:
	var ring := _mesh(_torus(0.9, 1.0), SpellFx.glow(SpellNode.LAVA, 0.6))
	var node := _place(ring, player.global_position)
	_add(&"eruption", _tick_eruption, node, {"radius": settings.eruption_radius * mods.area(&"eruption")})
	placed.emit(&"eruption", player.global_position)


func _tick_eruption(e: Dictionary, _delta: float) -> bool:
	var node: Node3D = e["node"]
	var left := settings.eruption_delay - float(e["age"])
	var r := float(e["radius"])
	node.global_position = player.global_position + Vector3.UP * 0.1
	# Closes in on you as it counts down, pulsing faster.
	var k := clampf(left / settings.eruption_delay, 0.0, 1.0)
	node.scale = Vector3(r, 1.0, r) * (0.15 + 0.85 * k) * (1.0 + 0.05 * sin(float(e["age"]) * (4.0 + 20.0 * (1.0 - k))))
	if left > 0.0:
		return true
	combat._explode(&"eruption", _body(), r, settings.eruption_damage, settings.eruption_knockback, 8.0, SpellNode.LAVA)
	return false


## Firestorm: burns every enemy around you for a while, harder the faster
## you move.
func _firestorm() -> void:
	var r := settings.firestorm_radius * mods.area(&"firestorm")
	var ring := _mesh(_torus(0.9, 1.0), SpellFx.glow(SpellNode.FIRE, 0.6))
	ring.scale = Vector3(r, 1.0, r)
	var node := _place(ring, player.global_position)
	_add(&"firestorm", _tick_firestorm, node, {"radius": r})
	placed.emit(&"firestorm", player.global_position)


func _tick_firestorm(e: Dictionary, delta: float) -> bool:
	var r := float(e["radius"])
	(e["node"] as Node3D).global_position = player.global_position + Vector3.UP * 0.1
	var dps := settings.firestorm_dps + settings.firestorm_dps_per_speed * player.velocity.length()
	_burn(&"firestorm", _body(), r, dps * mods.power(&"firestorm"), delta)
	if _rng.randf() < delta * 25.0:
		var a := _rng.randf() * TAU
		fx.burst_sphere(player.global_position + Vector3(cos(a) * r, _rng.randf_range(0.2, 1.8), sin(a) * r),
			SpellNode.FIRE, 0.2, 0.6, 0.3)
	return float(e["age"]) < settings.firestorm_duration


## Steam Vent: six jets of steam out from you toward the corners of a
## hexagon (one straight ahead as you cast it), for a while. They move with
## you, keeping that heading; enemies in them are scalded and pushed out.
func _steam_vent() -> void:
	var node := Node3D.new()
	add_child(node)
	_add(&"steam_vent", _tick_vent, node, {"forward": player.forward_dir(), "puff": 0.0,
		"length": settings.vent_length * mods.area(&"steam_vent")})
	placed.emit(&"steam_vent", player.global_position)


func _tick_vent(e: Dictionary, delta: float) -> bool:
	var center := _body()
	var length := float(e["length"])
	var amount := settings.vent_dps * mods.power(&"steam_vent") * delta
	e["puff"] = float(e["puff"]) - delta
	var puff := float(e["puff"]) <= 0.0
	if puff:
		e["puff"] = 0.06
	for k in 6:
		var dir := (e["forward"] as Vector3).rotated(Vector3.UP, TAU * k / 6.0)
		_vent_jet(center, dir, length, amount)
		if puff:
			fx.burst_sphere(center + dir * length * _rng.randf_range(0.2, 1.0), SpellNode.STEAM, 0.2, settings.vent_width, 0.3)
	return float(e["age"]) < settings.vent_duration


func _vent_jet(center: Vector3, dir: Vector3, length: float, amount: float) -> void:
	if swarm == null:
		return
	var hits := swarm.query_segment(center, center + dir * length, settings.vent_width)
	for i in hits:
		swarm.knock(i, dir * settings.vent_push + Vector3.UP * 1.5)
	_hurt_each(&"steam_vent", hits, amount)


## Void Form: ethereal for a while. Enemies can't touch you, and they lose
## track of you and wander.
func _void_form() -> void:
	player.make_ethereal(settings.void_duration)
	if swarm:
		swarm.wander(settings.void_duration)
	fx.burst_sphere(_body(), SpellNode.VOID, 0.5, 2.0, 0.4)
	placed.emit(&"void_form", player.global_position)
