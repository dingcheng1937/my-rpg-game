extends SceneTree
## Run with a display driver. Write previews only to the ignored local cache.
const Main = preload("res://scenes/rpg/main.tscn")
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
	await _save("practice")
	game.battle.command("move",game.battle.SPAWN+Vector2(115,-100))
	game.select_member(1)
	game.cursor = game.battle.enemies[0].pos+game.field.position
	game.aim_slot = 0
	game._process(0.36)
	await _save("aim")
	game.start_run("practice",6)
	await _save("six")
	game._toggle_pause()
	game._process(0)
	await _save("help")
	if not "--practice" in OS.get_cmdline_user_args():
		game.start_run("hunt",3)
		await _save("camp")
		var b = game.battle
		b.command("attack",Vector2.ZERO,b.objective.captain_id)
		for i in 250:
			game._process(1.0/60.0)
			if b.objective.members.any(func(u):return u.cast=="rush"): break
		game.select_member(1)
		game._process(0.15)
		await _save("rush")
		for i in 900:
			if b.phase!="fight": break
			if i%60==0:
				for h in b.party:
					if not game.battle.select_member(h.party_index): continue
					b.command("attack",b.objective.home,b.objective.members.front().id)
			game._process(1.0/60.0)
		await _save("result")
		game.start_run("pressure",3)
		for i in 500: game._process(1.0/60.0)
		await _save("wave")
	game.queue_free()
	await process_frame
	quit()

func _save(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var file := "res://.godot/rpg-"+label+".png"
	var error := root.get_texture().get_image().save_png(file)
	print(file, " ", error_string(error))
