extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/progression_test.gd
## Only normal player commands, bag actions and actual three-item drafts.
## The simulation advances at 60 Hz, the pilot reacts five times a second.
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Items = preload("res://scenes/hunt/items.gd")
const SEEDS := [23, 55, 104]
var draft := RandomNumberGenerator.new()
var failures := 0
var boxes := 0
var drinks := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for hero_index in 3:
		var wins := 0
		for map_seed in SEEDS:
			if _run(hero_index,map_seed): wins += 1
		if wins == 0:
			printerr("No successful progression for ", ["mage","vanguard","ranger"][hero_index])
			failures += 1
	print("Hunt progression: %d runs, %d failed checks" % [3*SEEDS.size(),failures])
	quit(1 if failures else 0)


func _run(hero_index: int, map_seed: int) -> bool:
	boxes = 0
	drinks = 0
	draft.seed = map_seed
	var run := Run.new()
	run.set_hero(hero_index)
	run.upgrade(0)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	var b := Battle.new(run,map_seed)
	run.equip(0,4)
	b.start()
	var arrival := "did not reach the first hunt"
	while b.phase=="fight" and b.clock < 260.0:
		_decide(b)
		b.step(0.2)
		if b.clock+0.001 >= b.BOSS_INTERVAL and b.clock < b.BOSS_INTERVAL+0.19:
			arrival = "at 180s Lv.%d, %d kills, %d boxes, %d drinks, gear %s" % [
				run.level,b.kills,boxes,drinks,str(run.gear)]
		if b.boss_kills>0 and b.boss_count==0: break
	var won := b.phase=="fight" and b.boss_kills>0 and b.boss_count==0
	print("%s seed %d, %s, %s %.1fs, %d/%d hp" % [b.hero.name,map_seed,arrival,
		"cleared" if won else b.phase,b.clock,b.hero.hp,b.hero.max_hp])
	if won and (boxes==0 or run.level<=1 or drinks==0 or run.ranks[0]<=1):
		failures += 1
		printerr("Expected to level, upgrade, open chests and drink on the way")
	return won


func _score(stats: Dictionary) -> float:
	return stats.dmg/stats.period + stats.max_hp*(1+stats.armor*0.06)*0.048 + stats.regen*4.0 + stats.hp_regen*2.0


func _loot(b, chest: Dictionary) -> void:
	var reward: Dictionary = b.open_chest(chest.id)
	if reward.is_empty():
		failures += 1
		return
	var options := Items.choices(reward.tier,draft,reward.level)
	var run = b.loadout
	var score := _score(run.stats)
	var item: int = options[0]
	var dest := -1
	for id in options:
		for slot in [0,1,3,4,5]:
			var preview: Array = run.gear.duplicate()
			preview[slot] = id
			var value := _score(run.stats_for(preview))
			if value>score:
				score = value
				item = id
				dest = slot
	if run.claim(item,dest,true): boxes += 1
	else: failures += 1
	b.sync_stats()


func _decide(b) -> void:
	var run = b.loadout
	var hero: Dictionary = b.hero
	while run.points>0:
		var learned := false
		# Learn the ranger's escape at level two before investing in volleys.
		for i in ([3,0,2,1] if run.ranger and run.ranks[1]>0 else [3,0,1,2]):
			if run.upgrade(i):
				learned = true
				b.sync_stats()
				break
		if not learned: break
	var box: Dictionary = b.nearest_chest()
	if not box.is_empty(): _loot(b,box)
	if hero.stun>0 or hero.cast!="": return
	if hero.hp<hero.max_hp*0.68 and b.use_potion(0): drinks += 1
	elif hero.mp<hero.max_mp*0.42 and hero.hp>hero.max_hp*0.75 and b.use_potion(1): drinks += 1
	var target := _priority_target(b)
	if not target.is_empty():
		var dist: float = hero.pos.distance_to(target.pos)
		if target.kind=="boss" and dist<=b.reach(3) and b.cast_at(3,target.pos,target.id): return
		if run.ranger:
			# Vault after a shot to reset the bow, without giving up its range.
			if dist < 86 and hero.timer > 0.2:
				if b.cast_at(1,_retreat(b,target,98)): return
			if target.cast=="slam" and hero.pos.distance_to(target.aim)<110 and not target.ring:
				if b.cast_at(1,_retreat(b,target,135)): return
		elif target.cast!="" and dist<=b.reach(1) and b.cast_at(1,target.pos): return
		if dist<=b.reach(0) and b.cast_at(0,target.pos): return
		if not run.ranger and dist<=b.reach(1) and target.hp>=90:
			var aim: Vector2 = target.pos
			if not run.melee and target.moving:
				aim = target.pos.move_toward(hero.pos,minf(68.0,maxf(0,dist-target.range)))
			if b.cast_at(1,aim): return
		if target.cast=="slam" and hero.pos.distance_to(target.aim)<115.0:
			b.move_to(hero.pos + target.pos.direction_to(hero.pos)*145)
			return
		if not run.melee and dist<105 and (hero.timer>0.13 or hero.recovery>0.13) and not target.stun:
			if not b.moving: b.move_to(_retreat(b,target,92))
			return
		if not b.chasing or b.target_id!=target.id: b.pursue(target.id)
		return
	# Walk to nearby unclaimed boxes, then follow a safe minimap marker.
	if b.moving: return
	for chest in b.chests:
		if hero.pos.distance_to(chest.pos)<285:
			b.move_to(chest.pos)
			return
	if b.clock >= 161 or hero.hp<hero.max_hp*0.7 or hero.mp<hero.max_mp*0.5: return
	var best := INF
	var camp := {}
	for g in b.squads:
		if g.boss: continue
		var route: float = hero.pos.distance_to(g.pos)+maxi(0,g.level-run.level)*800.0
		for other in b.squads:
			if other.id==g.id: continue
			var closest := Geometry2D.get_closest_point_to_segment(other.pos,hero.pos,g.pos)
			if closest.distance_to(other.pos)<245: route += 950
		if route < best:
			camp = g
			best = route
	if not camp.is_empty(): b.move_to(camp.pos)


func _retreat(b, target: Dictionary, distance: float) -> Vector2:
	# The player can see camp markers. Prefer kiting sideways over pulling
	# the next camp or jumping behind cover where we cannot shoot.
	var origin: Vector2 = b.hero.pos
	var away: Vector2 = target.pos.direction_to(origin)
	var best := -INF
	var goal := origin
	for angle in [0.0,0.75,-0.75,1.4,-1.4]:
		var p: Vector2 = b._outside(origin + away.rotated(angle)*distance,origin)
		if p.distance_to(origin) > b.reach(1): continue
		var value := p.distance_to(target.pos)
		if b.is_blocked(p,target.pos): value -= 100
		for camp in b.squads:
			if camp.active: continue
			if p.distance_to(camp.pos) < 250: value -= 300
		if value > best:
			best = value
			goal = p
	return goal


func _priority_target(b) -> Dictionary:
	var choice := {}
	var best := INF
	for g in b.squads:
		if not g.active: continue
		for u in g.members:
			var dist: float = b.hero.pos.distance_to(u.pos)
			if dist>270: continue
			var rank: float = dist + u.hp*0.15
			if u.kind in ["healer","sniper","caster"]: rank -= 180
			if u.id==b.target_id: rank -= 100
			if rank<best:
				best = rank
				choice = u
	return choice
