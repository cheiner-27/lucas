class_name SpellCombat
extends SpellNode
## Carries out spells in the world. Here: the attacks that happen at once or
## fly (Fireball, Sunlance, Black Hole, Tidal Wave, Lightning Bolt, Parasite,
## Oil Spray, Air Slash, Dragon Breath, Sand Blast, Sunflare, Poison Cloud),
## Quake's blast when the player releases it, and the parts of movement
## spells that hit things or stay behind: Blast Jump's and Meteor Dive's
## explosions, Steam Jet's scalding exhaust, Stone Spring's pyramid, Burrow's
## burst, Flash Step's cut and Rolling Boulder's ramming (the player does
## the moving). Spells that are placed and last (Meteor, Quicksand, Crush,
## Recall Tower...) are SpellAreas', a child made here; every cast goes
## through cast() to whichever of the two knows it.
##
## Hits go to the EnemySwarm when the level has one; without one the spells
## still show. Every cast first tells SpellMods, so Forge and Ripple apply.

signal fireball_exploded(at: Vector3, hits: int)
signal sunlance_fired(from: Vector3, to: Vector3, hits: int)
signal black_hole_imploded(at: Vector3, hits: int)
signal quake_hit(at: Vector3, radius: float, hits: int)
## Something exploded: Blast Jump, Meteor Dive, Burrow, Meteor, Eruption,
## Decoy, a Parasite's burst...
signal exploded(spell_id: StringName, at: Vector3, hits: int)
signal wave_launched(at: Vector3)
signal wave_broke(at: Vector3)
signal pillar_raised(at: Vector3)
signal flash_cut(from: Vector3, to: Vector3, hits: int)
## Lightning Bolt hit `hits` enemies in a chain.
signal bolt_chained(hits: int)
## A spell that hits in front of you or around you went off (Air Slash,
## Dragon Breath, Sand Blast, Sunflare, Poison Cloud).
signal swept(spell_id: StringName, hits: int)
## A Parasite took hold of an enemy, or Oil Spray splashed.
signal projectile_landed(spell_id: StringName, at: Vector3, hits: int)

const CRYSTAL := Color(0.95, 0.95, 0.55)
const OIL := Color(0.2, 0.16, 0.1)
## Bolts that hit nothing burst after this far.
const BOLT_REACH := 90.0
const PILLAR_RISE := 0.25

## The placed and lasting spells.
var areas: SpellAreas

## Fireball, Lightning Bolt, Parasite and Oil Spray in flight. Each: {"id",
## "node", "dir", "traveled", "speed", "power", "area"}.
var _bolts: Array[Dictionary] = []
## Each: {"node", "ring", "dir", "age", "moving", "power", "area"}.
var _holes: Array[Dictionary] = []
## Each: {"node", "front", "dir", "traveled", "foam", "power", "width"}.
var _waves: Array[Dictionary] = []
## Stone Spring's pyramids. Each: {"body", "shape", "mesh", "height", "age"}.
var _pillars: Array[Dictionary] = []
## Parasites whose host died, waiting to burst on the next tick (bursting
## inside the swarm's removal would shuffle enemies under it).
var _parasite_bursts: Array[Vector3] = []
var _steam_puff := 0.0
var _roll_dust := 0.0
var _rock: Material = load("res://level/materials/rock.tres")
## Spell id to the function that casts it.
var _casts: Dictionary = {}


