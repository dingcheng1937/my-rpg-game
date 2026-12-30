extends SceneTree
## Controlled replays, not measured human win rates. Freeze the 3m/6m builds
## observed in growth_test after switching to 50% resale and unrestricted forge.
## [hero, seed, departure, level, ranks, equipped item ids]
const BUILDS := [
	[0,23,180,10,[4, 4, 1, 1],[53, 32, 36, 77, 85, 83]],
	[0,23,360,18,[4, 4, 4, 3],[131, 89, 36, 72, 186, 130]],
	[0,55,180,9,[4, 4, 0, 1],[24, 142, 36, 83, 32, 83]],
	[0,55,360,16,[4, 4, 4, 3],[131, 130, 36, 43, 179, 43]],
	[0,104,180,9,[4, 4, 0, 1],[53, 176, 36, 26, 83, 167]],
	[0,104,360,15,[4, 4, 4, 2],[131, 56, 36, 186, 72, 83]],
	[1,23,180,10,[4, 4, 1, 1],[131, 59, 36, 83, 83, 83]],
	[1,23,360,15,[4, 4, 4, 2],[131, 59, 36, 56, 130, 83]],
	[1,55,180,9,[4, 4, 0, 1],[24, 53, 36, 25, 42, 25]],
	[1,55,360,14,[4, 4, 4, 2],[32, 59, 36, 83, 88, 131]],
	[1,104,180,9,[4, 4, 0, 1],[83, 83, 36, 25, 59, 38]],
	[1,104,360,14,[4, 4, 4, 2],[186, 83, 36, 131, 59, 56]],
	[2,23,180,10,[4, 1, 4, 1],[25, 32, 36, 25, 83, 83]],
	[2,23,360,17,[4, 4, 4, 3],[130, 61, 36, 72, 131, 33]],
	[2,55,180,10,[4, 1, 4, 1],[33, 25, 36, 83, 83, 24]],
	[2,55,360,17,[4, 4, 4, 3],[186, 131, 36, 130, 72, 88]],
	[2,104,180,7,[4, 1, 1, 1],[53, 69, 36, 40, 38, 37]],
	[2,104,360,15,[4, 4, 4, 2],[77, 69, 36, 69, 52, 131]],
]
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const AI = preload("res://scenes/hunt/enemy_ai.gd")
var errors := 0
var seed_offset := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	# The held-out seeds change the approach side and combat rolls, keeping
	# the original equipment snapshots for a direct comparison.
	if "--holdout" in OS.get_cmdline_user_args(): seed_offset = 1000
	for deadline in [180,360]:
		var danger := 0
		var gains := 0
		var clears := [0,0,0]
		for build in BUILDS:
			if build[2] != deadline: continue
			var stand := _encounter(build,false)
			var react := _encounter(build,true)
			print("%ds hero %d seed %d | stand %s | avoid %s" % [
				deadline,build[0],build[1]+seed_offset,_describe(stand),_describe(react)])
			if stand.low < 0.5: danger += 1
			if react.low - stand.low >= 0.2: gains += 1
			if react.result == "clear": clears[build[0]] += 1
		print("Wave %d: below half %d/9, gained 20pp %d/9, active clears %s" % [deadline,danger,gains,clears])
		if danger < 6 or gains < 6 or clears.min() < 2: errors += 1
	_field_checks()
	print("Hunt pressure: 18 pairs, %d errors" % errors)
	quit(1 if errors else 0)


func _describe(v: Dictionary) -> String:
	return "%s %.1fs low %.1f%% sight %.1f captain %.1f hits %d interrupts %d revives %d pots %d casts %s" % [
		v.result,v.time,100*v.low,v.sight,v.captain,v.hits,v.interrupts,v.revives,v.pots,v.moves]


func _observe(kind: String, _from: Vector2, _to: Vector2, _amount: float, log: Dictionary, hero: Dictionary) -> void:
	if kind != "hurt": return
	log.hits += 1
	# Damage is signalled before a resurrection, level-up or clear bonus.
	log.low = minf(log.low,hero.hp/hero.max_hp)
	if hero.hp <= 0: log.deaths += 1


