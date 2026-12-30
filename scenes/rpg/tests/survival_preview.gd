extends SceneTree
## Deterministic UI gallery. Keep screenshots in the disposable project's
## import cache and never touch the player's record.
const Game = preload("res://scenes/rpg/survival/survival.tscn")
var game
var failed := false


func _initialize() -> void:
	await process_frame
	game = Game.instantiate()
	game.record_path = ""
	game.seed_override = 18
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	var b = game.battle
	await _shot("start")
	game._keyboard(KEY_ENTER)
	await _shot("battle")
	game._keyboard(KEY_TAB)
	game.cursor = b.enemies.front().pos+game.field.position
	game._keyboard(KEY_Q)
	game._render(0)
	await _shot("aim")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_ESCAPE)
	await _shot("help")
	game._keyboard(KEY_ESCAPE)
	for u in b.squads.front().members.duplicate():
		game._issue("attack",u.pos,u.id)
		for t in 1100:
			b.step(b.DT)
			if u.hp<=0: break
	game._process(b.DT)
	await _shot("draft")
	game._keyboard(KEY_1)
	await _shot("learn")
	game._keyboard(KEY_2)
	game._keyboard(KEY_K)
	await _shot("library")
	game._keyboard(KEY_K)
	game._keyboard(KEY_B)
	await _shot("bag")
	_key(KEY_C)
	await _shot("forge")
	game.gear._finish()
	if not b.chests.is_empty():
		b.hero.pos = b.chests.front().pos
		game._keyboard(KEY_F)
		await _shot("chest")
		_key(KEY_1)
	for h in b.party: h.hp = 0
	game._process(0.05)
	await _shot("report")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)


func _shot(tag: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://.godot/survival-%s.png" % tag
	if image.save_png(path) != OK: failed = true
	print("Preview ",tag," ",game.panel," ",image.get_size())
