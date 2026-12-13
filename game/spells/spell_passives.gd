class_name SpellPassives
extends SpellNode
## What each passive does in the world while it is on (several can be on at
## once with the hotbar). The movement passives (Radiant Aura, Body Surf,
## Afterimage, Steadfast) change how you move, in Player; Steadfast's damage
## bonus is SpellMods'. The rest are here:
## - Life Drain hurts enemies near you and heals you for a share of it, up to
##   drain_heal_cap a second.
## - Tornado: every so often a tornado circles you for a while, hurting
##   enemies it touches and throwing them away from you.
## - Diamond Skin: an enemy that reaches you is knocked back and hurt, harder
##   the faster you go, instead of hurting you (the swarm does the knock).
## - Splash Aura: every so often a splash knocks nearby enemies back.
## - Magic Missile: every so often a few homing missiles fly at enemies.
## - Scalding Wake: sprinting leaves puffs of steam that burn enemies.
## - Haste: every spell you cast adds a stack that cuts cooldowns for a
##   while (cooldown_scale, which the crafter reads).

signal tornado_started
signal splashed(hits: int)
signal missiles_fired(count: int)
signal missile_hit(at: Vector3)

const AURA := Color(1.0, 0.62, 0.3)
const DRAIN := Color(0.55, 0.2, 0.9)
const WIND := Color(0.75, 1.0, 0.9)
const SPLASH := Color(0.45, 0.8, 1.0)
const MISSILE := Color(1.0, 0.6, 0.9)

## Each: {"node", "age", "angle"}.
var _tornadoes: Array[Dictionary] = []
## Each: {"node", "dir", "age"}.
var _missiles: Array[Dictionary] = []
## Steam left behind. Each: {"at", "age"}.
var _wake: Array[Dictionary] = []
## When each Haste stack runs out (seconds on _clock).
var _haste: Array[float] = []
var _tornado_wait := 0.0
var _splash_wait := 0.0
var _missile_wait := 0.0
var _wake_gap := 0.0
var _clock := 0.0
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	super()
	_ring_mat = SpellFx.glow(DRAIN, 0.4)
	_ring = _mesh(_torus(0.92, 1.0), _ring_mat)
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring.visible = false
	add_child(_ring)


## main.gd connects the crafter's spell_created here: each cast adds a Haste
## stack while Haste is on.
func on_cast(_spell: Dictionary) -> void:
	if player.has_passive(&"haste"):
		_haste.append(_clock + settings.haste_stack_time)


func haste_stacks() -> int:
	return _haste.size()


## Every cooldown is multiplied by this as it starts.
func cooldown_scale() -> float:
	if not player.has_passive(&"haste"):
		return 1.0
	return 1.0 - minf(_haste.size() * settings.haste_per_cast, settings.haste_max)


func _physics_process(delta: float) -> void:
	super(delta)
	_clock += delta
	while not _haste.is_empty() and _haste[0] <= _clock:
		_haste.pop_front()
	_tick_drain(delta)
	_tick_diamond()
	_tick_tornado(delta)
	_tick_splash(delta)
	_tick_missiles(delta)
	_tick_wake(delta)


## Life Drain's ring follows the camera's smoothed body, so it moves every
## frame.
func _process(_delta: float) -> void:
	_ring.visible = player.has_passive(&"life_drain")
	if not _ring.visible:
		return
	var r := settings.drain_radius
	_ring.global_position = player.get_global_transform_interpolated().origin + Vector3.UP * 0.08
	_ring.scale = Vector3(r, 1.0, r) * (1.0 + 0.03 * sin(_clock * 6.0))


# --- Life Drain ----------------------------------------------------------------------

func _tick_drain(delta: float) -> void:
	if not player.has_passive(&"life_drain") or swarm == null:
		return
	var dps := settings.drain_dps * mods.power(&"life_drain")
	var hits := _burn(&"life_drain", _body(), settings.drain_radius, dps, delta)
	if health and hits > 0:
		health.heal(minf(hits * dps * delta * settings.drain_heal_share, settings.drain_heal_cap * delta))


# --- Diamond Skin --------------------------------------------------------------------

func _tick_diamond() -> void:
	if swarm == null:
		return
	if not player.has_passive(&"diamond_skin"):
		swarm.repel_speed = 0.0
		return
	var speed := player.velocity.length()
	swarm.repel_speed = settings.diamond_knockback
	swarm.repel_damage = (settings.diamond_min_damage + settings.diamond_damage_per_speed * speed) * mods.power(&"diamond_skin")


# --- Tornado -------------------------------------------------------------------------

func _tick_tornado(delta: float) -> void:
	if player.has_passive(&"tornado"):
		_tornado_wait -= delta
		if _tornado_wait <= 0.0:
			_tornado_wait = settings.tornado_interval
			_spawn_tornado()
	for i in range(_tornadoes.size() - 1, -1, -1):
		var t := _tornadoes[i]
		t["age"] = float(t["age"]) + delta
		t["angle"] = float(t["angle"]) + settings.tornado_turns * TAU * delta
		var angle := float(t["angle"])
		var at := player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * settings.tornado_orbit
		var node: Node3D = t["node"]
		node.global_position = at
		node.rotation.y = float(t["age"]) * 9.0
		_tornado_hits(at, delta)
		if float(t["age"]) >= settings.tornado_duration:
			node.queue_free()
			_tornadoes.remove_at(i)


