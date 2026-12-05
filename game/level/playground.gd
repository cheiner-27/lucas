extends Node3D
## Root of the generated playground (tools/build_level.gd writes the scene).
##
## The web build uses the Compatibility renderer, which lights surfaces in
## direct sun a little hotter than Forward+. Turning the sun down there keeps
## both builds close to one look. The value is absolute, so running it twice
## is harmless.


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 1.0
