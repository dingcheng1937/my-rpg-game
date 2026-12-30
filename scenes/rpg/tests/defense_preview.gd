extends SceneTree
## Run with a graphical driver in the isolated project. Follow an entire
## expedition using the same orders as the automated replay.
const Main = preload("res://scenes/rpg/tactics/journey.tscn")
const Route = preload("res://scenes/rpg/tests/defense_route.gd")
var game
var pictures := {}
var errors := 0


func _initialize() -> void:
	await process_frame
	root.size = Vector2i(1280,720)
	game = Main.instantiate()
	game._muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.cursor = Vector2(320,455)
	game._keyboard(KEY_F5)
	if game.battle.mode!="defense":
		quit(1)
		return
	await _capture("departure")
	game._keyboard(KEY_ESCAPE)
	await _capture("help")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_W)
	await _capture("post")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_F)
	await _capture("supply")
	game._keyboard(KEY_ESCAPE)
	var b = game.battle
	var route := Route.new(false)
	game._choose([0,1,2])
	for i in 3600:
		if b.phase!="fight": break
		route.decide(b)
		game._process(0.25)
		if b.clock>6 and not pictures.has("camp"):
			game._action(["near"])
			await _capture("camp")
		if b.near_cleared and not pictures.has("shop"):
			game._keyboard(KEY_E)
			game._dialog_action(["offer",107])
			await _capture("shop")
			game._keyboard(KEY_ESCAPE)
			game._keyboard(KEY_B)
		if b.wave==3 and b.threat_eta()<9 and not pictures.has("heavy"):
			game._keyboard(KEY_P)
			await _capture("heavy")
			game._keyboard(KEY_P)
		if not b.boss.is_empty() and b.boss.cast=="slam" and not pictures.has("lord"):
			game._action(["boss"])
			await _capture("lord")
	print("Defense preview: ",b.phase," at ",snappedf(b.clock,0.01))
	await _capture("result")
	if b.phase!="won": errors += 1
	game.queue_free()
	await process_frame
	quit(1 if errors else 0)


func _capture(label: String) -> void:
	game._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://.godot/defense-"+label+".png"
	var result := root.get_texture().get_image().save_png(path)
	if result!=OK: errors += 1
	pictures[label] = true
	print(path," ",error_string(result))