func _spawn_tornado() -> void:
	var node := Node3D.new()
	for k in 4:
		var ring := _mesh(_torus(0.85, 1.0), SpellFx.glow(WIND, 0.5))
		var r := settings.tornado_radius * (0.5 + 0.25 * k)
		ring.scale = Vector3(r, 1.0, r)
		ring.position = Vector3.UP * (0.3 + 0.8 * k)
		node.add_child(ring)
	add_child(node)
	node.global_position = player.global_position
	node.reset_physics_interpolation()
	_tornadoes.append({"node": node, "age": 0.0, "angle": player.look_yaw})
	tornado_started.emit()


func _tornado_hits(at: Vector3, delta: float) -> void:
	if swarm == null:
		return
	var hits := swarm.query_sphere(at + Vector3.UP * 0.6, settings.tornado_radius)
	_knock_away(hits, player.global_position, settings.tornado_push, 4.0)
	_hurt_each(&"tornado", hits, settings.tornado_dps * mods.power(&"tornado") * delta)


func tornado_count() -> int:
	return _tornadoes.size()


# --- Splash Aura ---------------------------------------------------------------------

func _tick_splash(delta: float) -> void:
	if not player.has_passive(&"splash_aura"):
		_splash_wait = 0.0
		return
	_splash_wait -= delta
	if _splash_wait > 0.0:
		return
	_splash_wait = settings.splash_interval
	var hits := PackedInt32Array()
	if swarm:
		hits = swarm.query_sphere(_body(), settings.splash_radius)
		_knock_away(hits, player.global_position, settings.splash_knockback, 3.0)
	fx.burst_ring(player.global_position + Vector3.UP * 0.1, SPLASH, 0.5, settings.splash_radius, 0.4)
	splashed.emit(hits.size())


# --- Magic Missile -------------------------------------------------------------------

func _tick_missiles(delta: float) -> void:
	if player.has_passive(&"magic_missile") and swarm:
		_missile_wait -= delta
		if _missile_wait <= 0.0 and swarm.nearest(_body(), settings.missile_range).is_finite():
			_missile_wait = settings.missile_interval
			_fire_missiles()
	for i in range(_missiles.size() - 1, -1, -1):
		if not _fly_missile(_missiles[i], delta):
			(_missiles[i]["node"] as Node).queue_free()
			_missiles.remove_at(i)


func _fire_missiles() -> void:
	var n := settings.missile_count
	for k in n:
		var node := _place(_mesh(SpellFx.sphere_mesh(0.15), SpellFx.glow(MISSILE, 0.95)), _body() + Vector3.UP * 0.8)
		# Fan out upward first, then home in.
		var dir := Vector3.UP.rotated(Vector3.FORWARD, lerpf(-0.8, 0.8, (k + 0.5) / n)).rotated(Vector3.UP, player.look_yaw)
		_missiles.append({"node": node, "dir": dir, "age": 0.0})
	missiles_fired.emit(n)


## Steer toward the nearest enemy and hit it. False when it is spent.
func _fly_missile(m: Dictionary, delta: float) -> bool:
	var node: Node3D = m["node"]
	m["age"] = float(m["age"]) + delta
	var at := node.global_position
	var target := swarm.nearest(at, settings.missile_range * 1.5) if swarm else Vector3.INF
	var dir: Vector3 = m["dir"]
	if target.is_finite():
		dir = dir.slerp((target - at).normalized(), clampf(settings.missile_turn * delta, 0.0, 1.0)).normalized()
	m["dir"] = dir
	var to := at + dir * settings.missile_speed * delta
	if swarm and swarm.hit_test(to, 0.3):
		_hit_sphere(&"magic_missile", to, 0.9, settings.missile_damage * mods.power(&"magic_missile"))
		fx.burst_sphere(to, MISSILE, 0.1, 0.8, 0.2)
		missile_hit.emit(to)
		return false
	node.global_position = to
	return float(m["age"]) < 4.0 and _ray(at, to).is_empty()


func missile_count() -> int:
	return _missiles.size()


# --- Scalding Wake -------------------------------------------------------------------

func _tick_wake(delta: float) -> void:
	var sprinting := player.sprinting and player.state == Player.State.GROUND
	if player.has_passive(&"scalding_wake") and sprinting:
		_wake_gap += player.horizontal_velocity().length() * delta
		if _wake_gap >= settings.wake_spacing:
			_wake_gap = 0.0
			var at := player.global_position + Vector3.UP * 0.5
			_wake.append({"at": at, "age": 0.0})
			fx.burst_sphere(at, SpellNode.STEAM, 0.3, settings.wake_radius, settings.wake_life)
	for i in range(_wake.size() - 1, -1, -1):
		var w := _wake[i]
		w["age"] = float(w["age"]) + delta
		if float(w["age"]) >= settings.wake_life:
			_wake.remove_at(i)
			continue
		_burn(&"scalding_wake", w["at"], settings.wake_radius, settings.wake_dps * mods.power(&"scalding_wake"), delta)


func wake_count() -> int:
	return _wake.size()
