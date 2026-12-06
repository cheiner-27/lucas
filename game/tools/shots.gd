extends SceneTree
## Renders still views of the playground to PNG files, for checking the level
## and look without opening the editor. Needs a display (or Xvfb).
##
##   godot --path game --script res://tools/shots.gd -- --out=/tmp/shots [--only=gate,pit]

const VIEWS := {
	"overview": [Vector3(260.0, 260.0, 260.0), Vector3(0.0, 60.0, -220.0), 70.0],
	"top": [Vector3(0.0, 400.0, -250.0), Vector3(0.0, 0.0, -250.1), 0.0],
	"hub": [Vector3(0.0, 101.62, 62.0), Vector3(0.0, 98.0, 0.0), 0.0],
	"practice": [Vector3(10.0, 104.0, 70.0), Vector3(-20.0, 100.0, 30.0), 0.0],
	"ramp": [Vector3(-6.0, 101.62, 4.0), Vector3(0.0, 70.0, -120.0), 0.0],
	"ramp_side": [Vector3(-80.0, 90.0, -60.0), Vector3(0.0, 65.0, -140.0), 0.0],
	"zigzag": [Vector3(300.0, 111.62, 14.0), Vector3(290.0, 60.0, -200.0), 0.0],
	"zigzag_side": [Vector3(420.0, 140.0, -60.0), Vector3(285.0, 50.0, -200.0), 0.0],
	"walls": [Vector3(-300.0, 61.62, 10.0), Vector3(-300.0, 58.0, -60.0), 0.0],
	"walls_top": [Vector3(-340.0, 150.0, -40.0), Vector3(-310.0, 45.0, -150.0), 0.0],
	"lean": [Vector3(-300.0, 55.62, -88.0), Vector3(-326.0, 54.0, -140.0), 0.0],
	"funnel": [Vector3(-326.0, 49.62, -138.0), Vector3(-300.0, 46.0, -200.0), 0.0],
	"drop": [Vector3(0.0, 131.62, -398.0), Vector3(0.0, 80.0, -500.0), 0.0],
	"drop_side": [Vector3(90.0, 120.0, -460.0), Vector3(0.0, 80.0, -500.0), 0.0],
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
		cam.size = 820.0
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		var h: float = v[2] if v[2] > 0.0 else _hfov
		cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(h) * 0.5) * 9.0 / 16.0))
	var up := Vector3.FORWARD if view_name == "top" else Vector3.UP
	cam.global_transform = Transform3D(Basis.looking_at(to - from, up), from)
