extends "res://scenes/rpg/tests/survival_ui_test.gd"
const Entry = preload("res://scenes/trilane/trilane.tscn")
const Valley = preload("res://scenes/trilane/valley.gd")
const Trilane = preload("res://scenes/trilane/battle.gd")


func _initialize() -> void:
	await process_frame
	game = Entry.instantiate()
	game.seed_override = 683
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game._muted = true
	_check(game.record_path=="user://ember_trilane_records.cfg","separate score and hotkeys")
	game.record_path = ""
	_presets()
	_map_controls()
	_return_home()
	_opening_sizes()
	game.queue_free()
	await process_frame
	print("Trilane UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _opening_sizes() -> void:
	for size in range(1,7):
		game.start_run("survival",size)
		_key(KEY_ENTER)
		var b = game.battle
		_check(b.party.size()==size and b.rogue and game.panel=="","depart with %d" % size)
		for h in b.party:
			var p: Vector2 = game.world_to_screen(h.pos)
			_check(game.VIEW.has_point(p) and p.y-56>111,"hero %d health clears top buttons" % h.party_index)
		for u in b.squads[0].members:
			_check(game.VIEW.has_point(game.world_to_screen(u.pos)),"camp visible with %d" % size)


func _presets() -> void:
	_check(game.panel=="start" and game.battle is Trilane and game.battle.rogue,"independent default")
	var homes: Array = game.battle.squads.map(func(g): return g.home)
	for roster in [game.Survival.EXPEDITION,game.Survival.WOODLAND]:
		_key(KEY_F8)
		var old = game.battle
		_check(not old is Trilane and old.roster==roster.slice(0,3) and not old.rogue,"old preset kept")
		_check(old.spawn_point==old.SPAWN and old.world_extent==old.WORLD_SIZE,"old battlefield")
		_check(game.hud.map_frame(game.hud.map_region(old))==game.hud.MAP,"original map geometry")
		_check(not game.field._grove.valley and game.field._grove._ground!=null,"restore generated woodland")
	_key(KEY_F8)
	_check(game.battle is Trilane and game.field._grove.valley==game.battle.valley,"restore valley terrain")
	_check(homes == game.battle.squads.map(func(g): return g.home),"same seed when previewing")
	_key(KEY_ENTER)
	_check(game.panel=="" and game.selected==[0,1,2],"all party selected on departure")
	_check(is_equal_approx(game.zoom_level()*Valley.Skills.SCALE,0.5),"unchanged hero scale")
	for u in game.battle.party + game.battle.squads[0].members:
		var screen: Vector2 = game.world_to_screen(u.pos)
		_check(game.VIEW.grow(-20).has_point(screen) and screen.y>155,"opening formation in frame")
		_check(game.screen_to_world(screen).is_equal_approx(u.pos),"world round trip")


func _map_controls() -> void:
	var b = game.battle
	var hud = game.hud
	var area: Rect2 = hud.map_region(b)
	var frame: Rect2 = hud.map_frame(area)
	var fire := frame.get_center()
	_check(area.size==Valley.SIZE and frame.size==Vector2(96,96) and fire==hud.MAP.get_center(),"letterbox")
	_check(hud.map_target(b,fire)==b.spawn_point,"fire centred")
	for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var p := frame.position + corner*frame.size
		_check(hud.map_target(b,p).is_equal_approx(corner*Valley.SIZE),"inverse corner transform")
		_check(hud._map_pos(area,corner*Valley.SIZE)==p,"forward corner transform")
		_click(p.lerp(fire,0.02))
		var camera: Rect2 = game.field._camera()
		var expected := corner*(Valley.SIZE-camera.size)
		_check(camera.position.distance_to(expected)<1,"camera clamps to map corners")
	_click(fire)
	_check(game.screen_to_world(game.VIEW.get_center()).distance_to(b.spawn_point)<1,"centre camera")
	var stationary: Vector2 = game.field.position
	var orders: int = b.order_log.size()
	for x in [1127.0,1254.0]:
		_click(Vector2(x,658))
		_click(Vector2(x,658),true)
		_key(KEY_A)
		_click(Vector2(x,658))
		_check(game.attack_aim,"blank edge does not consume attack move")
		_click(fire,true)
		_check(game.field.position==stationary and b.order_log.size()==orders and not game._map_drag,"blank edge ignored")
	_key(KEY_SPACE)
	_key(KEY_A)
	var point := fire+Vector2(14,22)
	_click(point)
	_check(game.tactical_pause and not game.attack_aim and b.clock==0,"pause allows planning")
	for i in 3:
		var plan: Array = game.plans_for(i)
		_check(not plan.is_empty() and plan.front().action=="attack_move","map attack move queued")
	_key(KEY_SPACE)
	game._process(0.05)
	_check(b.clock>0 and b.party.all(func(h): return h.order=="attack_move"),"resume executes queued orders")
	_key(KEY_H)
	_check(b.actors.all(func(a): return a.hero.hold),"strict stop")
	_key(KEY_S)
	_check(b.actors.all(func(a): return not a.hero.hold),"resume vigilance")


func _return_home() -> void:
	var b = game.battle
	var home: Vector2 = game.hud.MAP.get_center()
	_key(KEY_F1)
	_click(home+Vector2(-6,0),true)
	var goal: Vector2 = b.hero.goal
	_check(goal.distance_to(b.spawn_point)>220 and b.hero.order=="move","cross-river order")
	for i in 120:
		game._process(0.05)
		if b.hero.pos.distance_to(goal)<5: break
	_check(b.hero.pos.distance_to(goal)<5 and not b.away_from_fire().is_empty(),"walk into river")
	_key(KEY_J)
	_check(game.panel=="" and b.rests==0,"remote inspection cannot rest")
	_click(home,true)
	_check(b.hero.goal==b.spawn_point,"exact return order")
	for i in 120:
		game._process(0.05)
		if b.hero.pos.distance_to(b.spawn_point)<5: break
	_check(b.away_from_fire().is_empty() and b.clock>5 and b.rests==0,"walk back without teleport")
	var resting: Vector2 = b.hero.pos
	b.party[2].hp = 0
	b._check_party()
	_check(b.party[2].dead,"fallen ally before rest")
	_key(KEY_J)
	_key(KEY_ENTER)
	_check(b.rests==1 and b.hero.pos==resting,"rest leaves living heroes in place")
	_check(not b.party[2].dead and b.party[2].pos==b.spawn_point+b._offset(2),"revive at central fire")
	var far := Valley.center(Vector2i(419,455))
	var mask: Image = b.exploration._memory
	var pixel := Vector2i(far/Valley.SIZE*Vector2(mask.get_size()))
	_check(mask.get_width()==mask.get_height() and mask.get_pixelv(pixel).a>0.99,"square fog starts unexplored")
	b.actors[0].supplies.wards.append({"item":200,"pos":far,"until":b.clock+60})
	b._project_views()
	_check(mask.get_pixelv(pixel).a<0.7 and b.visible_at(far),"southern ward updates map and sight")