func _ready() -> void:
	super()
	areas = SpellAreas.new()
	areas.player = player
	areas.rig = rig
	areas.fx = fx
	areas.swarm = swarm
	areas.settings = settings
	areas.mods = mods
	areas.health = health
	areas.combat = self
	add_child(areas)
	_casts = {
		&"fireball": _launch.bind(&"fireball"), &"lightning_bolt": _launch.bind(&"lightning_bolt"),
		&"parasite": _launch.bind(&"parasite"), &"oil_spray": _launch.bind(&"oil_spray"),
		&"sunlance": _sunlance, &"black_hole": _black_hole, &"tidal_wave": _tidal_wave,
		&"air_slash": _air_slash, &"dragon_breath": _dragon_breath, &"sand_blast": _sand_blast,
		&"sunflare": _sunflare, &"poison_cloud": _poison_cloud,
	}
	player.quake_released.connect(_quake)
	player.blast_jumped.connect(func(at: Vector3) -> void:
		var r := settings.blast_radius * mods.area(&"blast_jump")
		_explode(&"blast_jump", at + Vector3.UP * 0.4, r, settings.blast_damage, settings.blast_knockback, 4.0, FIRE))
	player.meteor_landed.connect(func(at: Vector3, _speed: float) -> void:
		var r := settings.meteor_radius * mods.area(&"meteor_dive")
		_explode(&"meteor_dive", at + Vector3.UP * 0.4, r, settings.meteor_damage, settings.meteor_knockback, 6.0, FIRE.lerp(EARTH, 0.4))
		fx.burst_ring(at + Vector3.UP * 0.08, EARTH, 0.5, r * 1.1, 0.4))
	player.burrow_ended.connect(_burrow_burst)
	player.flash_stepped.connect(_flash_cut)
	player.stone_spring_cast.connect(_raise_pyramid)
	if swarm:
		swarm.parasite_burst.connect(func(at: Vector3) -> void: _parasite_bursts.append(at))


## Carry out a cast spell (main.gd connects the crafter's spell_created
## here). A two-click spell waiting for its second click finishes instead.
func cast(spell: Dictionary) -> void:
	var id: StringName = spell["id"]
	if areas.is_pending(id):
		areas.finish(id)
		return
	mods.on_cast(spell)
	if _casts.has(id):
		(_casts[id] as Callable).call()
	else:
		areas.cast(spell)


## For the crafter: is this two-click spell waiting for its second click?
func is_pending(id: StringName) -> bool:
	return areas.is_pending(id)


func _physics_process(delta: float) -> void:
	super(delta)
	if swarm:
		swarm.oil_bonus = settings.oil_bonus
	_tick_bolts(delta)
	_tick_holes(delta)
	_tick_waves(delta)
	_tick_pillars(delta)
	_tick_steam(delta)
	_tick_roll(delta)
	_tick_parasite_bursts()


# --- Bolts: Fireball, Lightning Bolt, Parasite, Oil Spray ----------------------------

const BOLT_COLORS := {
	&"fireball": FIRE, &"lightning_bolt": SUN, &"parasite": POISON, &"oil_spray": OIL,
}


## A bolt from the staff toward whatever is under the crosshair.
func _launch(id: StringName) -> void:
	var aim := _aim()
	var color: Color = BOLT_COLORS[id]
	var node := Node3D.new()
	node.add_child(_mesh(SpellFx.sphere_mesh(0.17), SpellFx.glow(color.lightened(0.6), 1.0)))
	node.add_child(_mesh(SpellFx.sphere_mesh(0.4), SpellFx.glow(color, 0.5)))
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 3.0
	light.omni_range = 6.0
	node.add_child(light)
	add_child(node)
	node.global_position = aim["from"]
	node.reset_physics_interpolation()
	var speeds := {&"fireball": settings.fireball_speed, &"lightning_bolt": settings.bolt_speed,
		&"parasite": settings.parasite_speed, &"oil_spray": settings.oil_speed}
	_bolts.append({"id": id, "node": node, "dir": aim["dir"], "traveled": 0.0, "speed": speeds[id],
		"power": mods.power(id), "area": mods.area(id)})


