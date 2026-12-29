extends "res://scenes/hunt/tests/progression_test.gd"
## Nine reproducible field runs through the first hunt. Only choose from the
## actual draft, honour fog, and pause after the same simulation tick as Main.
const Book = Battle.Book
const TRAIL := [Vector2(1390,1720), Vector2(1370,680), Vector2(3490,680),
	Vector2(3610,2650), Vector2(1350,2600)]
var waypoint := 0
var picks := 0
var arrived := 0
var victories := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for index in 3:
		var before := victories
		for map_seed in SEEDS:
			if _run(index,map_seed): victories += 1
		if victories == before:
			failures += 1
			push_error("No successful draft run for hero %d" % index)
	print("Hunt free build: %d runs, %d reached 180s, %d cleared first hunt, %d errors" % [
		3*SEEDS.size(),arrived,victories,failures])
	quit(1 if failures else 0)


func _run(hero_index: int, map_seed: int) -> bool:
	boxes = 0
	drinks = 0
	waypoint = 0
	picks = 0
	draft.seed = map_seed
	var run := Run.new()
	run.start_build(hero_index,map_seed)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	var b := Battle.new(run,map_seed)
	if not run.forge(79,true,true):
		failures += 1
		return false
	b.sync_stats()
	b.start()
	var first_level := 0
	for frame in 15600:
		if frame % 12 == 0: _decide(b)
		b.step(b.DT)
		if b.phase != "fight": break
		while not run.pending_levels.is_empty():
			if not _pick(b):
				failures += 1
				push_error("Unplayable draft at level %d" % run.level)
				return false
		if first_level == 0 and b.boss_count > 0:
			first_level = run.level
			arrived += 1
		if b.boss_kills > 0 and b.boss_count == 0: break
	var won := b.phase == "fight" and b.boss_kills > 0 and b.boss_count == 0
	if won and (first_level <= 1 or boxes == 0 or picks != run.level-1):
		push_error("Expected a draft per level and normal chest progression")
		failures += 1
	var arrival := "at 180s Lv.%d" % first_level if first_level > 0 else "before first hunt"
	print("%s seed %d, %s, %s %.1fs, %d picks, %d boxes, slots %s" % [
		b.hero.name,map_seed,arrival,"cleared" if won else b.phase,b.clock,picks,boxes,run.slots])
	return won


func _pick(b) -> bool:
	var run = b.loadout
	var offers: Array = run.draft_skills()
	if offers.size() != 3: return false
	var best := -1
	var choice := -1
	var slot := -1
	for id in offers:
		var skill: Dictionary = Book.ALL[id]
		var free := -1
		for i in (range(4,6) if skill.target=="passive" else range(4)):
			if run.slots[i] < 0:
				free = i
				break
		var score := 10 if free >= 0 else 0
		if id in [Book.SEAL,Book.CHAIN,Book.FROST,Book.REAP,Book.SIPHON]: score += 4
		if id in run.slots: score = 12 if id == run.slots[0] else 9
		if score > best:
			best = score
			choice = offers.find(id)
			slot = free
	if not run.choose_skill(choice): return false
	picks += 1
	if run.fresh_skill >= 0:
		if slot < 0: run.fresh_skill = -1
		elif not run.assign_skill(run.fresh_skill,slot,false): return false
	b.skill_changed()
	return true


func _decide(b) -> void:
	var h: Dictionary = b.hero
	var chest: Dictionary = b.nearest_chest()
	if not chest.is_empty(): _loot(b,chest)
	if h.stun>0 or h.cast!="": return
	if h.hp < h.max_hp*0.68 and b.use_potion(0): drinks += 1
	elif h.mp < h.max_mp*0.42 and h.hp > h.max_hp*0.75 and b.use_potion(1): drinks += 1
	var target := _priority_target(b)
	if not target.is_empty():
		_fight(b,target)
		return
	if b.moving and h.pos.distance_to(b.destination) < 120.0: return
	for box in b.chests:
		if h.pos.distance_to(box.pos)<285:
			b.move_to(box.pos)
			return
	if b.clock >= 161 or h.hp < h.max_hp*0.75 or h.mp < h.max_mp*0.45:
		if b.moving: b.stop()
		return
	var goal := {}
	var best := INF
	var seen := []
	for squad in b.squads:
		if b.visible_at(squad.pos): seen.append(squad)
	for squad in seen:
		if squad.level > b.loadout.level+1: continue
		var score: float = h.pos.distance_to(squad.pos) + 70*squad.level
		for rival in seen:
			if rival.id == squad.id: continue
			var near := Geometry2D.get_closest_point_to_segment(rival.pos,h.pos,squad.pos)
			if near.distance_to(rival.pos) < 235: score += 950
		if score < best:
			goal = squad
			best = score
	if best < 950:
		if not b.moving or b.destination != goal.pos: b.move_to(goal.pos)
		return
	if h.pos.distance_to(TRAIL[waypoint]) < 110: waypoint = (waypoint+1) % TRAIL.size()
	# Re-evaluate the next short stretch of trail as new camps appear.
	var direction: Vector2 = h.pos.direction_to(TRAIL[waypoint])
	var dest: Vector2 = h.pos
	best = INF
	for angle in [0.0,0.85,-0.85,1.6,-1.6]:
		var step: Vector2 = h.pos+direction.rotated(angle)*180
		var cost := step.distance_to(TRAIL[waypoint])
		for rival in seen:
			cost += maxf(0,270-step.distance_to(rival.pos))*5.0
		if cost < best:
			dest = step
			best = cost
	b.move_to(dest)


func _fight(b, target: Dictionary) -> void:
	var h: Dictionary = b.hero
	var dist: float = h.pos.distance_to(target.pos)
	if not target.boss and target.level > b.loadout.level+1:
		b.move_to(_retreat(b,target,155))
		return
	if target.cast in ["slam","curse"] and not target.get("ring",false) and h.pos.distance_to(target.aim)<110:
		b.move_to(_retreat(b,target,135))
		return
	for i in 4:
		var id: int = b.skill_id(i)
		if id < 0 or h.cd[i] > 0 or h.mp < b.cost(i): continue
		if id == Book.BLOOM and h.hp > h.max_hp * 0.7: continue
		if id == Book.BARRIER and dist > 180: continue
		if id == Book.GALE and dist > b.radius(i): continue
		if id == Book.VAULT:
			if dist < 86 and b.cast_at(i,_retreat(b,target,120)): return
			continue
		if Book.ALL[id].target != "self" and dist > b.reach(i): continue
		if target.hp < 75 and not target.boss: continue
		if b.cast_at(i,target.pos,target.id): return
	if not b.loadout.melee and dist<97 and h.timer>0.2 and target.stun<=0:
		if not b.moving: b.move_to(_retreat(b,target,98))
	elif not b.chasing or b.target_id!=target.id: b.pursue(target.id)


func _retreat(b, target: Dictionary, distance: float) -> Vector2:
	# Sidestep around the visible camp instead of pulling its neighbours.
	var origin: Vector2 = b.hero.pos
	var away: Vector2 = target.pos.direction_to(origin)
	var choice := origin
	var best := -INF
	for angle in [0.0,0.8,-0.8,1.5,-1.5]:
		var pos: Vector2 = b._outside(origin+away.rotated(angle)*distance,origin)
		var score := pos.distance_to(target.pos)
		if b.is_blocked(origin,pos): score -= 100
		for group in b.squads:
			if group.active or not b.visible_at(group.pos): continue
			score -= maxf(0,300-pos.distance_to(group.pos))*4.0
		if score > best:
			best = score
			choice = pos
	return choice
