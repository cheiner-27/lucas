extends Node
## Swarm benchmark: runs the sandbox arena while the wizard sprints laps, for
## a range of enemy counts, and prints what the swarm costs.
##
##   godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn
##   godot --headless --path game --fixed-fps 120 res://tests/swarm_bench.tscn -- --counts=250,500,1000
##
## Headless runs measure the scripts only (movement, the draw buffer, paths);
## run without --headless to include the GPU (then also watch the fps).

const WARMUP_TICKS := 120
const MEASURE_TICKS := 480

var _counts: Array[int] = [100, 250, 500, 1000, 2000]


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--counts="):
			_counts.clear()
			for part in arg.trim_prefix("--counts=").split(","):
				_counts.append(int(part))
	var main: Node = load("res://arena.tscn").instantiate()
	main.set("show_click_overlay", false)
	add_child(main)
	var swarm: EnemySwarm = main.get_node("Swarm")
	var player: Player = main.get_node("Player")
	var input := ScriptedInput.new()
	player.input_provider = input.next_frame
	input.move = Vector2(0.0, 1.0)
	input.sprint = true
	await get_tree().physics_frame
	print("Each tick is one physics tick and one frame (--fixed-fps 120).")
	print("enemies | movement/tick | draw buffer/frame | path rebuild | whole tick: average | worst | alive")
	for n in _counts:
		swarm.clear()
		swarm.settings.target_count = n
		swarm.spawn_now(n)
		await _run(input, WARMUP_TICKS)
		swarm.reset_stats()
		var total := 0
		var worst := 0
		var last := Time.get_ticks_usec()
		for i in MEASURE_TICKS:
			await _run(input, 1)
			var now := Time.get_ticks_usec()
			total += now - last
			worst = maxi(worst, now - last)
			last = now
		print("%7d | %10.2f ms | %14.2f ms | %9.2f ms | %16.2f ms | %5.2f ms | %d" % [
			n, swarm.average_ms("sim"), swarm.average_ms("draw"), swarm.average_ms("flow"),
			total / 1000.0 / MEASURE_TICKS, worst / 1000.0, swarm.count])
	main.queue_free()
	for i in 3:
		await get_tree().process_frame
	get_tree().quit()


## Steer the wizard round in a wide circle so enemies chase and the flow field
## keeps rebuilding.
func _run(input: ScriptedInput, ticks: int) -> void:
	for i in ticks:
		input.yaw += 0.006
		await get_tree().physics_frame
