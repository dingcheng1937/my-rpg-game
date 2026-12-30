extends SceneTree
## Append -- --preview with a graphical renderer to save the same poses as PNGs.
const Main = preload("res://scenes/hunt/main.tscn")
const Book = preload("res://scenes/hunt/skill_book.gd")
const OUT := "res://build/EmberHunt-art-QA"
var game
var checks := 0
var failures := 0
var preview := false


# This view exists only in the QA scene. No player-facing toggle or HUD changes.
class Silhouettes:
	extends "res://scenes/hunt/field.gd"

	func _bar(_unit: Dictionary) -> void:
		pass


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _initialize() -> void:
	await process_frame
	preview = "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if preview:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		await process_frame
	game = Main.instantiate()
	game.persist = false
	game.muted = true
	game.hero_index = 2
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(18)
	_check(game.field.hunt_art and game.loadout.ranger, "ranger renderer active")
	await _frame("ready")
	game._act("go")
	var b = game.battle
	for u in b.enemies:
		u.next_cast = 30.0
		u.timer = 30.0
		u.max_hp = 5000.0
		u.hp = u.max_hp
	b._presence_check = 30.0
	var target: Dictionary = b.enemies[0]
	target.pos = b.hero.pos + Vector2(95,-45)
	var archer = game.field._archer
	for i in 8:
		var dir := Vector2.from_angle(i*TAU/8.0)
		_check(b.cast_at(0,b.hero.pos+dir*150),"turn to draw")
		for turn in 11:
			if b.approach.is_empty(): break
			b.step(b.DT)
		_check(b.hero.dir.dot(dir)>0.999 and b.hero.cast=="q","finished turning to draw")
		b.step(0.13)
		_check(archer.draw_strength(b)>0.6,"draw in progress")
		if i == 1:
			var before := Vector2(b.clock,game.field._time)
			game._act("back")
			game._process(0.15)
			_check(game.screen == "pause" and before == Vector2(b.clock,game.field._time),"pause freezes pose and battle")
			game._act("back")
		await _frame("draw-%d"%i)
		b.stop()
		_check(archer.draw_strength(b)<0 and archer.follow_through(b.clock)==0,"cancel without release")
	b.pursue(target.id)
	for tick in 24:
		if b.shots>0: break
		b.step(b.DT)
	_check(b.shots==1,"release before issuing a move")
	b.move_to(b.hero.pos+Vector2.DOWN*45)
	b.step(0.12)
	_check(archer.follow_through(b.clock)>0 and b.bolts.size()==1 and b.hero.moving,"walk after a released shot")
	await _frame("walk-shot")
	b.stop()
	b.step(0.25)
	_check(archer.follow_through(b.clock)==0,"recovered")
	await _skills(b,target)
	await _threats(b)
	var adventure_path := "res://scenes/adventure/main.gd"
	if ResourceLoader.exists(adventure_path):
		var adventure = load(adventure_path).new()
		adventure._build_views()
		_check(not adventure.field.hunt_art and not adventure.field._archer,"adventure retains its own art")
		adventure.add_child(adventure.field)
		adventure.add_child(adventure.hud)
		adventure.add_child(adventure.field._grove)
		adventure.free()
	game.new_run(18)
	_check(game.field._archer.follow_through(0)==0,"fresh pose on retry")
	game.queue_free()
	await process_frame
	print("Hunt visuals: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _frame(label: String, elapsed := 0.0) -> void:
	game.field.advance(elapsed)
	game.hud.queue_redraw()
	await process_frame
	if preview:
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(OUT.path_join(label+".png")) == OK, label)


func _skills(b, target: Dictionary) -> void:
	var kinds := {Book.ARROW:"pierce",Book.FROST:"frost",Book.STAR:"starshot",Book.VORTEX:"vortex"}
	for id in kinds:
		b.loadout.known[id] = 1
		b.loadout.slots = [-1,-1,id,-1,-1,-1]
		b.loadout.sync_skills()
		b.skill_changed()
		b.hero.mp = b.hero.max_mp
		b.hero.timer = 10.0
		game.field._traces.clear()
		_check(b.cast_at(2,target.pos,target.id),"cast in E")
		for tick in 40:
			if b.hero.cd[2]>0: break
			b.step(b.DT)
		_check(b.hero.cd[2]>0,"turn and release from E")
		_check(game.field._traces.any(func(t): return t.kind == kinds[id]),"distinct "+kinds[id])
		var fired: bool = game.field._archer.follow_through(b.clock)>0
		_check(fired == (id in [Book.ARROW,Book.STAR]),"only arrows release the bow")
		await _frame(kinds[id],0.085)
		b.step(0.3)
		game.field.advance(0.4)


func _threats(b) -> void:
	game.field.advance(1.0)
	for i in 3:
		var u: Dictionary = b.enemies[i]
		u.kind = ["guard","sniper","caster"][i]
		u.pos = b.hero.pos + [Vector2(-130,45),Vector2(190,-80),Vector2(135,95)][i]
		u.stun = 0.0
		u.cast = ["rush","snipe","curse"][i]
		u.cast_time = b.EnemyAI.WINDUP[u.cast]
		u.cast_left = u.cast_time*0.3
		u.dir = u.pos.direction_to(b.hero.pos)
		u.aim = b.hero.pos
		u.rushing = false
	await _frame("threats")
	if preview:
		var clean := Silhouettes.new()
		clean.hunt_art = true
		clean.position = game.field.position
		clean.screen_rect = game.field.screen_rect
		game.add_child(clean)
		clean.bind(b)
		game.field.hide()
		game.hud.hide()
		await _frame("silhouettes")
		clean.free()
		game.field.show()
		game.hud.show()