## Bolts fly straight and stop at the first wall or enemy.
func _tick_bolts(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var b := _bolts[i]
		var node: Node3D = b["node"]
		var dir: Vector3 = b["dir"]
		var from := node.global_position
		var to := from + dir * float(b["speed"]) * delta
		var hit := _ray(from, to)
		var at := Vector3.INF
		var on_enemy := false
		if not hit.is_empty():
			at = hit["position"] - dir * 0.2
		elif swarm and swarm.hit_test(to, 0.35):
			at = to
			on_enemy = true
		elif float(b["traveled"]) > BOLT_REACH:
			at = to
		if at.is_finite():
			_bolt_lands(b, at, on_enemy)
			node.queue_free()
			_bolts.remove_at(i)
		else:
			node.global_position = to
			b["traveled"] = float(b["traveled"]) + from.distance_to(to)


func _bolt_lands(b: Dictionary, at: Vector3, on_enemy: bool) -> void:
	match b["id"]:
		&"fireball":
			_explode_fireball(at, float(b["power"]), float(b["area"]))
		&"oil_spray":
			_splash_oil(at, float(b["area"]))
		&"lightning_bolt":
			_chain_lightning(at, float(b["power"]), on_enemy)
		&"parasite":
			_infest(at, float(b["power"]), on_enemy)


func _explode_fireball(at: Vector3, power: float, area: float) -> void:
	var r := settings.fireball_radius * area
	var hits := _hit_sphere(&"fireball", at, r, settings.fireball_damage * power, settings.fireball_knockback, 3.0)
	fx.burst_sphere(at, FIRE, 0.4, r * 1.05, 0.35)
	fx.burst_sphere(at, FIRE.lightened(0.5), 0.2, r * 0.55, 0.2)
	_flash(at, FIRE, 6.0, 0.3)
	_shake_near(at, 0.25)
	fireball_exploded.emit(at, hits)


## Oil Spray: every enemy in the splash is oiled.
func _splash_oil(at: Vector3, area: float) -> void:
	var r := settings.oil_radius * area
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_sphere(at, r)
		for i in hits:
			swarm.oil(i, settings.oil_time)
	fx.burst_sphere(at, OIL.lightened(0.15), 0.3, r, 0.4)
	fx.burst_ring(at, OIL.lightened(0.3), 0.3, r, 0.5)
	projectile_landed.emit(&"oil_spray", at, hits.size())


## Lightning Bolt: the enemy it hit, then up to bolt_bounces more, each the
## nearest not yet hit within bolt_bounce_range of the last.
func _chain_lightning(at: Vector3, power: float, on_enemy: bool) -> void:
	fx.burst_sphere(at, SUN, 0.2, 1.2, 0.2)
	if not on_enemy or swarm == null:
		bolt_chained.emit(0)
		return
	var chain := PackedInt32Array()
	var i := swarm.nearest_index(at, 1.5)
	var from := at
	while i >= 0 and chain.size() <= settings.bolt_bounces:
		chain.append(i)
		var to := swarm.body_of(i)
		_beam(from, to, SUN.lightened(0.4), 0.05, 0.05, 0.25)
		from = to
		i = swarm.nearest_index(to, settings.bolt_bounce_range, chain)
	_hurt_each(&"lightning_bolt", chain, settings.bolt_damage * power)
	_flash(at, SUN, 4.0, 0.2)
	bolt_chained.emit(chain.size())


## Parasite: the enemy it hit takes heavy damage over time; if it dies while
## the Parasite feeds, it bursts (_tick_parasite_bursts).
func _infest(at: Vector3, power: float, on_enemy: bool) -> void:
	var i := swarm.nearest_index(at, 1.5) if on_enemy and swarm else -1
	if i >= 0:
		swarm.add_dot(i, EnemySwarm.Dot.PARASITE, settings.parasite_dps * power, settings.parasite_time)
	fx.burst_sphere(at, POISON, 0.2, 1.0, 0.25)
	projectile_landed.emit(&"parasite", at, 1 if i >= 0 else 0)


func _tick_parasite_bursts() -> void:
	var bursts := _parasite_bursts
	_parasite_bursts = []
	for at in bursts:
		var r := settings.parasite_burst_radius * mods.area(&"parasite")
		_explode(&"parasite", at + Vector3.UP * 0.5, r, settings.parasite_burst_damage * mods.power(&"parasite"), 8.0, 3.0, POISON)


# --- Sunlance: an instant beam through everything in a line --------------------

func _sunlance() -> void:
	var cam := rig.camera.global_transform
	var from := cam.origin
	var end := from - cam.basis.z * settings.sunlance_range
	var hit := _ray(from, end)
	if not hit.is_empty():
		end = hit["position"]
	var hits := _hit_segment(&"sunlance", from, end, settings.sunlance_width, settings.sunlance_damage * mods.power(&"sunlance"))
	_beam(fx.staff_tip(), end, SUN.lightened(0.3), 0.03, 0.22, 0.3)
	fx.burst_sphere(end, SUN, 0.2, 1.6, 0.25)
	_flash(end, SUN, 5.0, 0.2)
	sunlance_fired.emit(from, end, hits)


# --- Black Hole: a drifting orb that drags enemies in, then implodes ------------

func _black_hole() -> void:
	var aim := _aim()
	var dir: Vector3 = aim["dir"]
	# Keep it near the ground, where the enemies are.
	dir.y = clampf(dir.y, -0.25, 0.2)
	dir = dir.normalized()
	var node := Node3D.new()
	node.add_child(_mesh(SpellFx.sphere_mesh(0.45), _flat_material(Color(0.03, 0.0, 0.07))))
	node.add_child(_mesh(SpellFx.sphere_mesh(0.95), SpellFx.glow(VOID, 0.45)))
	var ring := _mesh(_torus(1.1, 1.3), SpellFx.glow(VOID.lightened(0.3), 0.7))
	node.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = VOID
	light.light_energy = 2.0
	light.omni_range = settings.black_hole_pull_radius
	node.add_child(light)
	add_child(node)
	node.global_position = aim["from"] + dir * 1.0
	node.reset_physics_interpolation()
	_holes.append({"node": node, "ring": ring, "dir": dir, "age": 0.0, "moving": true,
		"power": mods.power(&"black_hole"), "area": mods.area(&"black_hole")})


func _tick_holes(delta: float) -> void:
	for i in range(_holes.size() - 1, -1, -1):
		var h := _holes[i]
		var node: Node3D = h["node"]
		var age := float(h["age"]) + delta
		h["age"] = age
		var pos := node.global_position
		if h["moving"]:
			var dir: Vector3 = h["dir"]
			var to := pos + dir * settings.black_hole_speed * delta
			if _ray(pos, to + dir * 1.0).is_empty() and to.y > 0.6:
				node.global_position = to
				pos = to
			else:
				h["moving"] = false
		var area := float(h["area"])
		if swarm:
			swarm.pull(pos, settings.black_hole_pull_radius * area, settings.black_hole_pull_speed,
				settings.black_hole_dps * float(h["power"]), delta)
		var ring: Node3D = h["ring"]
		ring.rotation = Vector3(age * 1.3, age * 4.0, 0.0)
		node.scale = Vector3.ONE * (1.0 + 0.12 * sin(age * 14.0))
		if age >= settings.black_hole_duration:
			_implode(h, pos)
			node.queue_free()
			_holes.remove_at(i)


func _implode(h: Dictionary, pos: Vector3) -> void:
	var r := settings.black_hole_implode_radius * float(h["area"])
	var hits := _hit_sphere(&"black_hole", pos, r, settings.black_hole_implode_damage * float(h["power"]), 6.0, 4.0)
	fx.burst_sphere(pos, VOID, r, 0.3, 0.25)
	fx.burst_sphere(pos, VOID.lightened(0.4), 0.3, r * 1.2, 0.4)
	_flash(pos, VOID, 7.0, 0.35)
	_shake_near(pos, 0.3)
	black_hole_imploded.emit(pos, hits)


# --- Quake: the blast where the player stood or landed -------------------------

func _quake(at: Vector3, impact_speed: float) -> void:
	var radius := (settings.quake_radius + impact_speed * settings.quake_radius_per_speed) * mods.area(&"quake")
	var hits := _hit_sphere(&"quake", at + Vector3.UP * 0.3, radius, settings.quake_damage * mods.power(&"quake"),
		settings.quake_knockback, settings.quake_lift)
	fx.burst_ring(at + Vector3.UP * 0.08, EARTH, 0.5, radius, 0.45)
	fx.burst_ring(at + Vector3.UP * 0.08, EARTH.lightened(0.4), 0.3, radius * 0.6, 0.3)
	rig.add_trauma(clampf(0.35 + impact_speed / 60.0, 0.0, 0.8))
	quake_hit.emit(at, radius, hits)


# --- Tidal Wave: a wall of water that carries enemies away ----------------------

func _tidal_wave() -> void:
	var dir := player.forward_dir()
	var front := player.global_position + dir * 0.8
	var width := settings.tidal_width * mods.area(&"tidal_wave")
	var node := Node3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(width, 1.5, 0.7)
	# Plain see-through blue rather than glow, which piles up into white.
	var wall := _mesh(body, _flat_material(Color(WATER.darkened(0.1), 0.6)))
	wall.position = Vector3(0.0, 0.75, 0.35)
	node.add_child(wall)
	# A rolling crest along the top.
	var crest := CapsuleMesh.new()
	crest.radius = 0.45
	crest.height = width + 0.9
	var curl := _mesh(crest, _flat_material(Color(WATER.lightened(0.45), 0.8)))
	curl.rotation = Vector3(0.0, 0.0, PI * 0.5)
	curl.position = Vector3(0.0, 1.55, 0.1)
	node.add_child(curl)
	add_child(node)
	node.global_transform = Transform3D(Basis(dir.cross(Vector3.UP), Vector3.UP, -dir), front)
	node.reset_physics_interpolation()
	_waves.append({"node": node, "front": front, "dir": dir, "traveled": 0.0, "foam": 0.0,
		"power": mods.power(&"tidal_wave"), "width": width})
	wave_launched.emit(front)


func _tick_waves(delta: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		var node: Node3D = w["node"]
		var dir: Vector3 = w["dir"]
		var width := float(w["width"])
		var step := settings.tidal_speed * delta
		var front: Vector3 = w["front"] + dir * step
		w["traveled"] = float(w["traveled"]) + step
		var chest := front + Vector3.UP * 1.0
		if float(w["traveled"]) >= settings.tidal_range or not _ray(chest - dir * step, chest + dir * 0.5).is_empty():
			fx.burst_sphere(chest, WATER.lightened(0.3), 0.6, width * 0.5, 0.4)
			wave_broke.emit(front)
			node.queue_free()
			_waves.remove_at(i)
			continue
		w["front"] = front
		node.global_position = front
		if swarm:
			swarm.sweep(front, dir, width * 0.5, 1.8, settings.tidal_push, 2.5, settings.tidal_dps * float(w["power"]), delta)
		_foam(w, front, dir, width, delta)


func _foam(w: Dictionary, front: Vector3, dir: Vector3, width: float, delta: float) -> void:
	w["foam"] = float(w["foam"]) - delta
	if float(w["foam"]) <= 0.0:
		w["foam"] = 0.05
		var side := dir.cross(Vector3.UP) * randf_range(-0.5, 0.5) * width
		fx.burst_sphere(front + side + Vector3.UP * 1.5, WATER.lightened(0.7), 0.2, 0.7, 0.3)


# --- In front of you or around you, at once --------------------------------------

## Where cones start, and the way you face (flat).
func _cone_origin() -> Vector3:
	return player.global_position + Vector3.UP * 0.9


## Air Slash: heavy damage to every enemy in an arc in front of you.
func _air_slash() -> void:
	var reach := settings.slash_range * mods.area(&"air_slash")
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_cone(_cone_origin(), player.forward_dir(), reach, settings.slash_angle * 0.5)
		_knock_away(hits, player.global_position, settings.slash_knockback, 2.0)
		_hurt_each(&"air_slash", hits, settings.slash_damage * mods.power(&"air_slash"))
	_show_arc(reach, settings.slash_angle, FLASH, 0.12)
	swept.emit(&"air_slash", hits.size())


## Dragon Breath: every enemy in the cone is set ablaze.
func _dragon_breath() -> void:
	var reach := settings.breath_range * mods.area(&"dragon_breath")
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_cone(_cone_origin(), player.look_direction(), reach, settings.breath_angle * 0.5)
		for i in hits:
			swarm.add_dot(i, EnemySwarm.Dot.BURN, settings.breath_dps * mods.power(&"dragon_breath"), settings.breath_burn_time)
	_show_arc(reach, settings.breath_angle, FIRE, 0.35)
	swept.emit(&"dragon_breath", hits.size())


## Sand Blast: damage in an arc in front of you; every enemy hit runs away
## from you for a while.
func _sand_blast() -> void:
	var reach := settings.sandblast_range * mods.area(&"sand_blast")
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_cone(_cone_origin(), player.forward_dir(), reach, settings.sandblast_angle * 0.5)
		for i in hits:
			swarm.flee(i, settings.sandblast_flee)
		_hurt_each(&"sand_blast", hits, settings.sandblast_damage * mods.power(&"sand_blast"))
	_show_arc(reach, settings.sandblast_angle, EARTH, 0.3)
	swept.emit(&"sand_blast", hits.size())


## Sunflare: a blinding flash stuns every enemy near you.
func _sunflare() -> void:
	var r := settings.sunflare_radius * mods.area(&"sunflare")
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_sphere(_body(), r)
		for i in hits:
			swarm.stun(i, settings.sunflare_stun)
	fx.burst_sphere(_body(), SUN.lightened(0.5), 0.5, r, 0.3)
	_flash(_body(), SUN, 10.0, 0.4)
	swept.emit(&"sunflare", hits.size())


## Poison Cloud: every enemy near you starts taking damage over time.
func _poison_cloud() -> void:
	var r := settings.poison_radius * mods.area(&"poison_cloud")
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_sphere(_body(), r)
		for i in hits:
			swarm.add_dot(i, EnemySwarm.Dot.POISON, settings.poison_dps * mods.power(&"poison_cloud"), settings.poison_time)
	fx.burst_sphere(_body(), POISON, 0.5, r, 0.5)
	fx.burst_ring(player.global_position + Vector3.UP * 0.1, POISON.darkened(0.2), 0.5, r, 0.6)
	swept.emit(&"poison_cloud", hits.size())


## Puffs along an arc in front of you, the shape of a cone spell.
func _show_arc(reach: float, angle: float, color: Color, size: float) -> void:
	var fwd := player.forward_dir()
	var at := _cone_origin()
	for k in 7:
		var a := deg_to_rad(lerpf(-angle * 0.5, angle * 0.5, k / 6.0))
		var dir := fwd.rotated(Vector3.UP, a)
		fx.burst_sphere(at + dir * reach * 0.7, color, 0.2, maxf(reach * size, 0.6), 0.3)


# --- Movement spells: what they hit and leave behind -----------------------------

## Damage, push and show an explosion. Returns how many enemies it hit.
## `damage` is multiplied by the spell's power (Forge, Steadfast).
func _explode(id: StringName, at: Vector3, radius: float, damage: float, knockback: float, lift: float, color: Color) -> int:
	var hits := _hit_sphere(id, at, radius, damage * mods.power(id), knockback, lift)
	fx.burst_sphere(at, color, 0.4, radius * 1.05, 0.35)
	fx.burst_sphere(at, color.lightened(0.5), 0.2, radius * 0.55, 0.2)
	_flash(at, color, 6.0, 0.3)
	_shake_near(at, 0.3)
	exploded.emit(id, at, hits)
	return hits


## Steam Jet scalds whatever is in its exhaust, under and behind you.
func _tick_steam(delta: float) -> void:
	if player.jet_left <= 0.0:
		return
	var dir := player.look_direction()
	dir.y = maxf(dir.y, -0.3)
	var exhaust := player.global_position + Vector3.UP * 0.6 - dir.normalized() * 1.2
	_burn(&"steam_jet", exhaust, settings.steam_radius, settings.steam_dps * mods.power(&"steam_jet"), delta)
	_steam_puff -= delta
	if _steam_puff <= 0.0:
		_steam_puff = 0.04
		fx.burst_sphere(exhaust + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)),
			STEAM, 0.25, 1.1, 0.4)


