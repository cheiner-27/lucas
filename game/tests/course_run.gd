extends Node
## Runs DemoBot through the whole course on the real main scene.
## Exits with code 0 if it reaches the finish.
##
##   godot --headless --path game --fixed-fps 120 res://tests/course_run.tscn
##
## Pass `-- --record` (with --write-movie) to hide the help panel for footage.


func _ready() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.set("show_click_overlay", false)
	add_child(main)
	var trial: TimeTrial = main.get_node("TimeTrial")
	trial.save_records = false
	var bot := DemoBot.new()
	bot.player = main.get_node("Player")
	bot.trial = trial
	var recording := OS.get_cmdline_user_args().has("--record")
	bot.verbose = not recording
	if recording:
		(main.get("hud") as Hud).show_help = false
	main.add_child(bot)
	bot.done.connect(func(ok: bool, _time: float) -> void:
		await get_tree().create_timer(1.0 if recording else 0.0).timeout
		# Free the scene and let the audio server drop its playbacks first,
		# so headless runs exit without leak warnings.
		main.queue_free()
		for i in 3:
			await get_tree().process_frame
		get_tree().quit(0 if ok else 1))
