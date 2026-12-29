extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/exploration_test.gd
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Main = preload("res://scenes/hunt/main.tscn")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_layouts()
	_visibility()
	_encounters()
	await _scene()
	print("Hunt exploration: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _layouts() -> void:
	var sites := {}
	var encounters := {}
	var openings := [{},{},{}]
	for seed_value in 18:
		var run := Run.new()
		run.set_hero(seed_value%3)
		var b := Battle.new(run,seed_value)
		var chart := b.exploration
		sites[chart.shop] = true
		encounters[chart.events[0].pos] = true
		_check(chart.region_at(chart.shop) == "东境遗迹" and not chart.shop_found,"hidden eastern shop")
		_check(b.squads.size() == b.Groups.CAMPS and b.squads[0].level == 1,"opening camp")
		for i in openings.size():
			var squad := b.squads[i]
			openings[i][squad.home] = true
			_check(squad.level==b.Groups.OPENING_LEVELS[i] and b.Groups.spaced(squad.home,b.obstacles,173.0),
				"opening levels and clearance")
			_check(squad.home.distance_to(b.SPAWN)>b.ALERT_RANGE+72 and
				b.Groups.spaced(squad.home,b.squads.slice(i+1),317.0,"home"),"no linked opening pull")
		var arrow: Vector2 = b.squads[0].home-b.SPAWN
		var tip := b.Ranger.arrow_tip(b,arrow.normalized())
		_check(arrow.x>0 and arrow.y<0 and tip.distance_to(b.squads[0].home)<b.Ranger.BOOK[0].radius and not b.is_blocked(b.SPAWN,b.squads[0].home),
			"clear starting shot to the northeast")
		_check(b.squads.filter(func(s): return s.get("elite",false)).size() >= 6,"elite patrols")
		_check(chart.events.size() == 4 and chart.events.filter(func(e): return e.timed).size() == 2,
			"one event per selected camp")
		var targets := [chart.shop]
		for ev in chart.events: targets.append(ev.pos)
		for pos: Vector2 in targets:
			# Run the actual detour algorithm without combat or invulnerability cheats.
			b.hero.pos = b.SPAWN
			var speed: float = run.stats.speed*b.Skills.SCALE
			for frame in 2400:
				b._walk(b.hero,pos,speed,b.DT)
				if b.hero.pos.distance_to(pos) < 1: break
			_check(b.hero.pos.distance_to(pos)<1,"route seed %d to %s" % [seed_value,pos])
	_check(sites.size()>8 and encounters.size()>8,"locations vary across runs")
	for homes in openings: _check(homes.size()==18,"each opening formation moves between seeds")


func _visibility() -> void:
	var b := Battle.new(Run.new(),24)
	b.start()
	var chart := b.exploration
	var camp: Dictionary = b._by_squad[chart.events[0].squad_id]
	var u: Dictionary = camp.members[0]
	var point: Vector2 = u.pos-Vector2(0,24)
	_check(not b.visible_at(u.pos) and b.pick(point)<0,"unseen target neither identified nor clickable")
	b.pursue(u.id)
	_check(not b.chasing and b.target_id!=u.id,"cannot chase into fog by id")
	b.supplies.wards.append({"item":201,"pos":u.pos,"until":100.0})
	_check(b.supplies.revealed(b,u) and not b.visible_at(u.pos),"sentry detection is separate from sight")
	b.supplies.wards.clear()
	b.supplies.wards.append({"item":200,"pos":u.pos,"until":0.1})
	b.step(b.DT)
	_check(b.visible_at(u.pos) and not b.supplies.revealed(b,u),"observer sight is separate from detection")
	_check(chart.events[0].found and b.pick(point)==u.id,"observer discovers camp and target")
	b.focus(u.id)
	_check(b.target_id==u.id,"seen target can be selected")
	var mask := chart.fog()
	b.step(0.15)
	_check(not b.visible_at(u.pos) and b.target_id!=u.id and b.pick(point)<0,"expired ward clears intel")
	_check(chart.events[0].found and chart.fog()==mask,"landmarks retained and texture reused")
	var cell := Vector2i(Vector2(u.pos)/chart.CELL)
	var alpha := chart._mask.get_pixelv(cell).a
	_check(alpha>0.0 and alpha<1.0,"explored ground dims without becoming unknown")
	b.hero.pos = chart.shop
	b.step(b.DT)
	_check(chart.shop_found and chart.near_shop and b.loadout.near_shop,"shop discovered and range synced")
	b.loadout.claim(192,0)
	_check(b.use_item(0,chart.shop+Vector2.RIGHT*150) and not b.loadout.near_shop,"blink revokes access immediately")
	b.hero.pos = b.SPAWN
	b.step(b.DT)
	_check(chart.shop_found and not chart.near_shop and not b.loadout.near_shop,"store remembered without remote access")
	var next := Battle.new(Run.new(),24)
	_check(next.exploration.shop==chart.shop and not next.exploration.shop_found,"same seed, fresh chart")
	for i in b.Groups.OPENING.size():
		_check(next.squads[i].home == b.squads[i].home,"same seed reproduces opening camps")


func _encounters() -> void:
	var b := Battle.new(Run.new(),818)
	b.start()
	var chart := b.exploration
	var cache := chart.events[0]
	var guards: Dictionary = b._by_squad[cache.squad_id]
	b.hero.pos = guards.home + Vector2(100,0)
	b.step(b.DT)
	b.deal(guards.members[0],99999,"pure")
	b._sweep()
	_check(cache.found and b.chests.size()==1,"captain drops regular chest first")
	for u in guards.members: b.deal(u,99999,"pure")
	b._sweep()
	_check(cache.state=="done" and b.chests.size()==2 and b.chests[1].tier==2,"extra cache after last guard")
	_check(b.chests[0].id!=b.chests[1].id,"separate chest ids")
	chart.cleared(b,guards)
	_check(b.chests.size()==2,"no repeated cache")
	for index in [1,3]:
		var ev := chart.events[index]
		var squad: Dictionary = b._by_squad[ev.squad_id]
		b.hero.pos = ev.pos
		b.step(b.DT)
		_check(ev.state=="active" and ev.until>b.clock,"challenge starts on arrival")
		if index==3:
			b.clock = ev.until + 0.01
			b.step(b.DT)
		for u in squad.members: b.deal(u,99999,"pure")
		var before: int = b.loadout.gold
		b._sweep()
		if index==1:
			_check(ev.state=="done" and b.loadout.gold==before+chart.CHALLENGE_GOLD,"timely clear pays bonus")
		else:
			_check(ev.state=="failed" and b.loadout.gold==before,"late clear does not pay bonus")


func _scene() -> void:
	var game = Main.instantiate()
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(8)
	game._act("go")
	var b = game.battle
	var chart = b.exploration
	var guard: Dictionary = b._by_squad[chart.events[0].squad_id]
	var leader: Dictionary = guard.members[0]
	game._process(0.04)
	await process_frame
	await process_frame
	_check(game.hud._seen_members(guard).is_empty() and leader not in game.field._units,"field and minimap hide remote camp")
	b.hero.pos = chart.events[0].pos+Vector2(300,0)
	game._process(0.04)
	await process_frame
	_check(not game.hud._seen_members(guard).is_empty() and leader in game.field._units,"field and minimap reveal camp")
	b.hero.pos = chart.shop+Vector2(60,0)
	game._process(0.04)
	await process_frame
	_check(game.hud._seen_members(guard).is_empty() and leader not in game.field._units,"both views lose sight")
	game._act("open")
	_check(game.gear.visible and game.gear.forge.active and game.loadout.near_shop,"F opens secret shop")
	game.gear.hide()
	b.hero.pos = b.SPAWN
	game._process(0.04)
	game.cursor = game.hud._map_pos(chart.shop)
	game._click(MOUSE_BUTTON_LEFT)
	_check(b.moving and b.destination.distance_to(chart.shop)<chart.SHOP_RANGE,"remembered map marker routes to shop")
	game.queue_free()
	await process_frame
