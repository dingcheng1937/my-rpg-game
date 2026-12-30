extends SceneTree
## Integration, validation and event boundary checks. Use -- --preview with a renderer
## to inspect the actual HUD. Combat-only shortcuts here are separate from playthrough_test.
const Launcher = preload("res://scenes/adventure/main.tscn")
const Scenario = preload("res://scenes/adventure/scenario.gd")
const Battle = preload("res://scenes/adventure/battle.gd")
const Run = preload("res://scenes/adventure/loadout.gd")
const OUT := "res://build/EmberAdventure-QA"
var game
var checks := 0
var failures := 0
var preview := false


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(msg)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	game._input(e)


func _frame(label: String) -> void:
	game.cursor = Vector2(700,485)
	game.hud.queue_redraw()
	await process_frame
	if preview:
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		_check(picture.save_png(OUT.path_join(label+".png")) == OK, "write "+label)


func _test() -> void:
	preview = "--preview" in OS.get_cmdline_user_args()
	if preview:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
	game = Launcher.instantiate()
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	if not game.battle or game.scenarios.size() != 2:
		push_error("Launcher did not load both maps")
		quit(1)
		return
	_check(_invalid_maps(),"invalid map tests completed")
	_check(_changed_map(),"editing a map does not change shared combat rules")
	_check(_objectives(),"route tests completed")
	_check(await _scene(),"live scene tests completed")
	game.queue_free()
	await process_frame
	print("Adventure scenarios: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _invalid_maps() -> bool:
	var map = game.maps[0].instantiate()
	map.required = 5
	map.get_node("ClearSouth").objective_id = "raid"
	map.get_node("DefeatCaptain").target = NodePath("../Missing")
	map.get_node("Summit").lineup = "GG"
	map.get_node("Merchant").position = map.get_node("Grove1").position
	var duplicate = map.get_node("DiscoverShop").duplicate()
	duplicate.objective_id = "trade_again"
	map.add_child(duplicate)
	var errors := "\n".join(Scenario.new().read(map))
	for reason in ["解锁数量","编号为空或重复","重复监听","目标地点","阵容","障碍物"]:
		_check(errors.contains(reason),"invalid map: "+reason)
	map.free()
	return true


func _changed_map() -> bool:
	var map = game.maps[0].instantiate()
	var origin := Vector2(2400,1940)
	map.get_node("Start").position = origin
	map.get_node("DefeatCaptain").gold = 777
	map.required = 1
	var data := Scenario.new()
	var issues := data.read(map)
	map.free()
	if not issues.is_empty():
		push_error("\n".join(issues))
		return false
	var run := Run.new(game.balance)
	run.start_build(0,35)
	run.claim(195,0)
	run.claim(199,1)
	var b := Battle.new(run,data,35)
	_check(b.hero.pos == origin and b.destination == origin, "spawn position")
	_check(b.adventure.paths[0][0] == origin, "roads move with the spawn")
	b.start()
	b.hero.pos = Battle.SPAWN
	run._worn[1].charges = 1
	_check(b.use_item(0), "teleport back to the authored spawn")
	b.step(1.0)
	_check(run.charges(1) == 1,"no bottle refill at the old spawn")
	b.step(2.2)
	_check(b.hero.pos == origin and run.charges(1) == 3, "new spawn restores the bottle")
	var before: int = run.gold
	_visit(b,"raid")
	_check(b.adventure.unlocked and run.gold >= before+777, "map-specific reward and gate")
	return true


func _fresh(index: int):
	var run := Run.new(game.balance)
	run.start_build(0,17)
	var b := Battle.new(run,game.scenarios[index],17)
	b.start()
	return b


func _visit(b, target: String) -> void:
	var a = b.adventure
	match target:
		"raid","clear":
			var camp: Dictionary = a.camps.Raider if target == "raid" else a.camps.SouthCamp
			for member in camp.members:
				b.deal(member,999999)
				if target == "raid": break
		"trade": b.hero.pos = a.shop_pos
		"ruin": b.hero.pos = a.sites.Ruin.pos
	b.step(b.DT)


func _objectives() -> bool:
	_check(game.scenarios[0].landmarks.shop.pos != game.scenarios[1].landmarks.shop.pos, "shop moved")
	for index in 2:
		var data = game.scenarios[index]
		_check(data.goals.size() == 3+index and data.required == 2+index, "map-specific gate")
		for skip in data.goals.size():
			var b = _fresh(index)
			var a = b.adventure
			var expected := 0
			for i in data.goals.size():
				if i == skip: continue
				_check(not a.unlocked and b.boss_count == 0,"no early unlock")
				_visit(b,data.goals[i].id)
				expected += 1
				_check(a.completed == expected and a.objectives[i].done,"completed "+data.goals[i].id)
				var gold: int = b.loadout.gold
				b.step(0.05)
				_check(a.completed == expected and b.loadout.gold == gold, "no duplicate credit or gold")
			_check(a.unlocked and b.boss_count == 1 and a.boss_id > 0,"spawn one guardian per route")
			var id: int = a.boss_id
			_visit(b,data.goals[skip].id)
			_check(b.boss_count == 1 and a.boss_id == id and a.completed == data.goals.size(),"late optional objective")
			b.deal(b.enemy(id),999999)
			b.step(b.DT)
			_check(b.phase == "won" and b.boss_kills == 1,"victory after defeating the guardian")
	var fresh = _fresh(0)
	var south: Dictionary = fresh.adventure.camps.SouthCamp
	fresh.deal(south.members[0],999999)
	fresh.step(fresh.DT)
	_check(fresh.adventure.completed == 0,"a captain is not a whole camp")
	_visit(fresh,"clear")
	_check(fresh.adventure.completed == 1 and fresh.chests.size() == 2,"camp chest and bonus chest")
	fresh.clock = 500
	fresh.step(0.2)
	_check(fresh.boss_count == 0 and south.members.is_empty() and fresh._pending.is_empty(),"no pursuit or camp replacement")
	_visit(fresh,"raid")
	var guardian: Dictionary = fresh.enemy(fresh.adventure.boss_id)
	fresh.step(4.0)
	_check(guardian.pos == fresh.adventure.boss_pos,"guardian waits at the gate")
	_check(not game.scenarios[0].goals[0].done, "a run never mutates the map template")
	for data in game.scenarios:
		var points := [data.landmarks.spawn.pos,data.landmarks.boss.pos]
		for goal in data.goals: points.append(goal.pos)
		for start in points:
			for dest in points:
				if start == dest: continue
				var actor := {"id":0,"pos":start,"dir":Vector2.UP}
				for frame in 2400:
					fresh._walk(actor,dest,180.0,fresh.DT)
					if actor.pos.distance_to(dest) < 1: break
				_check(actor.pos.distance_to(dest) < 1,"route %s -> %s" % [start,dest])
	return true


func _scene() -> bool:
	game.new_run(17)
	await _frame("01-start")
	_key(KEY_TAB)
	_check(game.battle.adventure.title == "暮星渡","Tab selects inherited map")
	await _frame("02-variant")
	_key(KEY_H)
	_key(KEY_SPACE)
	_check(game.battle.phase == "fight" and game.loadout.melee,"hero and start")
	_key(KEY_TAB)
	_check(game.map_index == 1,"Tab in combat doesn't switch maps")
	_key(KEY_ESCAPE)
	_check(game.screen == "pause","pause in adventure")
	await _frame("03-pause")
	_key(KEY_ESCAPE)
	game.battle.hero.hp = 0
	game._process(0.05)
	_check(game.screen == "lost","defeat")
	_key(KEY_SPACE)
	_check(game.battle.phase == "ready" and game.map_index == 1,"restart same map")
	_key(KEY_TAB)
	_key(KEY_H)
	_key(KEY_SPACE)
	var b = game.battle
	_check(b.loadout.ranger and b.phase == "fight","start starfall")
	await _frame("04-play")
	var map = b.adventure
	var click := InputEventMouseButton.new()
	click.position = game.hud._map_pos(map.shop_pos) + Vector2(4,0)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._input(click)
	_check(b.destination.distance_to(map.shop_pos) <= b.exploration.SHOP_RANGE, "minimap snaps to objective")
	var shop_stop: Vector2 = b.destination
	b.stop()
	b.hero.pos = shop_stop
	game._process(0.05)
	await _frame("05-market")
	_key(KEY_F)
	_check(game.gear.visible and game.gear.forge.active,"shop at authored landmark")
	_check(60 in game.gear.forge.listing and 134 in game.gear.forge.listing and 47 not in game.gear.forge.listing,
		"merchant highlights exclusive stock and dependent recipes")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_check(not game.gear.visible,"shop closes via bag")
	_visit(b,"clear")
	game._process(0.05)
	if game.screen == "draft":
		_key(KEY_1)
		if game.screen == "equip_pick": _key(KEY_ESCAPE)
	_check(map.unlocked and game.screen == "","UI after unlock")
	b.hero.pos = map.boss_pos + Vector2(-220,60)
	game._process(0.1)
	await _frame("06-boss")
	# Let the simulation resolve the last arrow, including the level-up on the kill.
	var guardian: Dictionary = b.enemy(map.boss_id)
	b._shoot(b.hero,guardian,999999,25000)
	game._process(0.1)
	_check(b.phase == "won" and game.screen == "won","victory takes priority over a draft")
	await _frame("07-victory")
	_key(KEY_SPACE)
	_check(game.battle.phase == "ready", "restart reaches hero selection: "+game.screen)
	_check(game.battle.adventure.completed == 0 and not game.battle.adventure.unlocked, "restart clears objectives")
	_check(not game.battle.exploration.shop_found, "restart clears exploration")
	_check(game.battle.chests.is_empty() and game.battle.boss_count == 0, "restart clears chests and boss")
	return true
