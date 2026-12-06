class_name RunDirector
extends Node
## A first cut of the core loop: three stages back to back on one health bar.
##
##   1 SURVIVE             the arena, stay alive for survive_seconds
##   2 RACE TO THE BOTTOM  the spiral, get out of the bottom (time limit)
##   3 KILL                the arena, kill kill_target enemies
##
## Clearing a stage shows a banner for clear_pause seconds, heals you a
## little and loads the next. Dying (or the race clock running out) ends the
## run; R or the pause menu starts a new one.

signal stage_started(index: int)
signal stage_cleared(index: int)
signal run_failed(reason: String)
signal run_won(time: float)

enum Stage { SURVIVE, RACE, KILL }
enum State { PLAYING, CLEARED, FAILED, WON }

const STAGES: Array[Stage] = [Stage.SURVIVE, Stage.RACE, Stage.KILL]
const TITLES: Array[String] = ["SURVIVE", "RACE TO THE BOTTOM", "KILL"]

var settings: RunSettings
## The arena node (level/arena.gd): it builds both layouts.
var level: Node3D
var player: Player
var swarm: EnemySwarm
var trial: TimeTrial
var health: PlayerHealth

var stage_index := 0
var state := State.PLAYING
## Seconds into this stage, and into the whole run.
var stage_time := 0.0
var run_time := 0.0

var _kills_at_start := 0
var _clear_left := 0.0
## The swarm's navigation for each layout, built once: it takes a moment.
var _navs := {}


func _ready() -> void:
	# After the player and the swarm have moved this tick.
	process_physics_priority = 90
	health.died.connect(func() -> void: _fail("YOU DIED"))


func stage() -> Stage:
	return STAGES[stage_index]


func title() -> String:
	return TITLES[stage_index]


## Kills so far this stage.
func stage_kills() -> int:
	return swarm.kills - _kills_at_start


## Seconds left on the stage clock: the survive timer or the race limit
## (-1 if this stage has none).
func time_left() -> float:
	match stage():
		Stage.SURVIVE:
			return maxf(settings.survive_seconds - stage_time, 0.0)
		Stage.RACE:
			return maxf(settings.race_time_limit - stage_time, 0.0) if settings.race_time_limit > 0.0 else -1.0
	return -1.0


## False once the run is over (dead, out of time or won): the player stops.
func accepts_input() -> bool:
	return state == State.PLAYING or state == State.CLEARED


## A new run from stage 1 at full health.
func restart() -> void:
	if _navs.is_empty():
		_build_navs()
	health.max_health = settings.max_health
	health.invulnerability = settings.hit_invulnerability
	health.reset()
	run_time = 0.0
	_start_stage(0)


func _physics_process(delta: float) -> void:
	match state:
		State.PLAYING:
			stage_time += delta
			run_time += delta
			_check_goal()
		State.CLEARED:
			_clear_left -= delta
			if _clear_left <= 0.0:
				_start_stage(stage_index + 1)


func _check_goal() -> void:
	match stage():
		Stage.SURVIVE:
			if stage_time >= settings.survive_seconds:
				_clear()
		Stage.RACE:
			if level.call("in_exit", player.global_position):
				_clear()
			elif settings.race_time_limit > 0.0 and stage_time >= settings.race_time_limit:
				_fail("OUT OF TIME")
		Stage.KILL:
			if stage_kills() >= settings.kill_target:
				_clear()


func _start_stage(index: int) -> void:
	stage_index = index
	state = State.PLAYING
	stage_time = 0.0
	health.paused = false
	var layout: int = 1 if stage() == Stage.RACE else 0 # arena.gd's Layout
	level.call("build_layout", layout)
	swarm.use_nav(_navs[layout], level.call("walk_bounds"))
	swarm.clear()
	swarm.spawning = true
	swarm.settings.target_count = [settings.survive_enemies, settings.race_enemies, settings.kill_enemies][index]
	swarm.settings.cull_above = settings.race_cull_above if stage() == Stage.RACE else 0.0
	trial.spawn.global_transform = level.call("spawn_transform")
	trial.restart()
	_kills_at_start = swarm.kills
	stage_started.emit(index)


## Build each layout once to work out where enemies can go in it.
func _build_navs() -> void:
	for layout in [1, 0]:
		level.call("build_layout", layout)
		swarm.setup_level(level.call("walk_bounds"), level.get("geometry"), level.call("nav_cell"))
		_navs[layout] = swarm.nav


func _clear() -> void:
	if stage_index == STAGES.size() - 1:
		state = State.WON
		_stop()
		run_won.emit(run_time)
		return
	state = State.CLEARED
	_clear_left = settings.clear_pause
	_stop()
	health.heal(settings.heal_between_stages)
	stage_cleared.emit(stage_index)


func _fail(reason: String) -> void:
	if state != State.PLAYING:
		return
	state = State.FAILED
	swarm.spawning = false
	health.paused = true
	run_failed.emit(reason)


## Stage over: the swarm goes up in smoke and nothing can hurt you.
func _stop() -> void:
	swarm.spawning = false
	swarm.clear(true)
	health.paused = true
