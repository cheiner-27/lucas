class_name ScriptedInput
extends RefCounted
## Drives a Player without a keyboard: used by the tests and the demo recorder.
##
## Set the "held" state directly (move, sprint, crouch, look) and call press()
## for one-tick button presses. Hook it up with:
##     player.input_provider = scripted.next_frame

var move := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var sprint := false
var crouch := false
var jump_held := false

var _pending: Dictionary = {}
var _spell: StringName = &""
var _prev_sprint := false
var _prev_crouch := false


## Queue a one-tick press of "jump", "blink", "crouch" or "sprint".
func press(action: StringName) -> void:
	_pending[action] = true


## Queue a crafted spell, by SpellBook id, to cast on the next tick.
func cast(spell_id: StringName) -> void:
	_spell = spell_id


## Turn to face a world-space point (horizontal only).
func face(from: Vector3, to: Vector3) -> void:
	var d := to - from
	yaw = atan2(-d.x, -d.z)


func next_frame(_delta: float) -> InputFrame:
	var f := InputFrame.new()
	f.move = move.limit_length(1.0)
	f.yaw = yaw
	f.pitch = pitch
	f.sprint_held = sprint
	f.crouch_held = crouch
	f.jump_held = jump_held or _pending.has(&"jump")
	f.jump_pressed = _pending.has(&"jump")
	f.blink_pressed = _pending.has(&"blink")
	f.crouch_pressed = _pending.has(&"crouch") or (crouch and not _prev_crouch)
	f.sprint_pressed = _pending.has(&"sprint") or (sprint and not _prev_sprint)
	f.spell = _spell
	_prev_sprint = sprint
	_prev_crouch = crouch
	_pending.clear()
	_spell = &""
	return f
