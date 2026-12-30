extends SceneTree
## Run with --headless for checks, or append -- --preview with a renderer.
## Only this fixture stages the actors. Terrain, HUD, poses and cues are live.
const Main = preload("res://scenes/hunt/main.tscn")
const OUT := "res://build/guard-art-qa"
const SIZE := Vector2i(1280,720)
var game
var checks := 0
var failures := 0
var preview := false


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _initialize() -> void:
	await process_frame
	preview = "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if preview:
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT)) == OK,"QA directory")
		root.mode = Window.MODE_WINDOWED
		root.size = SIZE
		await process_frame
	game = Main.instantiate()
	game.persist = false
	game.muted = true
	game.hero_index = 2
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(18)
	game._act("go")
	var b = game.battle
	var group: Array = b.squads[0].members
	_check(b.phase == "fight" and b.loadout.ranger,"ranger in the wilderness")
	_check(game.field._skin_for(group[0]) == game.field.SKINS.guard,"captain retains original skin")
	_check(game.field._skin_for(b.hero) == game.field.SKINS.hero,"hero skin unchanged")
	for role in ["sniper","caster","boss","healer"]:
		var other: Dictionary = group[1].duplicate()
		other.kind = role
		_check(game.field._skin_for(other) == game.field.SKINS[role],role+" unchanged")
	_check_atlases(group[1])
	await _encounter(b,[group[1],group[2],b.squads[1].members[1]])
	_check_other_modes(group[1])
	game.queue_free()
	await process_frame
	print("Hunt guard art: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check_atlases(guard: Dictionary) -> void:
	var skin: Dictionary = game.field._skin_for(guard)
	_check(skin == game.field.GUARD_SKIN and skin != game.field.SKINS.guard,"ordinary guard only")
	for action in ["idle","attack","walk"]:
		var tex: Texture2D = skin[action]
		var rows := 4 if action == "walk" else 1
		_check(tex.resource_path == "res://Sprites/Hunt/Guard/%s.png" % action.capitalize(),action+" source")
		var image := tex.get_image()
		if image == null or image.get_size() != Vector2i(64,16*rows):
			_check(false,action+" atlas dimensions")
			continue
		if image.is_compressed(): _check(image.decompress() == OK,action+" decompress")
		for col in 4:
			var frames := []
			for row in rows:
				var cell := image.get_region(Rect2i(16*col,16*row,16,16))
				_check(cell.get_used_rect().has_area(),"%s face %d frame %d" % [action,col,row])
				if cell.get_data() not in frames: frames.append(cell.get_data())
			if rows > 1: _check(frames.size() > 1,"moving feet in direction %d" % col)
		var mask: Texture2D = game.field._masks.get(tex)
		_check(mask != null and mask != tex and mask.get_size() == tex.get_size(),action+" silhouette")
		if mask and preview:
			_check(_matches(image,mask.get_image()),action+" white mask follows actor alpha")


func _matches(sheet: Image, mask: Image) -> bool:
	if mask == null or sheet.get_size() != mask.get_size(): return false
	for y in sheet.get_height():
		for x in sheet.get_width():
			var pixel := mask.get_pixel(x,y)
			if sheet.get_pixel(x,y).a > 0:
				if pixel != Color.WHITE: return false
			elif pixel.a > 0: return false
	return true


func _check_other_modes(guard: Dictionary) -> void:
	for path in ["res://scenes/hunt/classic.tscn","res://scenes/adventure/main.tscn"]:
		if not ResourceLoader.exists(path): continue
		var other = load(path).instantiate()
		other.persist = false
		other.muted = true
		root.add_child(other)
		_check(other.field._skin_for(guard) == game.field.SKINS.guard,path+" original guard")
		other.free()


func _frame(label: String, elapsed := 0.0) -> void:
	game.field.advance(elapsed)
	if not preview: return
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == SIZE and image.save_png(OUT.path_join(label+".png")) == OK,label)


func _encounter(b, guards: Array) -> void:
	# Three ordinary escorts in a previously explored clearing. Keep the live fog.
	b.clock = 15.0
	b.exploration._reveal(b.hero.pos,780.0)
	for unit in b.enemies:
		if b.visible_at(unit.pos) and unit not in guards: unit.hp = 0.0
	var offsets := [Vector2(180,-50),Vector2(-205,80),Vector2(16,-154)]
	for i in guards.size():
		var u: Dictionary = guards[i]
		_check(game.field._skin_for(u) == game.field.GUARD_SKIN,"ordinary escort %d" % i)
		u.pos = b.hero.pos + offsets[i]
		u.dir = u.pos.direction_to(b.hero.pos)
	var lead: Dictionary = guards[0]
	var flank: Dictionary = guards[1]
	b.hero.dir = b.hero.pos.direction_to(lead.pos)
	await _frame("idle")
	for i in 4:
		for u in guards: b._walk(u,b.hero.pos,u.speed,0.1)
		await _frame("walk-%d" % i,0.1)
	_check(lead.moving and lead.dir.x < 0 and flank.dir.x > 0 and guards[2].dir.y > 0,"approach from three sides")
	guards[2].dir = Vector2.UP
	await _frame("walk-north",0.1)
	for u in guards:
		u.moving = false
		u.dir = u.pos.direction_to(b.hero.pos)
	var start: Vector2 = lead.pos
	if not b._begin_threat(lead):
		_check(false,"guard starts a clear charge")
		return
	_check(lead.cast == "rush" and is_equal_approx(lead.cast_time,0.95),"0.95s rush warning")
	for tick in 39: b._mob_step(lead,b.DT)
	_check(b.cast_at(0,lead.pos),"ranger draws against charge")
	b._hero_step(0.13)
	await _frame("charge",39*b.DT)
	_check(lead.pos == start and is_equal_approx(lead.cast_left,0.30),"fixed warning lane")
	for tick in 17: b._mob_step(lead,b.DT)
	_check(not lead.rushing and lead.pos == start,"hold through tick 56")
	b._mob_step(lead,b.DT)
	_check(lead.rushing and lead.pos != start,"launch on tick 57 at 60 Hz")
	await _frame("rush",18*b.DT)
	var feet: Vector2 = flank.pos
	b._hit(flank,32.0,false)
	b._tick_actor(flank,0.06)
	await _frame("hit",0.06)
	_check(flank.flash > 0 and flank.hp < flank.max_hp and flank.pos == feet,"flash without moving collision")
	b._tick_actor(flank,0.16)
	_check(flank.flash == 0,"flash expires")
