extends SceneTree
## Capture 6 seconds of the live Hunt scene. Encode f0000..f0179 at 30 fps.
const Main = preload("res://scenes/hunt/main.tscn")
const OUT := "res://build/guard-art-qa/clip"
const SIZE := Vector2i(1280,720)


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT)) != OK:
		push_error("Guard capture needs a graphical renderer and a writable output directory")
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	await process_frame
	var game = Main.instantiate()
	game.hero_index = 2
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(18)
	game._act("go")
	var b = game.battle
	var home: Vector2 = b.hero.pos
	var lead: Dictionary = b.squads[0].members[1]
	var rear: Dictionary = b.squads[1].members[1]
	# Isolate two escorts and stagger their arrival. The AI picks its own
	# charge timing and lane. The ranger can only move, stop and shoot.
	b.clock = 15.0
	b._presence_check = 30.0
	b.exploration._reveal(home,780.0)
	for u in b.enemies:
		if b.visible_at(u.pos) and u.id not in [lead.id,rear.id]: u.hp = 0.0
	lead.pos = home + Vector2(270,-51)
	rear.pos = home + Vector2(-84,-159)
	rear.dir = Vector2.DOWN
	rear.next_cast = 30.0
	b.hero.pos = home + Vector2.UP*48
	b._engage(b.squads[0])
	b.move_to(home)
	var warned := false
	var dodged := false
	var counter := false
	for frame in 180:
		match frame:
			16: b.stop()
			51: b.move_to(home+Vector2(27,108))
			90:
				dodged = lead.recovery > 0 and b.hero.hp == b.hero.max_hp
				b.cast_at(0,lead.pos)
				b._engage(b._by_squad[rear.squad_id])
			124: b.move_to(home+Vector2(107,88))
		# Two fixed combat steps per image, independent of PNG write speed.
		b.step(2*b.DT)
		if lead.cast == "rush" and not lead.rushing: warned = true
		if dodged and lead.hp < lead.max_hp and b.hero.cd[0] > 0: counter = true
		game._camera()
		game.field.advance(2*b.DT)
		game.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.get_size() != SIZE or image.save_png(OUT.path_join("f%04d.png" % frame)) != OK:
			push_error("Guard capture failed at frame %d" % frame)
			quit(1)
			return
	print("Guard clip: 180 frames, warning=%s dodge=%s counter=%s" % [warned,dodged,counter])
	game.queue_free()
	await process_frame
	quit(0 if warned and dodged and counter else 1)