## Rolling Boulder: enemies you roll into take damage and are thrown aside,
## out of your way.
func _tick_roll(delta: float) -> void:
	if player.state != Player.State.ROLL:
		return
	var center := _body()
	var r := settings.boulder_radius
	if swarm:
		var hits := swarm.query_sphere(center, r)
		var fwd := player.roll_direction()
		for i in hits:
			var p := swarm.body_of(i)
			var side := Vector3(p.x - center.x, 0.0, p.z - center.z)
			side -= fwd * side.dot(fwd)
			side = side.normalized() if side.length_squared() > 0.001 else fwd.cross(Vector3.UP)
			swarm.shove(i, Vector3(center.x, 0.0, center.z) + side * (r + 0.4) + fwd * 0.5)
			swarm.knock(i, side * settings.boulder_knockback + fwd * player.horizontal_velocity().length() * 0.5 + Vector3.UP * 4.0)
		_hurt_each(&"rolling_boulder", hits, settings.boulder_damage * mods.power(&"rolling_boulder"))
	_roll_dust -= delta
	if _roll_dust <= 0.0:
		_roll_dust = 0.05
		fx.burst_sphere(player.global_position + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)),
			EARTH.darkened(0.2), 0.3, 0.9, 0.35)


func _burrow_burst(at: Vector3) -> void:
	var r := settings.burrow_radius * mods.area(&"burrow")
	var hits := _hit_sphere(&"burrow", at + Vector3.UP * 0.4, r, settings.burrow_damage * mods.power(&"burrow"), 6.0, settings.burrow_lift)
	fx.burst_ring(at + Vector3.UP * 0.06, EARTH, 0.3, r, 0.45)
	for k in 6:
		var a := TAU * k / 6.0
		fx.burst_sphere(at + Vector3(cos(a), 0.3, sin(a)) * 1.2, EARTH.darkened(0.2), 0.2, 0.9, 0.5)
	_shake_near(at, 0.3)
	exploded.emit(&"burrow", at, hits)


