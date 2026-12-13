extends Node3D
## Wires a level together: player, time trial, spell crafting and combat,
## screen effects, HUD, tuning panel and pause menu. Also owns mouse capture.
##
## Two scenes use it: main.tscn (the surf playground time trial) and
## arena.tscn (the combat run: a Swarm node, no rings, and here a health bar
## and a RunDirector taking you through its three stages).
##
## This node always processes so it can unpause; the gameplay nodes under it
## are set to pausable in the scenes.

const TIME_SCALES: Array[float] = [1.0, 0.5, 0.25]
const TRIAL_SCENE := "res://main.tscn"
const SANDBOX_SCENE := "res://arena.tscn"
const RUN_SETTINGS := "res://run/run_default.tres"

## The level root: it holds the Spawn marker and the kill height.
@export var level: Node3D

@onready var player: Player = $Player
@onready var trial: TimeTrial = $TimeTrial
@onready var rig: CameraRig = $Player/CameraRig
## Only in the combat run.
@onready var swarm: EnemySwarm = get_node_or_null("Swarm")

var hud: Hud
var fx: ScreenFx
var tuning: TuningPanel
var pause_menu: PauseMenu
var audio: MovementAudio
var crafter: SpellCrafter
var spell_hud: SpellHud
var spell_fx: SpellFx
var spell_audio: SpellAudio
var combat: SpellCombat
var passives: SpellPassives
var swarm_hud: SwarmHud
## Only in the combat run.
var health: PlayerHealth
var run: RunDirector
var run_hud: RunHud

## Off for recordings and automated runs.
var show_click_overlay := true

var _overlay: Control
var _overlay_title: Label
var _gamepad_mode := false
var _time_scale_index := 0
var _was_captured := false
var _auto_paused_msec := -10000


func _ready() -> void:
	var spawn := level.get_node("Spawn") as Marker3D
	player.set_spawn(spawn.global_transform)
	trial.kill_height = float(level.get_meta("kill_height", -24.0))
	trial.restart()
	if swarm and level.has_method("build_layout"):
		_build_run()
	_build_spells()
	GameSettings.changed.connect(_apply_settings)
	_apply_settings()
	_build_ui()
	# No sound device in headless runs (tests, CI): skip the synth entirely.
	if DisplayServer.get_name() != "headless":
		audio = MovementAudio.new()
		audio.player = player
		audio.rig = rig
		audio.trial = trial
		add_child(audio)
		spell_audio = SpellAudio.new()
		spell_audio.crafter = crafter
		spell_audio.player = player
		spell_audio.combat = combat
		spell_audio.passives = passives
		add_child(spell_audio)
	trial.checkpoint_respawn.connect(fx.flash)
	trial.reset.connect(fx.flash)
	if run:
		run.restart()


func _process(_delta: float) -> void:
	var paused := get_tree().paused
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if (paused or tuning.visible) and captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		captured = false
	elif _was_captured and not captured and show_click_overlay:
		# The mouse was taken away without us asking. In a browser that is
		# Esc, which never reaches the game while the pointer is locked, so
		# treat it the same as the pause key.
		_auto_paused_msec = Time.get_ticks_msec()
		_set_paused(true)
		paused = true
	_was_captured = captured
	_overlay.visible = show_click_overlay and not paused and not tuning.visible and not captured and not _gamepad_mode
	player.input_enabled = not paused and (run == null or run.accepts_input())
	crafter.enabled = not paused and not tuning.visible
	crafter.copy_share = player.spell_settings.copy_share
	player.look_enabled = not crafter.look_locked()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_gamepad_mode = true
	if event.is_action_pressed(&"pause"):
		# Some browsers also deliver the Esc that released the pointer; do not
		# let it undo the pause it just caused.
		if Time.get_ticks_msec() - _auto_paused_msec > 300:
			_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
		return
	if not get_tree().paused:
		_game_input(event)


