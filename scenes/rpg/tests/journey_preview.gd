extends SceneTree
## Exercise the entire rest route in the rendered tactics scene. No edits to
## HP, inventory, encounter progress or enemy spawns are needed for captures.
const Main = preload("res://scenes/rpg/tactics/journey.tscn")
const DT := 1.0 / 60.0
var game


func _initialize() -> void:
	await process_frame
	root.size = Vector2i(1280,720)
	game = Main.instantiate()
	game._muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.cursor = Vector2(238,484)
	var b = game.battle
	game._choose([0,1,2])
	await _capture("departure")
	game._keyboard(KEY_ESCAPE)
	await _capture("help")
	game._keyboard(KEY_ESCAPE)
	game._issue("attack_move",b.camp_pos)
	for i in 1200:
		game._process(DT)
		if b.reward_available(): break
	if not b.reward_available(): return _failed("first encounter")
	game._keyboard(KEY_E)
	if game.journey_dialog != "reward": return _failed("reward")
	await _capture("mail")
	game._keyboard(KEY_1)
	if b.reward_owner != 0: return _failed("recipient")
	game._keyboard(KEY_G)
	await _capture("goal")
	game._keyboard(KEY_B)
	game._issue("move",b.fire_pos+Vector2(65,0))
	for i in 800:
		game._process(DT)
		if b.rest_blocker().is_empty(): break
	game._keyboard(KEY_F)
	if game.journey_dialog != "rest": return _failed("regroup")
	await _capture("rest")
	game._keyboard(KEY_ENTER)
	if b.rests != 1: return _failed("rest")
	game._issue("attack_move",b.elite_pos)
	var seen := false
	for i in 3600:
		if b.phase != "fight": break
		if b.elite.active and not seen:
			game._keyboard(KEY_G)
			for j in 70: game._process(DT)
			await _capture("elite")
			seen = true
		if i%30 == 0:
			for h in b.party:
				if h.hp > 0 and h.hp < h.max_hp * 0.60: b.command_for(h,"potion")
		game._process(DT)
	if not seen or b.phase != "won": return _failed("elite")
	await _capture("result")
	game.start_run("journey",6)
	game._choose(range(6))
	await _capture("six")
	game.queue_free()
	await process_frame
	quit()


func _failed(label: String) -> void:
	push_error("Journey preview failed: "+label)
	quit(1)


func _capture(label: String) -> void:
	game._process(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://.godot/journey-"+label+".png"
	var status := root.get_texture().get_image().save_png(path)
	if status != OK: _failed(error_string(status))
	print(path," ",error_string(status))