func _flash_cut(from: Vector3, to: Vector3) -> void:
	var a := from + Vector3.UP * 0.9
	var b := to + Vector3.UP * 0.9
	var hits := _hit_segment(&"flash_step", a, b, settings.flash_width, settings.flash_damage * mods.power(&"flash_step"))
	_beam(a, b, FLASH, 0.15, 0.15, 0.35)
	fx.burst_sphere(b, FLASH, 0.3, 1.5, 0.25)
	flash_cut.emit(from, to, hits)


## Stone Spring: a stone pyramid grows from `base` and stands for a while.
## Its sides are 45 degrees, so you can land on them and slide down. Its
## collision switches on once it has grown, by when you are above it.
func _raise_pyramid(base: Vector3, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Player.WORLD_MASK
	body.collision_mask = 0
	# Corners on the axes, 45 degree faces: each face is `height` out from the
	# middle at the bottom.
	var r := height * sqrt(2.0)
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r),
		Vector3(0, height, 0)])
	shape.shape = hull
	shape.disabled = true
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = r
	cone.height = height
	cone.radial_segments = 4
	cone.rings = 1
	mesh.mesh = cone
	mesh.material_override = _rock
	body.add_child(mesh)
	add_child(body)
	body.global_position = base
	body.reset_physics_interpolation()
	_pillars.append({"body": body, "shape": shape, "mesh": mesh, "height": height, "age": 0.0})
	_set_pillar_rise(_pillars.back(), 0.02)
	fx.burst_ring(base + Vector3.UP * 0.06, EARTH, 0.4, r + 1.0, 0.4)
	pillar_raised.emit(base)


