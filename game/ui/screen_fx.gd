class_name ScreenFx
extends ColorRect
## Drives the full-screen speed and blink shader from the camera rig, plus a
## short fade used when you respawn.

var rig: CameraRig

var _fade: ColorRect
var _fade_amount := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://fx/screen_fx.gdshader")
	material = mat
	_fade = ColorRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.06, 0.04, 0.12, 0.0)


func _ready() -> void:
	# The fade sits beside this node (not inside it) so it is not hidden with it.
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_parent().add_child.call_deferred(_fade)


func flash() -> void:
	_fade_amount = 1.0


func _process(delta: float) -> void:
	_fade_amount = maxf(_fade_amount - delta * 2.8, 0.0)
	_fade.color.a = _fade_amount * _fade_amount
	_fade.visible = _fade_amount > 0.0
	if rig == null:
		return
	var speed := rig.speed_amount if GameSettings.speed_lines else 0.0
	var blink := rig.blink_amount
	visible = speed > 0.01 or blink > 0.01
	if visible:
		var mat := material as ShaderMaterial
		mat.set_shader_parameter("speed_amount", speed)
		mat.set_shader_parameter("blink_amount", blink)
		mat.set_shader_parameter("lines_enabled", 1.0 if GameSettings.speed_lines else 0.0)