## Keys and clicks that only work while the game is running.
func _game_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_tuning"):
		tuning.visible = not tuning.visible
		if not tuning.visible:
			_capture()
	elif event.is_action_pressed(&"toggle_help"):
		hud.toggle_help()
	elif event.is_action_pressed(&"toggle_debug"):
		hud.toggle_debug()
		if swarm_hud:
			swarm_hud.visible = hud.show_debug
	elif event.is_action_pressed(&"restart"):
		_restart()
	elif event.is_action_pressed(&"cycle_spell_input"):
		GameSettings.cycle_spell_input()
		spell_hud.show_toast("SPELL INPUT: %s" % SpellCrafter.SCHEME_NAMES[GameSettings.spell_input].to_upper(),
			spell_hud.scheme_hint(), UiTheme.ACCENT, 2.4)
	elif event.is_action_pressed(&"cycle_spell_loadout"):
		GameSettings.cycle_spell_loadout()
		spell_hud.show_toast("SPELL SLOTS: %s" % SpellCrafter.LOADOUT_NAMES[GameSettings.spell_loadout].to_upper(),
			spell_hud.loadout_hint(), UiTheme.ACCENT, 2.4)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		_time_scale_index = (_time_scale_index + 1) % TIME_SCALES.size()
		Engine.time_scale = TIME_SCALES[_time_scale_index]
		hud.set_time_scale_note(Engine.time_scale)
	elif event is InputEventMouseButton and event.pressed and not tuning.visible:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			get_viewport().set_input_as_handled() # the click that captures is not a cast
		_capture()


func _notification(what: int) -> void:
	# Alt-tab or clicking outside the page while playing pauses the run.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and show_click_overlay and is_node_ready() \
			and not get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_set_paused(true)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	pause_menu.visible = paused
	if paused:
		tuning.visible = false
	else:
		_capture()


## Swap between the surf time trial and the combat run.
func _switch_level() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(TRIAL_SCENE if swarm else SANDBOX_SCENE)


## R and the pause menu: a new run in the combat level, else back to the start.
func _restart() -> void:
	if run:
		run.restart()
	else:
		trial.restart()


func _capture() -> void:
	_gamepad_mode = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_settings() -> void:
	player.sprint_mode = GameSettings.sprint_mode as Player.SprintMode
	crafter.scheme = GameSettings.spell_input
	crafter.loadout = GameSettings.spell_loadout
	crafter.kit = GameSettings.spell_kit


## Health, and the stages of the run. Enemies touching you hurt.
func _build_run() -> void:
	health = PlayerHealth.new()
	health.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(health)
	run = RunDirector.new()
	run.process_mode = Node.PROCESS_MODE_PAUSABLE
	run.settings = load(RUN_SETTINGS)
	run.level = level
	run.player = player
	run.swarm = swarm
	run.trial = trial
	run.health = health
	add_child(run)
	swarm.touched_player.connect(func() -> void:
		if health.damage(swarm.settings.contact_damage):
			fx.hurt(0.55)
			rig.add_trauma(0.3))


