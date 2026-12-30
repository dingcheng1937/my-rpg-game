extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/exploration_test.gd
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Main = preload("res://scenes/hunt/main.tscn")
var checks := 0
var failures := 0


# Capture the actual HUD labels, including the fog branch, without OCR.
class HudProbe extends "res://scenes/hunt/hud.gd":
	var captions := {}
	var tracking := {}
	var tracking_id := -1

	func _tracker(squad: Dictionary, origin: Vector2) -> void:
		tracking_id = squad.id
		super(squad,origin)
		tracking_id = -1

	func _label(s: String, _x: float, _y: float, _size := 16, color := TEXT,
			_center := false, _heavy := false, _limit := 0.0) -> void:
		captions[s] = color
		if tracking_id >= 0: tracking[tracking_id] = s

	func read_frame() -> void:
		captions.clear()
		tracking.clear()
		queue_redraw()
		await get_tree().process_frame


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
	var encounters := {}
	var openings := [{},{},{}]
	for seed_value in 18:
		var run := Run.new()
		run.set_hero(seed_value%3)
		var b := Battle.new(run,seed_value)
		var chart := b.exploration
		encounters[chart.events[0].pos] = true
		_check(chart.shop == Vector2.INF and not chart.shop_found and not run.uses_secret_shop,"no merchant placement")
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
		for ev in chart.events:
			var pos: Vector2 = ev.pos
			# Run the actual detour algorithm without combat or invulnerability cheats.
			b.hero.pos = b.SPAWN
			var speed: float = run.stats.speed*b.Skills.SCALE
			for frame in 2400:
				b._walk(b.hero,pos,speed,b.DT)
				if b.hero.pos.distance_to(pos) < 1: break
			_check(b.hero.pos.distance_to(pos)<1,"route seed %d to %s" % [seed_value,pos])
	_check(encounters.size()>8,"event locations vary across runs")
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
	b.hero.pos = Vector2(4000,1600)
	chart.update(b)
	_check(chart.region_at(b.hero.pos) == "东境遗迹" and not chart.shop_found and not chart.near_shop,"no eastern shop")
	b.loadout.claim(192,0)
	_check(b.use_item(0,b.hero.pos+Vector2.RIGHT*150) and b.loadout.offer(130).restricted.is_empty(),"blink keeps the catalogue available")
	var next := Battle.new(Run.new(),24)
	_check(next.exploration.events[0].pos==chart.events[0].pos and not next.exploration.events[0].found,"same seed, fresh chart")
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
		var old_chests := b.chests.size()
		var old_gold: int = b.loadout.gold
		for u in squad.members: b.deal(u,99999,"pure")
		var before: int = b.loadout.gold
		b._sweep()
		_check(before>old_gold and b.chests.size()==old_chests+1 and b.chests.back().squad_id==squad.id,
			"both success and timeout retain normal bounties and the captain chest")
		if index==1:
			_check(ev.state=="done" and b.loadout.gold==before+chart.CHALLENGE_GOLD,"timely clear pays bonus")
			chart.cleared(b,squad)
			_check(b.loadout.gold==before+320,"no repeated challenge payout")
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
	b.hero.pos = b.SPAWN
	game._process(0.04)
	await process_frame
	_check(game.hud._seen_members(guard).is_empty() and leader not in game.field._units,"both views lose sight")
	game.cursor = game.hud._map_pos(chart.events[0].pos)
	game._click(MOUSE_BUTTON_LEFT)
	_check(b.moving and b.destination.distance_to(chart.events[0].pos)<20,"remembered map marker routes to event")
	await _clocks_and_trackers(game)
	game.queue_free()
	await process_frame


func _clocks_and_trackers(game) -> void:
	game.new_run(818)
	game._act("go")
	var b = game.battle
	var chart = b.exploration
	var probe := HudProbe.new()
	probe.game = game
	game.add_child(probe)
	var event: Dictionary = chart.events[1]
	var camp: Dictionary = b._by_squad[event.squad_id]
	b.hero.pos = event.pos + Vector2.LEFT*280
	b.clock = 165.0
	chart.update(b)
	game._process(0)
	game.cursor = game.hud._map_pos(event.pos)
	var baseline: float = game.field.map_overlay().size.y
	await probe.read_frame()
	_check(event.found and event.state=="waiting" and "限时 32 秒清队  ·  +320 金" in probe.captions,
		"spotting the challenge reveals the reward and duration before committing")
	_check(probe.captions.get("00:15")==probe.RED and "02:45" in probe.captions,"last fifteen seconds highlighted")
	b.deal(camp.members[0],1,"pure")
	_check(camp.active and event.state=="active" and event.until==197.0,"ranged damage at 2:45 starts the challenge beyond 200")
	game._act("back")
	for i in 30: game._process(0.1)
	_check(game.screen=="pause" and b.clock==165.0 and event.until-b.clock==32 and b.next_boss_at-b.clock==15,
		"pause freezes the hunt and challenge together")
	game._act("back")
	b.hero.pos = event.pos
	b.clock = 180.0
	chart.update(b)
	b._schedule()
	var first: Dictionary = b.squads.back()
	game._process(0)
	game.cursor = game.field.map_rect.position + Vector2(2,2)
	await probe.read_frame()
	_check("剩余 17 秒清队  ·  +320 金" in probe.captions and "03:00" in probe.captions,
		"neither moving into camp nor the hunt nor hovering the map replaces the countdown")
	_check(probe.tracking.get(first.id)=="追兵来袭  ·  迷雾中","unseen trackers show no numbers")
	_check(game.field.map_overlay().size.y==baseline+32+43,"challenge and pursuit reserve separate HUD rows")
	var second: Dictionary = b._create_squad(b.hero.pos+Vector2.RIGHT*140,8,true)
	chart.begin(b,chart.events[3])
	await probe.read_frame()
	_check("满队则跳过" in probe.captions and "下次追猎" not in probe.captions and "2 / 2" in probe.captions,
		"the next scheduled hunt is labelled as conditional when both slots are full")
	_check(probe.tracking.get(second.id,"").contains("可见 4 人") and game.field.map_overlay().size.y==baseline+64+86,
		"two clocks and both squads fit in the map's input exclusion zone")
	b.deal(second.members[0],99999,"pure")
	b._sweep()
	await probe.read_frame()
	_check(probe.tracking.get(second.id)=="残部追击  ·  可见 3 人" and "满队则跳过" in probe.captions,
		"a visible escort keeps its hunt slot without pretending the captain survived")
	second.members[0].pos = b.hero.pos + Vector2.RIGHT*700
	await probe.read_frame()
	_check(probe.tracking.get(second.id)=="残部追击  ·  可见 2 人","only escorts in sight are counted")
	for u in second.members: u.pos = b.hero.pos + Vector2.RIGHT*700
	await probe.read_frame()
	_check(probe.tracking.get(second.id)=="追兵来袭  ·  迷雾中","fog hides escort size, rank and captain status")
	for u in second.members: b.deal(u,99999,"pure")
	b._sweep()
	await probe.read_frame()
	_check(not probe.tracking.has(second.id) and "下次追猎" in probe.captions and "1 / 2" in probe.captions,
		"clear the escort to release the tracker and remove the full warning")