func _tick_pillars(delta: float) -> void:
	for i in range(_pillars.size() - 1, -1, -1):
		var p := _pillars[i]
		var age := float(p["age"]) + delta
		p["age"] = age
		var life := settings.spring_duration
		var shape: CollisionShape3D = p["shape"]
		if age < PILLAR_RISE:
			_set_pillar_rise(p, 1.0 - pow(1.0 - age / PILLAR_RISE, 2.0))
		elif age < life - PILLAR_RISE:
			_set_pillar_rise(p, 1.0)
			if shape.disabled and not _pillar_holds_player(p):
				shape.set_deferred("disabled", false)
		elif age < life:
			if not shape.disabled:
				shape.set_deferred("disabled", true)
			_set_pillar_rise(p, (life - age) / PILLAR_RISE)
		else:
			(p["body"] as Node).queue_free()
			_pillars.remove_at(i)


func _set_pillar_rise(p: Dictionary, k: float) -> void:
	var mesh: MeshInstance3D = p["mesh"]
	var height := float(p["height"])
	k = maxf(k, 0.02)
	mesh.scale = Vector3(1.0, k, 1.0)
	mesh.position = Vector3.UP * height * k * 0.5


## True while the player's body is inside the pyramid (a launch into a wall
## can leave you there), so its collision waits until you are out.
func _pillar_holds_player(p: Dictionary) -> bool:
	var body: Node3D = p["body"]
	var local := body.global_transform.affine_inverse() * player.global_position
	var height := float(p["height"])
	var r := height * sqrt(2.0)
	var reach := r * (1.0 - clampf(local.y / height, 0.0, 1.0)) + Player.RADIUS * sqrt(2.0)
	return absf(local.x) + absf(local.z) < reach and local.y < height and local.y > -Player.STAND_HEIGHT


func pillar_count() -> int:
	return _pillars.size()


# --- Helpers ---------------------------------------------------------------------

## Where the crosshair points: the staff tip to start from, and the direction
## from it to whatever is under the crosshair, so bolts land where you aim.
func _aim() -> Dictionary:
	var cam := rig.camera.global_transform
	var far := cam.origin - cam.basis.z * 200.0
	var hit := _ray(cam.origin, far)
	var target: Vector3 = hit["position"] if not hit.is_empty() else far
	var from := fx.staff_tip()
	return {"from": from, "dir": (target - from).normalized()}
