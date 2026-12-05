extends SceneTree
## Renders still views of the playground to PNG files, for checking the level
## and look without opening the editor. Needs a display (or Xvfb).
##
##   godot --path game --script res://tools/shots.gd -- --out=/tmp/shots [--only=gate,pit]

const VIEWS := {
	"overview": [Vector3(70.0, 95.0, 120.0), Vector3(-40.0, -8.0, -20.0), 70.0],
	"top": [Vector3(-38.0, 250.0, -20.0), Vector3(-38.0, 0.0, -20.1), 0.0],
	"spawn": [Vector3(0.0, 1.62, 14.0), Vector3(0.0, 1.2, 0.0), 0.0],
	"gate": [Vector3(0.0, 1.62, -8.0), Vector3(0.0, 0.6, -30.0), 0.0],
	"pit": [Vector3(0.0, -5.38, -46.0), Vector3(3.0, -5.0, -70.0), 0.0],
	"canyon": [Vector3(-10.0, -5.38, -80.0), Vector3(-50.0, -6.0, -80.0), 0.0],
	"ledges": [Vector3(-84.0, -8.38, -76.0), Vector3(-84.0, -4.0, -50.0), 0.0],
	"pillars": [Vector3(-84.0, -0.88, -40.0), Vector3(-84.0, -2.5, 0.0), 0.0],
	"blink": [Vector3(-84.0, -0.88, 2.0), Vector3(-84.0, -3.0, 30.0), 0.0],
	"tower": [Vector3(-86.0, -2.38, 25.0), Vector3(-70.0, 0.0, 36.0), 0.0],
	"ramp": [Vector3(-64.0, 5.12, 36.0), Vector3(-30.0, -6.0, 36.0), 0.0],
}


var _out := "user://shots"
var _only: PackedStringArray = []
var _hfov := 100.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_read_args()
	DirAccess.make_dir_recursive_absolute(_out)

	var level: Node3D = load("res://level/playground.tscn").instantiate()
	root.add_child(level)
	var cam := Camera3D.new()
	cam.far = 2000.0
	cam.near = 0.05
	root.add_child(cam)
	cam.current = true
	# Let CSG build its meshes and shaders compile.
	for i in 10:
		await process_frame

	for view_name: String in VIEWS:
		if not _only.is_empty() and not _only.has(view_name):
			continue
		_aim(cam, view_name)
		for i in 4:
			await process_frame
		var img := root.get_texture().get_image()
		var path := _out.path_join(view_name + ".png")
		img.save_png(path)
		print("wrote ", path)
	quit()


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--fov="):
			_hfov = arg.trim_prefix("--fov=").to_float()


## Points the camera for one of the VIEWS.
func _aim(cam: Camera3D, view_name: String) -> void:
	var v: Array = VIEWS[view_name]
	var from: Vector3 = v[0]
	var to: Vector3 = v[1]
	if view_name == "top":
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 190.0
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		var h: float = v[2] if v[2] > 0.0 else _hfov
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(h) * 0.5) * 9.0 / 16.0))
	var up := Vector3.FORWARD if view_name == "top" else Vector3.UP
	cam.global_transform = Transform3D(Basis.looking_at(to - from, up), from)
