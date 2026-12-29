extends SceneTree
## Render real UI layers, leaving persistent records untouched.
const Main = preload("res://scenes/arena_trial/main.tscn")
var game

func _initialize() -> void:
	call_deferred("_render")

func _snap(name_: String, point := Vector2(993,510)) -> void:
	game.cursor = point
	game.field.aim_point = point
	game.field.hover_id = game.battle.pick(point)
	game.field.aim_slot = game.aim_slot
	game.field.queue_redraw()
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_png("res://build/EmberOath-QA/v2-%s.png"%name_)
	if err != OK: push_error(error_string(err))

func _render() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/EmberOath-QA"))
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	game = Main.instantiate()
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.field.advance(0.2)
	await _snap("ready")
	game._act("gear")
	await _snap("shop")
	game.gear._command("details")
	await _snap("stats")
	game.gear._command("close")
	game.gear._command("close")
	game._act("skill",1)
	game._act("go")
	game.battle.focus(2)
	for frame in 93: game._process(1.0/60)
	await _snap("battle")
	game._act("skill",1)
	await _snap("aim",Vector2(705,209))
	game._act("back")
	game._act("help")
	await _snap("help")
	game._act("back")
	game.new_run()
	game._act("hero")
	await _snap("knight",Vector2(690,485))
	game._act("skill",0)
	game._act("go")
	for frame in 104: game._process(1.0/60)
	game._act("skill",0)
	await _snap("arc",Vector2(586,232))
	game.battle.cast_at(0,Vector2(586,232))
	game.aim_slot = -1
	for frame in 22: game._process(1.0/60)
	await _snap("swing")
	game.new_run()
	for i in range(1,6): game.loadout.reward(i)
	for skill in [3,0,1,2]:
		while game.loadout.can_upgrade(skill): game.loadout.upgrade(skill)
	game.cleared = 5
	game.battle.prepare(6)
	game._act("go")
	game._act("skill",1)
	game.battle.cast_at(1,Vector2(556,237))
	game.aim_slot = -1
	for frame in 16: game._process(1.0/60)
	await _snap("jump")
	for frame in 15: game._process(1.0/60)
	await _snap("land")
	for frame in 28: game._process(1.0/60)
	game._act("skill",3)
	var victim: Dictionary = game.battle.enemies[0]
	assert(victim.hp > 0 and game.aim_slot == 3)
	await _snap("strike",victim.pos - Vector2(0,20))
	var confirmed: bool = game.battle.cast_at(3,victim.pos,victim.id)
	assert(confirmed)
	game.aim_slot = -1
	for frame in 30: game._process(1.0/60)
	await _snap("crush")
	game.new_run()
	game._act("hero")
	for i in range(1,13):
		game.loadout.reward(i)
		for skill in [3,1,0,2]:
			while game.loadout.can_upgrade(skill): game.loadout.upgrade(skill)
	for id in [35,179,30,74,26,85]:
		game.loadout.add_item(id)
		game.loadout.equip(0)
	game.cleared = 12
	game.battle.prepare(13)
	game.field.advance(0.1)
	game.reward_line="第 12 波获胜   +600 金"
	game.drops.assign([44])
	await _snap("late")
	game._act("go")
	game.battle.focus(3)
	for frame in 140: game._process(1.0/60)
	await _snap("snipe")
	game._act("skill",0)
	await _snap("wave",Vector2(538,275))
	game._act("back")
	for frame in 192: game._process(1.0/60)
	await _snap("curse")
	game.loadout.reward(13)
	game.loadout.reward(14)
	for skill in [3,1,0,2]:
		while game.loadout.can_upgrade(skill): game.loadout.upgrade(skill)
	game.cleared = 14
	game.reward_line = "第 14 波获胜   +600 金   Lv.15 → 16"
	game.drops.assign([44])
	game.battle.prepare(15)
	game.field.advance(0.1)
	await _snap("boss")
	game._act("go")
	for u in game.battle.enemies: game.battle._hit(u,10000,true)
	game._process(0.1)
	await _snap("victory")
	game._prepare_next()
	game._act("go")
	game.battle.hero.hp = 0
	game.battle.last_event = "物理狙击造成 180 点伤害"
	game.battle.damage_taken["物理狙击"] = 180.0
	game._process(0.1)
	await _snap("loss")
	game.queue_free()
	await process_frame
	quit()
