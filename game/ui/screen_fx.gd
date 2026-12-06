class_name ScreenFx
extends ColorRect
## Drives the full-screen speed and blink shader from the camera rig, plus a
## short fade used when you respawn and a red edge when you get hurt.

var rig: CameraRig

var _fade: ColorRect
var _fade_amount := 0.0
var _hurt: TextureRect
var _hurt_amount := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://fx/screen_fx.gdshader")
	material = mat
	_fade = ColorRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.06, 0.04, 0.12, 0.0)
	_hurt = TextureRect.new()
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.texture = _vignette()
	_hurt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hurt.stretch_mode = TextureRect.STRETCH_SCALE
	_hurt.visible = false


func _ready() -> void:
	# The fade sits beside this node (not inside it) so it is not hidden with it.
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_parent().add_child.call_deferred(_fade)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_parent().add_child.call_deferred(_hurt)


func flash() -> void:
	_fade_amount = 1.0


## Redden the edges of the screen, more for a bigger `amount` (0 to 1).
func hurt(amount: float) -> void:
	_hurt_amount = clampf(maxf(_hurt_amount, 0.0) + amount, 0.0, 1.0)


## Clear in the middle, red toward the edges.
static func _vignette() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(0.9, 0.05, 0.1, 0.0), Color(0.9, 0.05, 0.1, 0.0), Color(0.85, 0.0, 0.08, 0.9)])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 0.5)
	tex.width = 256
	tex.height = 256
	return tex


func _process(delta: float) -> void:
	_fade_amount = maxf(_fade_amount - delta * 2.8, 0.0)
	_fade.color.a = _fade_amount * _fade_amount
	_fade.visible = _fade_amount > 0.0
	_hurt_amount = maxf(_hurt_amount - delta * 1.8, 0.0)
	_hurt.modulate.a = _hurt_amount
	_hurt.visible = _hurt_amount > 0.0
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
