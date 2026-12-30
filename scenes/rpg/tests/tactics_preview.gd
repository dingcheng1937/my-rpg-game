extends SceneTree
## Visual regression samples. Use a display driver on the isolated RPG stage.
const Main = preload("res://scenes/rpg/tactics/tactics.tscn")
var game

func _initialize() -> void:
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	game = Main.instantiate()
	game._muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	await _save("camp")
	var b = game.battle
	var enemy: Dictionary = b.objective.members.front()
	game._choose([0,1,2])
	game._control_group(1,true)
	game._issue("attack",enemy.pos,enemy.id)
	for i in 28: game._process(1.0/60.0)
	game._keyboard(KEY_P)
	game.select_member(0)
	game._issue("move",b.SPAWN+Vector2(-130,143))
	game.select_member(1)
	game._issue("cast",enemy.pos)
	game._control_group(1,false)
	await _save("pause")
	game._keyboard(KEY_ESCAPE)
	await _save("help")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_P)
	for i in 600:
		if b.phase != "fight": break
		if i > 0 and i % 60 == 0 and not b.objective.members.is_empty():
			enemy = b.objective.members.front()
			game._issue("attack",enemy.pos,enemy.id)
		game._process(1.0/60.0)
	if b.phase != "won" or b.party[1].fired != 1:
		push_error("Paused sequence did not release exactly one arrow and clear the camp")
		quit(1)
		return
	await _save("result")
	game.start_run("practice",6)
	game._choose(range(6))
	game._keyboard(KEY_P)
	game._issue("move",game.battle.SPAWN+Vector2(360,0))
	game._issue("move",game.battle.SPAWN+Vector2(568,0),-1,true)
	await _save("six")
	game.queue_free()
	await process_frame
	quit()

func _save(label: String) -> void:
	game._process(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var file := "res://.godot/tactics-"+label+".png"
	var error := root.get_texture().get_image().save_png(file)
	print(file," ",error_string(error))