func _encounter(build: Array, dodge: bool, scenario := "hunt") -> Dictionary:
	var run := Run.new()
	run.set_hero(build[0])
	run.gain_xp(run.Lane.EXPERIENCE.total_xp[build[3]-1])
	run.ranks.assign(build[4])
	for i in 6:
		if build[5][i] < 0: continue
		if not run.claim(build[5][i],i): errors += 1
	if run.level != build[3] or run.gear != build[5]: errors += 1
	var b := Battle.new(run,build[1]+seed_offset)
	b.start()
	# Isolate the encounter from other pulls, keeping the live squad and
	# movement, collision, ability, hit and reward code.
	b.squads.clear()
	b.enemies.clear()
	b._by_id.clear()
	b._by_squad.clear()
	b.exploration.events.clear()
	b.obstacles.clear()
	b.clock = build[2]
	b.next_boss_at = b.clock + b.BOSS_INTERVAL
	var pack: Dictionary
	if scenario == "hunt":
		var wave := b.Groups.level_for(b,b._rng,true)
		pack = b._create_squad(b.SPAWN+Vector2.RIGHT*760,wave,true)
	else:
		# Use consecutive ordinary/elite squad IDs with the same formation.
		b._last_squad = 38 if scenario=="elite" else 37
		pack = b._create_squad(b.SPAWN+Vector2.RIGHT*300,run.level,false,"CGGHS")
		if pack.elite != (scenario=="elite"): errors += 1
	var log := {"result":"timeout","low":1.0,"time":0.0,"sight":-1.0,"captain":-1.0,
		"hits":0,"deaths":0,"pots":0,"moves":[]}
	b.cue.connect(_observe.bind(log,b.hero))
	for frame in 3600:
		if frame % 6 == 0: _command(b,pack,dodge,log)
		b.step(b.DT)
		log.time = b.clock-build[2]
		if log.captain < 0 and pack.captain_id < 0: log.captain = log.time
		for u in pack.members:
			if log.sight < 0 and b.visible_at(u.pos): log.sight = log.time
			if u.cast != "" and u.cast_left == u.cast_time and u.cast != "heal":
				log.moves.append("%s@%.1f"%[u.cast,log.time])
		if b.phase == "lost" or pack.members.is_empty():
			log.result = "lost" if b.phase == "lost" else "clear"
			break
	log.interrupts = b.interrupts
	log.revives = log.deaths - int(log.result == "lost")
	return log


func _field_checks() -> void:
	for build in BUILDS:
		if build[1] != 23 or build[2] != 180: continue
		for scenario in ["ordinary","elite"]:
			print("Lv.%d %s vs hero %d: %s" % [build[3],scenario,build[0],_describe(_encounter(build,false,scenario))])
	# Identical frontliner and combat rolls, changing just one equipment slot.
	var tank := BUILDS[7].duplicate(true)
	for item in [-1,59,55]:
		tank[5][1] = item
		print("Vanguard vs second hunt (slot 2 = %d): %s" % [item,_describe(_encounter(tank,false))])


func _command(b, pack: Dictionary, dodge: bool, log: Dictionary) -> void:
	var hero: Dictionary = b.hero
	if hero.stun > 0 or hero.cast == b.SPELL_KEYS[1]: return
	if hero.hp < hero.max_hp * 0.35 and b.use_potion(0): log.pots += 1
	if dodge:
		for u in pack.members:
			if u.cast == "" or not b.visible_at(u.pos): continue
			if u.cast == "heal" and hero.cast == "" and hero.cd[1] == 0:
				if b.loadout.ranger:
					if hero.pos.distance_to(u.pos)<b.radius(1) and b.cast_at(1,hero.pos+Vector2.UP*105): return
				elif b.cast_at(1,u.pos,u.id): return
			if _evade(b,u): return
	if hero.cast != "": return
	# Both pilots focus the commander first, using Q and normal attacks.
	var enemy: Dictionary = pack.members[0]
	if not b.visible_at(enemy.pos): return
	if hero.cd[0] == 0 and hero.pos.distance_to(enemy.pos) <= b.reach(0):
		if b.cast_at(0,enemy.pos,enemy.id): return
	if dodge and not b.loadout.melee and hero.timer>0.3 and hero.pos.distance_to(enemy.pos)<105:
		b.move_to(hero.pos+enemy.pos.direction_to(hero.pos)*90)
	elif not b.chasing or b.target_id != enemy.id: b.pursue(enemy.id)


func _evade(b, u: Dictionary) -> bool:
	var pos: Vector2 = b.hero.pos
	var step := Vector2.ZERO
	match u.cast:
		"rush","snipe":
			if u.cast == "snipe" and u.cast_left > AI.SHOT_LOCK: return false
			var line := Geometry2D.get_closest_point_to_segment(pos,u.pos,u.aim)
			var width := AI.RUSH_WIDTH if u.cast == "rush" else AI.SHOT_WIDTH
			if pos.distance_to(line) > width+5: return false
			step = u.dir.orthogonal()
			if step.dot(pos-line) < 0: step = -step
		"slam","curse":
			var d: float = pos.distance_to(u.aim)
			var ring: bool = u.cast == "slam" and u.ring
			var radius: float = AI.RUNE_RADIUS if u.cast=="curse" else (AI.RING_RADIUS if ring else b.SLAM_RADIUS)
			if d > radius+5 or (ring and d < AI.RING_SAFE-5):
				# A melee pilot should not path back into the blast before impact.
				return b.loadout.melee and not ring and d < radius+60
			step = u.aim.direction_to(pos)
			if step.is_zero_approx(): step = Vector2.UP
			if ring and d < (AI.RING_SAFE+radius)/2: step = -step
		_: return false
	if b.hero.cast == "" and b.hero.cd[1] == 0:
		if b.loadout.ranger and b.cast_at(1,pos+step*125): return true
		if b.loadout.melee and u.cast in ["slam","curse"] and b.cast_at(1,u.pos): return true
	b.move_to(pos+step*48.0)
	return true
