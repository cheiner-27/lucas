class_name SpellPassives
extends Node3D
## What each passive does in the world while it is on (several can be on at
## once with the hotbar):
## - Radiant Aura burns enemies near you, in a ring that grows with your speed.
## - Kindled Souls makes every enemy you kill explode a moment later, so
##   crowds go up in chains.
## - Slipstream's slides knock enemies aside (its slide physics are Player's).
## - Mirage leaves a decoy where each blink starts, and enemies chase the
##   decoy for a while (its extra blink charge is Player's).

signal soul_burst(at: Vector3, hits: int)
signal decoy_spawned(at: Vector3)

const AURA := Color(1.0, 0.62, 0.3)
const SOUL := Color(1.0, 0.42, 0.55)
const SPLASH := Color(0.45, 0.8, 1.0)
const DECOY := Color(0.55, 0.85, 1.0)
## Most kill explosions set off per physics tick, so a huge chain spreads
## over a few ticks instead of landing in one.
const SOULS_PER_TICK := 12

var player: Player
var fx: SpellFx
## Optional: without a swarm only the looks happen.
var swarm: EnemySwarm
var settings: SpellSettings

## Kills waiting to explode. Each: {"at", "wait"}.
var _souls: Array[Dictionary] = []
## Each: {"node", "material", "age"}.
var _decoys: Array[Dictionary] = []
var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _splash := 0.0
var _time := 0.0


func _ready() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 6
	_aura_mat = SpellFx.glow(AURA, 0.55)
	_aura = MeshInstance3D.new()
	_aura.mesh = ring
	_aura.material_override = _aura_mat
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aura.visible = false
	add_child(_aura)
	if swarm:
		swarm.enemy_died.connect(_on_enemy_died)
	player.blink_started.connect(_on_blink_started)


## How far Radiant Aura reaches right now.
func aura_radius() -> float:
	var t := clampf(player.horizontal_velocity().length() / settings.aura_full_speed, 0.0, 1.0)
	return lerpf(settings.aura_radius_still, settings.aura_radius_fast, t)


func _physics_process(delta: float) -> void:
	_time += delta
	if player.has_passive(&"radiant_aura") and swarm:
		swarm.burn(player.global_position + Vector3.UP * 0.6, aura_radius(), settings.aura_dps, delta)
	if player.has_passive(&"slipstream") and player.state == Player.State.SLIDE:
		if swarm:
			swarm.damage_sphere(player.global_position + Vector3.UP * 0.5, settings.slip_radius,
				settings.slip_dps * delta, settings.slip_knockback, 3.0)
		_splash -= delta
		if _splash <= 0.0:
			_splash = 0.06
			fx.burst_sphere(player.global_position + Vector3.UP * 0.15, SPLASH, 0.2, 0.8, 0.3)
	_tick_souls(delta)
	_tick_decoys(delta)


## The aura ring follows the camera's smoothed body, so it moves every frame.
func _process(_delta: float) -> void:
	_aura.visible = player.has_passive(&"radiant_aura")
	if not _aura.visible:
		return
	var r := aura_radius()
	_aura.global_position = player.get_global_transform_interpolated().origin + Vector3.UP * 0.08
	_aura.scale = Vector3(r, 1.0, r) * (1.0 + 0.04 * sin(_time * 9.0))
	_aura_mat.albedo_color.a = 0.4 + 0.15 * sin(_time * 13.0)


func _on_enemy_died(at: Vector3) -> void:
	if player.has_passive(&"kindled_souls"):
		_souls.append({"at": at, "wait": settings.souls_delay})


## Kills explode after souls_delay. An explosion that kills more queues more,
## so chains ripple outward instead of happening all at once.
func _tick_souls(delta: float) -> void:
	var fired := 0
	var i := 0
	while i < _souls.size():
		var s := _souls[i]
		s["wait"] = float(s["wait"]) - delta
		if float(s["wait"]) > 0.0 or fired >= SOULS_PER_TICK:
			i += 1
			continue
		_souls.remove_at(i)
		fired += 1
		var at: Vector3 = s["at"]
		var hits := 0
		if swarm:
			hits = swarm.damage_sphere(at + Vector3.UP * 0.5, settings.souls_radius, settings.souls_damage, 6.0, 3.0)
		fx.burst_sphere(at + Vector3.UP * 0.6, SOUL, 0.2, settings.souls_radius, 0.3)
		soul_burst.emit(at, hits)


func pending_souls() -> int:
	return _souls.size()


## Mirage: a decoy appears where the blink began.
func _on_blink_started(_direction: Vector3) -> void:
	if not player.has_passive(&"mirage"):
		return
	var at := player.global_position
	# See-through but not glowing, so it stands out against a bright sky.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(DECOY, 0.6)
	var node := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.35
	body.height = 1.6
	var torso := MeshInstance3D.new()
	torso.mesh = body
	torso.material_override = mat
	torso.position = Vector3.UP * 0.8
	node.add_child(torso)
	var hat := CylinderMesh.new()
	hat.top_radius = 0.0
	hat.bottom_radius = 0.42
	hat.height = 0.6
	var cone := MeshInstance3D.new()
	cone.mesh = hat
	cone.material_override = mat
	cone.position = Vector3.UP * 1.85
	node.add_child(cone)
	add_child(node)
	node.global_position = at
	node.reset_physics_interpolation()
	_decoys.append({"node": node, "material": mat, "age": 0.0})
	if swarm:
		swarm.set_decoy(node, settings.mirage_decoy_time)
	fx.burst_sphere(at + Vector3.UP * 0.9, DECOY, 0.3, 1.4, 0.3)
	decoy_spawned.emit(at)


func _tick_decoys(delta: float) -> void:
	for i in range(_decoys.size() - 1, -1, -1):
		var d := _decoys[i]
		var age := float(d["age"]) + delta
		d["age"] = age
		var life := settings.mirage_decoy_time
		var mat: StandardMaterial3D = d["material"]
		# Shimmer, then fade over the last fifth.
		mat.albedo_color.a = (0.55 + 0.15 * sin(age * 20.0)) * clampf((life - age) / (life * 0.2), 0.0, 1.0)
		if age >= life:
			fx.burst_sphere((d["node"] as Node3D).global_position + Vector3.UP * 0.9, DECOY, 0.4, 1.0, 0.25)
			(d["node"] as Node).queue_free()
			_decoys.remove_at(i)
