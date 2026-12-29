extends SceneTree
## Capture at --fixed-fps 10. Each frame contains six normal 1/60 s steps.
const Front = preload("res://scenes/frontline/main.tscn")
const Pilot = preload("res://scenes/frontline/tests/match_pilot.gd")
const FPS := 10


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	var game = Front.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.muted = DisplayServer.get_name() == "headless"
	for frame in FPS*3:
		if frame == FPS: game._action("hero",1)
		game._process(1.0/FPS)
		await process_frame
	var b = game.sim
	var pilot := Pilot.new(b)
	game._action("start")
	var tower_up := true
	for tick in 60 * 1800:
		if b.phase != "fight": break
		# Movie capture can lose desktop focus. Resume before advancing the next tick.
		if game.overlay == "pause": game._toggle("pause")
		pilot.step(b,tick)
		game._process(Pilot.DT)
		if not game.overlay.is_empty():
			push_error("Unexpected pause at %.1fs" % b.clock)
			quit(1)
			return
		if tower_up and b.towers[1].hp <= 0:
			tower_up = false
			print("Tower down at %.1fs" % b.clock)
		if tick % 6 == 5: await process_frame
	for frame in FPS*6:
		game._process(1.0/FPS)
		await process_frame
	var ok: bool = b.phase == "victory" and not tower_up and b.cores[1].hp == 0
	print("Match: %s after %.1fs, level %d, CS %d, items %s" % [b.phase,b.clock,b.hero.level,b.hero.last_hits,b.inventory])
	for voice in game.voices: voice.stop()
	game.queue_free()
	for i in 5: await process_frame
	quit(0 if ok else 1)