func _build_spells() -> void:
	crafter = SpellCrafter.new()
	crafter.process_mode = Node.PROCESS_MODE_PAUSABLE
	# Aimed spells only cast with something in range; the player knows.
	crafter.can_cast = func(spell: Dictionary) -> bool: return player.can_cast_spell(spell["id"])
	crafter.cooldown_for = player.spell_settings.cooldown_for
	add_child(crafter)
	spell_fx = SpellFx.new()
	spell_fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	spell_fx.player = player
	spell_fx.rig = rig
	spell_fx.crafter = crafter
	spell_fx.staff = rig.camera.get_node("Viewmodel") as Viewmodel
	add_child(spell_fx)
	# The player carries out spells with movement logic on its next tick, and
	# keeps the ids of the passives that are on for the ones that change how
	# you move.
	crafter.spell_created.connect(func(spell: Dictionary) -> void:
		if not SpellBook.is_passive(spell):
			player.request_spell(spell["id"]))
	crafter.passives_changed.connect(func(ids: Array[StringName]) -> void: player.passives = ids.duplicate())
	combat = SpellCombat.new()
	combat.process_mode = Node.PROCESS_MODE_PAUSABLE
	combat.player = player
	combat.rig = rig
	combat.fx = spell_fx
	combat.swarm = swarm
	combat.settings = player.spell_settings
	combat.health = health
	add_child(combat)
	crafter.spell_created.connect(combat.cast)
	# Crush and Recall Tower: the second click finishes them, and their
	# cooldown starts when they are over.
	crafter.is_pending = combat.is_pending
	combat.areas.two_click_ended.connect(crafter.two_click_ended)
	passives = SpellPassives.new()
	passives.process_mode = Node.PROCESS_MODE_PAUSABLE
	passives.player = player
	passives.fx = spell_fx
	passives.swarm = swarm
	passives.settings = player.spell_settings
	passives.mods = combat.mods
	passives.health = health
	add_child(passives)
	# Haste: each cast adds a stack, and the stacks cut every cooldown.
	crafter.spell_created.connect(passives.on_cast)
	crafter.cooldown_scale = passives.cooldown_scale
	# Also refreshed every frame in _process; this covers mouse motion that
	# arrives in the same frame the radial opens.
	crafter.menu_toggled.connect(func(_open: bool) -> void: player.look_enabled = not crafter.look_locked())
	(rig.camera.get_node("Viewmodel") as Viewmodel).crafter = crafter


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.theme = UiTheme.make()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)

	fx = ScreenFx.new()
	fx.rig = rig
	ui.add_child(fx)

	hud = Hud.new()
	hud.player = player
	hud.trial = trial
	hud.rig = rig
	ui.add_child(hud)

	spell_hud = SpellHud.new()
	spell_hud.crafter = crafter
	ui.add_child(spell_hud)

	tuning = TuningPanel.new()
	tuning.visible = false
	ui.add_child(tuning)
	tuning.add_page("Movement", player.settings, "res://player/movement_default.tres")
	tuning.add_page("Spells", player.spell_settings, "res://spells/spell_default.tres")
	if swarm:
		tuning.add_page("Enemies", swarm.settings, "res://enemies/enemy_default.tres")
		swarm_hud = SwarmHud.new()
		swarm_hud.swarm = swarm
		swarm_hud.visible = false # F3, with the debug readout
		ui.add_child(swarm_hud)
		ui.move_child(swarm_hud, tuning.get_index())
	if run:
		tuning.add_page("Run", run.settings, RUN_SETTINGS)
		run_hud = RunHud.new()
		run_hud.run = run
		run_hud.health = health
		ui.add_child(run_hud)
		ui.move_child(run_hud, tuning.get_index())

	pause_menu = PauseMenu.new()
	pause_menu.visible = false
	ui.add_child(pause_menu)
	pause_menu.resume_requested.connect(func() -> void: _set_paused(false))
	pause_menu.restart_requested.connect(func() -> void:
		_set_paused(false)
		_restart())
	pause_menu.clear_best_requested.connect(trial.clear_records)
	pause_menu.add_button("Surf time trial" if swarm else "Combat run", _switch_level)

	_overlay = _build_overlay()
	ui.add_child(_overlay)


## "Click to play": browsers only allow mouse capture from a click.
func _build_overlay() -> Control:
	var o := ColorRect.new()
	o.color = Color(0.04, 0.02, 0.1, 0.4)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	o.add_child(box)
	_overlay_title = UiTheme.label("CLICK TO PLAY", 48, UiTheme.ACCENT, 12)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	var slide_key := "C" if OS.has_feature("web") else "Ctrl"
	var sub := UiTheme.label("WASD move   Space jump   Shift sprint   %s slide   E blink\nSpells: see bottom left   F2 spell input   Esc pause and spell kit   F1 tune movement   H help" % slide_key, 20, UiTheme.TEXT, 7)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	o.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_capture()
			o.accept_event())
	return o
