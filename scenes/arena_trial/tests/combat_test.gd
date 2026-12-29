extends SceneTree
## Run with --headless --path . --script res://scenes/arena_trial/tests/combat_test.gd
const Battle = preload("res://scenes/arena_trial/battle.gd")
const Loadout = preload("res://scenes/arena_trial/loadout.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for i in 10: await physics_frame
	for test in [_encounters, _first_wave, _kite, _pillars, _commands, _pursuit, _vanguard,
			_supplies, _threats, _duel, _campaign]:
		_check(test.call()==true,"%s completed" % test.get_method())
	print("Arena combat: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check(result: bool, detail: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL: "+detail)

func _allocate(run) -> void:
	while run.points>0:
		var learned := false
		for i in [3,0,1,2]:
			if run.upgrade(i):
				learned = true
				break
		if not learned: break

func _build(number: int):
	var run := Loadout.new()
	for n in range(1,number): run.reward(n)
	_allocate(run)
	var b := Battle.new(run,31)
	b.prepare(number)
	return b

func _cast(b, slot: int) -> bool:
	# The test pilot aims at the feet of its chosen enemy. Only R follows the unit.
	var target: Dictionary = b._nearest()
	if target.is_empty(): return false
	return b.cast_at(slot, target.pos, target.id if slot == 3 else -1)

func _encounters() -> bool:
	var b := Battle.new(Loadout.new(),13)
	for wave in range(1,151):
		b.prepare(wave)
		var grades := {}
		var names := PackedStringArray()
		var captors := 0
		_check(b.enemies.size() in [4,5,6,7],"unit count %d" % wave)
		for u in b.enemies:
			grades[u.grade] = grades.get(u.grade,0)+1
			if u.captor: captors += 1
			if u.special!="": names.append(b.Encounters.WARNINGS[u.special])
			_check(b.info.units[u.id-1].pos==u.pos,"preview positions %d" % wave)
			_check(b._outside(u.pos,b.CENTER)==u.pos,"legal spawn %d" % wave)
			_check(u.pos.distance_to(b.START) > 70,"no contact on spawn %d" % wave)
			_check(u.speed < b.loadout.stats.speed * b.Skills.SCALE,"kiteable speed %d" % wave)
			for other in b.enemies:
				if other.id >= u.id: break
				_check(u.pos.distance_to(other.pos)>=56,"clear spawn %d" % wave)
		_check(captors==int(b.info.altar),"altar %d" % wave)
		_check(b.info.order==" → ".join(names),"cast order %d" % wave)
		_check(grades.basic==1 and grades.get("elite",0)==int(wave%5==3) \
			and grades.get("boss",0)==int(wave%5==0),"loot grades %d" % wave)
	return true

func _kite() -> bool:
	# One ordinary guard, no movement bonuses. Retreat after taking its first hit.
	var b = _build(1)
	b.start()
	var guard: Dictionary = b.enemies[0]
	for u in b.enemies:
		if u.id != guard.id: u.hp = 0.0
	b.hero.pos = Vector2(480,480)
	guard.pos = Vector2(426,480)
	var starting_health: float = guard.hp
	b.step(0.27)
	var after_hit: float = b.hero.hp
	_check(after_hit < b.hero.max_hp and guard.recovery > 0, "guard pauses after a hit")
	b.move_to(Vector2(810,480))
	b.step(2.0)
	_check(b.hero.pos.distance_to(guard.pos) > guard.range + 55, "retreat opens a firing window")
	b.stop()
	b.step(1.1)
	_check(guard.hp < starting_health and b.hero.hp >= after_hit, "kite and fire without taking a second hit")
	return true

func _pillars() -> bool:
	var b = _build(1)
	b.start()
	b.move_to(Vector2(1020,337))
	for i in 180:
		b.step(b.DT)
		_check(b.hero.pos.distance_to(b.PILLARS[1])>=46.99,"hero cannot walk through pillar")
	b.stop()
	b.hero.pos = Vector2(920,337)
	var guard: Dictionary = b.enemies[0]
	guard.pos = Vector2(720,337)
	for i in 220:
		b.step(b.DT)
		_check(guard.pos.distance_to(b.PILLARS[1])>=46.99,"guard stays outside pillar")
	_check(guard.pos.distance_to(b.hero.pos)<=61,"guard flanks pillar")
	var p = _build(4)
	p.start()
	var sniper: Dictionary = p.enemies[0]
	sniper.pos = Vector2(902,337)
	p.hero.pos = Vector2(735,337)
	p.focus(sniper.id)
	p.step(0.7)
	_check(p.bolts.is_empty() and p.target_hint()=="石柱遮挡","cannot shoot through cover")
	p.hero.pos = Vector2(766,226)
	p.step(0.7)
	_check(not p.bolts.is_empty(),"clear aim launches the bolt")
	p.hero.pos = Vector2(735,337)
	p.step(0.8)
	_check(sniper.hp<sniper.max_hp,"cover after release cannot recall the bolt")
	return true

func _threats() -> bool:
	var b = _build(13)
	b.start()
	var carrier := {}
	b.killed.connect(func(_id, _kind, grade): carrier[grade] = carrier.get(grade,0)+1)
	b.move_to(Vector2(1120,530))
	b.step(1.6)
	var held: float = b.capture
	var guard: Dictionary = b.enemies[0]
	guard.stun = 1.0
	b.step(0.5)
	_check(held>0 and b.capture==held,"stun pauses control")
	b.step(0.7)
	_check(b.capture>held,"control resumes from the same progress")
	var shot: Dictionary = b.enemies[1]
	_check(shot.cast=="snipe","warning belongs to living sniper")
	b._hit(shot,9999,true)
	b._hit(guard,9999,true)
	b._hit(guard,9999,true)
	var final_capture: float = b.capture
	b.step(1.1)
	_check(b.capture==final_capture and not b.capture_active(),"owner death releases altar")
	_check(shot.cast=="" and not b.damage_taken.has("物理狙击"),"dead caster loses its threat")
	for u in b.enemies:
		if u.hp > 0: b._hit(u,9999,true)
	b.step(0.1)
	_check(carrier.get("elite",0)==1 and carrier.get("basic",0)==1 and carrier.get("",0)==b.enemies.size()-2,
		"one signal per dead enemy including carriers")
	var a = _build(5)
	a.loadout.add_item(Shop.BKB)
	a.loadout.equip(0,0)
	a.start()
	a.step(3.55)
	_check(a.hero.stun>0 and not a.use_item(0) and a.loadout.item_cd(0)==0,"slam prevents late item use")
	return true

func _first_wave() -> bool:
	for geared in [false,true]:
		var run := Loadout.new()
		if geared: _check(run.buy(26) and run.equip(0),"equip starter")
		run.upgrade(1)
		var b := Battle.new(run,76)
		b.prepare(1)
		b.start()
		b.focus(2)
		b.step(1.35)
		_check(_cast(b,1),"first W")
		b.step(7.5)
		if not geared:
			_cast(b,1)
			b.step(7.5)
			_cast(b,1)
		b.step(60)
		print("first / gear=%s %s %.1fs hits=%s" % [geared,b.phase,b.clock,b.damage_taken])
		_check(b.phase=="won" and b.interrupts>0,"first-wave learning curve")
	return true

func _commands() -> bool:
	var b = _build(5)
	b.start()
	b.focus(2)
	b.move_to(b.START+Vector2(0,-10))
	b.step(0.25)
	_check(b.target_id==2 and not b.moving,"preserve priority while moving")
	b.cycle_target()
	_check(b.target_id==3 and _cast(b,0),"cycle and cast")
	b.step(0.3)
	b.stop()
	_check(b.hero.mp==b.hero.max_mp and b.hero.cd[0]==0,"cancelled windup is free")
	_cast(b,0)
	b.step(0.5)
	_check(b.target_id==3 and b.hero.cd[0]>0 and not b.effects.is_empty(),"release preserves focus")
	b.stop()
	b.step(0.6)
	_check(b.enemies[2].hp<b.enemies[2].max_hp,"launched Q survives stop")
	b.focus(1)
	_cast(b,3)
	b.step(0.9)
	_check(b.hero.cd[3]>60,"R enters cooldown")
	var remaining: float = b.hero.cd[3]
	for u in b.enemies: b._hit(u,9999,true)
	b.step(b.DT)
	_check(b.phase=="won" and b.hero.cd[0]==0,"clear resets short skills")
	b.prepare(6)
	b.step(300)
	_check(absf(b.hero.cd[3]-(remaining-20-b.DT))<0.001 and b.clock==0,"fixed 20s, no free time")
	return true

func _pursuit() -> bool:
	for melee in [false,true]:
		var b := Battle.new(Loadout.new(melee),42)
		b.prepare(1)
		b.start()
		var prey: Dictionary = b.enemies[0]
		for u in b.enemies:
			u.stun = 60.0
			if u.id != prey.id: u.hp = 0
		prey.pos = Vector2(970,337)
		prey.hp = 800
		b.hero.pos = Vector2(636,337)
		b.pursue(prey.id)
		b.step(0.5)
		b.move_to(Vector2(600,337))
		b.step(2.0)
		_check(not b.chasing and not b.moving and b.hero.pos.distance_to(Vector2(600,337)) < 0.1,"move cancels pursuit, even after stopping")
		b.pursue(prey.id)
		var clear := true
		var first_shot_pos := Vector2.INF
		for frame in 450:
			if frame % 10 == 0: b.pursue(prey.id)
			b.step(b.DT)
			if b.hero.pos.distance_to(b.PILLARS[1]) < 46.99: clear = false
			if first_shot_pos == Vector2.INF and b.target_hint().is_empty():
				first_shot_pos = b.hero.pos
		_check(clear and prey.hp < 800 and not b.is_blocked(b.hero.pos,prey.pos),"chase around cover, repeated click does not reset attack")
		_check(b.hero.pos == first_shot_pos,"stop as soon as target is in range and visible")
		prey.pos = Vector2(1030,515)
		b.hero.pos = Vector2(712,515)
		b.step(3.4)
		_check(absf(b.hero.pos.distance_to(prey.pos) - b.hero.range) < 2,"stop at edge of range on clear ground")
		b._hit(prey,9999,true)
		_check(not b.chasing and b.target_id == -1, "dead target clears pursuit")
	return true

func _vanguard() -> bool:
	var l := Loadout.new(true)
	for wave in range(1,7): l.reward(wave)
	for i in 4: _check(l.upgrade(i),"learn fighter skill %d"%i)
	var b := Battle.new(l,3)
	b.prepare(1)
	b.start()
	var h: Dictionary = b.hero
	for u in b.enemies:
		u.stun = 60
		u.hp = 1000.0
		u.armor = 0
	var front: Dictionary = b.enemies[0]
	var back: Dictionary = b.enemies[1]
	front.pos = h.pos + Vector2(0,-92)
	back.pos = h.pos + Vector2(0,92)
	b.focus(back.id)
	_check(b.cast_at(0,front.pos),"attack a direction other than the lock")
	b.step(0.27)
	_check(front.hp == 895 and back.hp == 1000,"arc has a front and a back")
	_check(not b.cast_at(1,b.PILLARS[0]),"cannot land in a pillar")
	var landing := Vector2(688,256)
	b.pursue(back.id)
	front.cast = "heal"
	_check(b.cast_at(1,landing),"leap to selected ground")
	b.step(0.45)
	_check(not b.chasing and b.target_id == back.id,"leap can disengage without losing focus")
	_check(h.pos == landing and b.interrupts == 1 and front.hp == 810,"leap lands, damages and interrupts")
	_check(not b.cast_at(3,h.pos,-1) and not b.cast_at(3,back.pos,back.id),"R rejects ground and distant units")
	back.pos = landing + Vector2(0,60)
	front.pos = landing + Vector2(60,0)
	_check(b.cast_at(3,front.pos,front.id),"choose an R target without changing focus")
	b.step(0.4)
	_check(front.hp == 460 and back.hp == 825 and b.target_id == back.id,"primary and half splash")
	h.hp -= 60.0
	var hp: float = h.hp
	front.hp = 20.0
	b.Vanguard.strike(b,front)
	_check(is_equal_approx(h.hp,hp+1.0),"passive heals actual damage only, no overkill")
	b.prepare(1)
	l.add_item(Shop.SCEPTER)
	l.equip(0)
	b.start()
	h.cd[3] = 0.0
	h.mp = h.max_mp
	for u in b.enemies:
		u.hp = 1000.0
		u.armor = 0
		u.stun = 1.0
	front = b.enemies[0]
	back = b.enemies[1]
	front.pos = h.pos+Vector2(60,0)
	back.pos = h.pos+Vector2(0,60)
	b.cast_at(3,front.pos,front.id)
	b.step(0.4)
	_check(front.hp == 650 and back.hp == 650,"scepter upgrades splash to full damage")
	return true

func _supplies() -> bool:
	var b = _build(1)
	var l = b.loadout
	_check(not b.use_potion(0) and not b.use_potion(1) and l.potions == [2,2],"full bars waste no potions")
	b.hero.hp *= 0.23
	b.hero.mp *= 0.12
	for i in 5:
		if i == 0: l.add_item(26)
		l.equip(0,3)
		b.sync_stats()
		l.unequip(3)
		b.sync_stats()
	_check(is_equal_approx(b.hero.hp,0.23*b.hero.max_hp) and is_equal_approx(b.hero.mp,0.12*b.hero.max_mp),"no health or mana from cycling gear")
	_check(b.use_potion(1) and not b.use_potion(0),"shared cooldown starts in preparation")
	b.step(4.0)
	b.start()
	_check(not b.use_potion(0) and b.potion_cd == 4.0,"cooldown crosses into battle")
	b.step(4.1)
	_check(b.use_potion(0) and l.potions == [1,1],"can use a potion again after eight seconds")
	b.potion_cd = 0.0
	b.hero.stun = 1.0
	_check(not b.use_potion(1) and l.potions == [1,1],"stun prevents wasting a dose")
	b.hero.stun = 0.0
	b.hero.mp = b.hero.max_mp - 1.0
	_check(b.use_potion(1) and is_equal_approx(b.hero.mp,b.hero.max_mp),"clamp at maximum")
	b.potion_cd = 0.0
	b.hero.mp = 0.0
	_check(not b.use_potion(1) and l.potions[1] == 0,"cannot use an empty stack")
	return true

func _duel() -> bool:
	for method in ["outside", "stun", "immune", "late", "tie", "exposed", "idle"]:
		var b = _build(13)
		var run = b.loadout
		_check(run.buy(Shop.BKB) and run.equip(0,0),"same item for every strategy")
		b.start()
		# The same build and initial positions are used for all scenarios.
		if method=="idle":
			b.step(60)
			_check(b.phase=="lost","automatic attacks alone leave threats unresolved")
		elif method=="outside":
			b.move_to(Vector2(1100,500))
			b.step(4)
			b.move_to(Vector2(1130,160))
			b.step(8)
			_check(b.phase=="lost" and b.capture==8,"edge kiting loses the altar")
		elif method=="exposed":
			b.use_item(0)
			b.step(3.65)
			_check(b.damage_taken.has("物理狙击"),"immunity never stops physical fire")
		else:
			b.move_to(Vector2(770,389))
			b.step(3.55)
			_check(b.blocked_shots==1 and not b.damage_taken.has("物理狙击"),"first shot blocked")
			b.move_to(b.CENTER)
			b.step(1.4)
			var at_return: float = b.capture
			b.focus(3)
			if method=="late": b.step(0.90)
			if method=="tie": b.step(0.80)
			if method=="immune": _check(b.use_item(0),"activate BKB")
			else: _check(_cast(b,1),"W in range")
			b.step(6.8-b.clock)
			_check(is_equal_approx(b.capture,at_return),"altar paused on return")
			_check(b.damage_taken.has("魔法爆发")== (method in ["late","tie"]),"curse timing "+method)
			if method=="stun":
				_check(b.interrupts==1,"one interrupt")
				_pilot(b)
				_check(b.phase=="won","winning counterplay")
		print("wave 13 / %s: phase=%s  capture=%.2f  hits=%s" % [method,b.phase,b.capture,b.damage_taken])
	return true

func _pilot(b) -> void:
	# Make only player commands. No item drops or favourite rare item needed.
	for frame in 900:
		if b.phase!="fight": break
		var threat := {}
		var chosen := {}
		var score := INF
		for u in b.enemies:
			if u.hp<=0: continue
			if u.cast!="": threat = u
			var range_px: float = b.hero.pos.distance_to(u.pos)
			var priority: float = 0 if u.kind in ["caster","healer"] else 1
			if range_px>b.hero.range: priority+=2
			if u.captor and b.loadout.melee: priority = -1
			if priority<score:
				chosen = u
				score = priority
		if chosen.is_empty(): break
		if b.hero.cast=="" and b.hero.stun<=0:
			if b.potion_cd <= 0:
				if b.hero.hp < 0.45 * b.hero.max_hp and b.loadout.potions[0] > 0:
					b.use_potion(0)
				elif b.hero.mp < 0.20 * b.hero.max_mp and b.loadout.potions[1] > 0:
					b.use_potion(1)
			if not threat.is_empty() and b.hero.pos.distance_to(threat.pos)<=b.reach(1) \
				and threat.cast_left>=1.05 and b.hero.cd[1]<=0 and b.loadout.ranks[1]>0 \
				and b.hero.mp>=b.cost(1):
				b.cast_at(1,threat.pos)
			else:
				if b.target_id != chosen.id or not b.chasing: b.pursue(chosen.id)
				var distance: float = b.hero.pos.distance_to(chosen.pos)
				if distance<=b.hero.range and not b.is_blocked(b.hero.pos,chosen.pos):
					if chosen.kind=="boss" and _cast(b,3): pass
					elif _cast(b,0): pass
					elif not b.loadout.melee and b.loadout.ranks[2]>0 and b.hero.stacks==0 and b.clock>4: _cast(b,1)
		b.step(0.1)

func _campaign() -> bool:
	for melee in [false,true]:
		if not _run_campaign(melee): return false
	return true

func _run_campaign(melee: bool) -> bool:
	var run := Loadout.new(melee)
	var b := Battle.new(run,42)
	for wave in range(1,31):
		_allocate(run)
		if wave in [1,5,9]:
			var id: int = {1:24 if melee else 26,5:85,9:73 if melee else 74}[wave]
			_check(run.buy(id) and run.equip(0),"basic shop path")
		b.prepare(wave)
		b.start()
		_pilot(b)
		print("melee=%s wave %02d  level=%d  time=%.1f  %s  HP=%d/%d MP=%d/%d potions=%s incoming=%s" % [
			melee,wave,run.level,b.clock,b.phase,b.hero.hp,b.hero.max_hp,b.hero.mp,b.hero.max_mp,run.potions,b.damage_taken])
		_check(b.phase=="won","campaign clears %d (melee=%s)" % [wave,melee])
		if b.phase!="won": return false
		run.reward(wave)
	return true
