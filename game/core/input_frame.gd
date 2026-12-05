class_name InputFrame
extends RefCounted
## One physics tick of player intent.
##
## The movement code reads only this, never the Input singleton. That keeps it
## deterministic for tests, lets bots and replays drive the player, and is the
## shape a networked co-op client would send to the host later.

## x = strafe right, y = forward. Length is at most 1.
var move := Vector2.ZERO
## Look angles in radians. Yaw turns left when positive (Godot convention).
var yaw := 0.0
var pitch := 0.0

var jump_pressed := false
var jump_held := false
var sprint_pressed := false
var sprint_held := false
var crouch_pressed := false
var crouch_held := false
var blink_pressed := false
## A crafted spell cast this tick, by its SpellBook id, or empty.
var spell: StringName = &""


func duplicate_frame() -> InputFrame:
	var f := InputFrame.new()
	f.move = move
	f.yaw = yaw
	f.pitch = pitch
	f.jump_pressed = jump_pressed
	f.jump_held = jump_held
	f.sprint_pressed = sprint_pressed
	f.sprint_held = sprint_held
	f.crouch_pressed = crouch_pressed
	f.crouch_held = crouch_held
	f.blink_pressed = blink_pressed
	f.spell = spell
	return f
