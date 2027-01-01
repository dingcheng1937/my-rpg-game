extends SceneTree
## Deterministic UI gallery. Keep screenshots in the disposable project's
## import cache and never touch the player's record.
const Game = preload("res://scenes/rpg/survival/survival.tscn")
var game
var failed := false


func _initialize() -> void:
	await process_frame
	game = Game.instantiate()
	game.departure_roles.assign(game.Survival.EXPEDITION)
	game.record_path = ""
	game.seed_override = 18
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	var b = game.battle
	await _shot("start")
	game._keyboard(KEY_ENTER)
	await _shot("battle")
	game.cursor = game.hud._member(1,3).get_center()
	game._render(0)
	await _shot("stats")
	game.cursor = game.VIEW.get_center()
	game._keyboard(KEY_J)
	await _shot("rest")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_F2)
	game._render(0)
	await _shot("raze")
	game._keyboard(KEY_F3)
	game.cursor = b.enemies.front().pos+game.field.position
	game._keyboard(KEY_Q)
	game._render(0)
	await _shot("aim")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_ESCAPE)
	await _shot("help")
	game._action(["bindings"])
	await _shot("bindings")
	game._keyboard(KEY_ESCAPE)
	game._keyboard(KEY_ESCAPE)
	game._action(["team"])
	for u in b.squads.front().members.duplicate():
		game._issue("attack",u.pos,u.id)
		for t in 160:
			game._process(0.10)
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
	var shop = game.gear.forge
	shop._act(Vector2i(shop.BUY_ITEM,0))
	game.gear.queue_redraw()
	await _shot("purchase")
	shop._act(Vector2i(shop.CANCEL,0))
	shop._choose(107)
	game.gear.queue_redraw()
	await _shot("recipe")
	game.gear._finish()
	if not b.chests.is_empty():
		b.hero.pos = b.chests.front().pos
		game._keyboard(KEY_F)
		await _shot("chest")
		_key(KEY_1)
	b.clock = b.next_boss_at-9.5
	game._process(1.2)
	b.hero.build.claim(83,5)
	_key(KEY_M)
	game._process(0.1)
	await _shot("incoming")
	b.clock = b.next_boss_at
	game._process(0.1)
	await _shot("arrived")
	var hunt: Dictionary = b.squads.back()
	var priest: Dictionary = hunt.members[2]
	priest.pos = b.hero.pos+Vector2(175,-6)
	hunt.members[0].pos = priest.pos+Vector2(110,72)
	hunt.members[0].hp *= 0.48
	priest.victim = b.hero.id
	b.EnemyAI.begin(b.current(),priest,hunt,hunt.members[0],"heal")
	game._render(0)
	await _shot("healer")
	game.cursor = game.hud._hunt_box(0).get_center()
	game._render(0)
	await _shot("captain")
	var free: int = b.hero.build.gear.find(-1)
	b.hero.build.claim(104,free)
	b.current().sync_stats()
	game.cursor = priest.pos+game.field.position-Vector2(0,24)
	game._prime(free+4)
	game._render(0)
	await _shot("staff")
	game._keyboard(KEY_ESCAPE)
	b.actors[0].deal(hunt.members[0],99999,"pure")
	b._sweep()
	if priest.cast=="heal": b._advance_threat(priest,b.DT)
	b.clock = b.next_boss_at
	b._schedule()
	game._render(0)
	await _shot("remnant")
	b.growth.pending.clear()
	b.growth.choices.clear()
	b.party[2].hp = 0
	b._check_party()
	b.rescues = 1
	game._check_events()
	await _shot("rescue")
	_key(KEY_3)
	for h in b.party: h.hp = 0
	game._process(0.05)
	await _shot("report")
	game.start_run("survival",3)
	game._keyboard(KEY_ENTER)
	b = game.battle
	for i in 2:
		var h: Dictionary = b.party[i]
		h.build.claim(124 if i==0 else 115,0)
		b.actors[i].sync_stats()
		h.mp = h.max_mp
		b.command_for(h,"item_0",h.pos)
	game._process(0.15)
	game._action(["team"])
	game._keyboard(KEY_P)
	game._issue("move",b.SPAWN+Vector2(315,168))
	game._render(0)
	await _shot("formation")
	game._choose([b.item_effects.summons[2].party_index])
	game._render(0)
	await _shot("scout")
	game.start_run("survival",1)
	await _shot("solo")
	game.unlocked = true
	game._keyboard(KEY_6)
	game._keyboard(KEY_TAB)
	await _shot("six")
	game._keyboard(KEY_ENTER)
	game._keyboard(KEY_F6)
	b = game.battle
	game._process(b.DT)
	await _shot("six-battle")
	game._keyboard(KEY_K)
	await _shot("six-library")
	game._keyboard(KEY_K)
	game._keyboard(KEY_G)
	await _shot("six-shop")
	_key(KEY_G)
	b.growth.pending.append(2)
	b.growth.deal(b.party)
	game._check_events()
	game._keyboard(KEY_1)
	await _shot("six-learn")
	game._keyboard(KEY_6)
	b.party[5].hp = 0
	b._check_party()
	b.rescues = 1
	game._check_events()
	await _shot("six-rescue")
	game._keyboard(KEY_6)
	for h in b.party: h.hp = 0
	game._process(0.05)
	await _shot("six-report")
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
