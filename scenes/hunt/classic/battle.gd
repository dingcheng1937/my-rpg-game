extends "res://scenes/hunt/classic/wilderness.gd"
## A pursuer is still a single captain in its original group, but attacks
## and casts through the same hero data and combat rules as the player.
const Items = preload("res://scenes/hunt/items.gd")
const THINK := 0.18
const SECTOR := Vector2(400,300)
var waves: Array[Dictionary] = []


func prepare_drill(turn: int) -> void:
	if phase!="ready" or turn not in [1,2]: return
	training = turn
	next_boss_at = BOSS_INTERVAL*turn
	clock = next_boss_at - 2.0
	loadout.level = 4+turn*3
	loadout.xp = loadout.Lane.EXPERIENCE.total_xp[loadout.level-1]
	var preset: Dictionary = Profiles.PRACTICE[loadout.profile.practice]
	loadout.souls = preset.get("souls",0)
	loadout.known.clear()
	for action in preset.ranks:
		var rank: int = preset.ranks[action][turn-1]
		if rank>0: loadout.known[action] = rank
	_equip_plan(loadout,preset.slots)
	loadout.claim(35,0)
	loadout.claim(31,1)
	loadout.claim(78,2)
	loadout.claim(62,4)
	if turn == 2: loadout.claim(59,5)
	skill_changed()
	hero.dir = Vector2.UP
	start()


func _equip_plan(run: A, slots: Array) -> void:
	for i in slots.size():
		run.slots[i] = slots[i] if run.learned_rank(slots[i])>0 else -1
	run.sync_skills()


func _spawn(boss: bool, old := Vector2.ZERO) -> bool:
	# Only the practice opener approaches from a fixed, unobstructed lane.
	if boss and training>0 and waves.is_empty():
		_create_squad(SPAWN+Vector2(194,-316),Groups.level_for(self,_rng,true),true)
		return true
	return super(boss,old)


func _create_squad(p: Vector2, level: int, boss: bool, lineup := "", fixed_camp := false) -> Dictionary:
	var group := super(p,level,boss,lineup,fixed_camp)
	if not boss or fixed_camp: return group
	var u: Dictionary = group.members[0]
	var turn := maxi(1,roundi((level-5)/3.0)+1)
	var key_id: String = Profiles.PURSUERS[(turn-1)%Profiles.PURSUERS.size()]
	var run := A.new()
	run.start_build(run.roster().find(key_id),group.id)
	run.level = mini(25,level)
	run.xp = run.Lane.EXPERIENCE.total_xp[run.level-1]
	var setup: Dictionary = run.profile.pursuit
	var plan: Array = setup.order
	var groups: Array = run.profile.groups
	run.known.clear()
	for i in mini(plan.size(),mini(run.level,14)+(1 if run.level>=16 else 0)):
		var key: int = groups[plan[i]]
		run.known[key] = run.known.get(key,0)+1
	_equip_plan(run,setup.slots)
	# Real inventory bonuses only. Do not add the v4 boss's base health
	# or elite warning damage multiplier on top of a hero spell.
	var equipment: Array = setup.early if turn<3 else setup.late
	for i in equipment.size(): run.claim(equipment[i],i)
	group.trail = _sector(hero.pos)
	group.search_goal = group.trail
	group.search_step = 0
	group.search_until = clock+8.0
	group.last_seen = -INF
	group.found = false
	group.wave = turn
	group.level = run.level
	group.title = run.hero_title()
	u.build = run
	u.hero_id = run.hero_id
	u.name = group.title
	u.hero_item = equipment[0]
	u.hero_skill = setup.skills
	u.hero_tip = setup.tip
	u.level = run.level
	u.champion = true
	u.melee = run.melee
	u.cd = [0.0,0.0,0.0,0.0]
	u.stacks = 0
	u.stack_left = 0.0
	u.immune = 0.0
	u.fired = 0
	u.next_cast = clock+0.5
	u.think_at = 0.0
	u.threat_scale = 1.0
	u.special = ""
	u.max_hp = run.stats.max_hp
	u.max_mp = run.stats.max_mp
	u.hp = u.max_hp
	u.mp = u.max_mp
	_sync_pursuer(u)
	u.record = {"hero":u.name,"level":u.level,"at":clock,"gear":equipment,
		"hp":u.max_hp,"spells":[],"defeated_at":-1.0,"cleared_at":-1.0}
	if waves.size()>=32: waves.pop_front()
	waves.append(u.record)
	group.record = u.record
	notice.emit("第 %d 轮追猎  ·  Lv.%d %s率队出发" % [turn,u.level,u.name])
	return group


func _sync_pursuer(u: Dictionary) -> void:
	var stats: Dictionary = u.build.stats
	u.speed = stats.speed*SCALE
	u.range = stats.range*SCALE
	u.dmg = stats.dmg
	u.armor = stats.armor
	u.period = stats.period


func _sector(p: Vector2) -> Vector2:
	return ((p/SECTOR).floor()+Vector2(0.5,0.5))*SECTOR


func _track(group: Dictionary) -> void:
	# Sight belongs to this squad. Never read a hidden cursor or issue a
	# targeted attack against the moving coordinates of a lost player.
	group.found = false
	for member: Dictionary in group.members:
		if member.hp>0 and sees(member,hero):
			group.found = true
			group.last_seen = clock
			group.trail = hero.pos
			group.search_goal = hero.pos
			group.search_step = 0
			group.search_until = clock+5.0
			return
	if clock < group.search_until and group.pos.distance_to(group.search_goal)>34.0: return
	group.search_step += 1
	var radius := minf(1230.0,165.0+floorf(group.search_step/4.0)*190.0)
	var point: Vector2 = group.trail + Vector2.from_angle(group.search_step*2.39996)*radius
	group.search_goal = _outside(point,group.pos)
	group.search_until = clock+6.0


func _update_groups(dt: float) -> void:
	for group in squads:
		if group.has("wave"): _track(group)
	super(dt)


func _mob_step(u: Dictionary, dt: float) -> void:
	if not u.boss:
		super(u,dt)
		return
	var group: Dictionary = _by_squad[u.squad_id]
	if not group.has("wave"):
		super(u,dt)
		return
	if u.has("hero_id"):
		_pursue_as_hero(u,group,dt)
	elif not group.found and u.cast=="":
		u.windup = -1.0
		if u.stun<=0: _walk(u,group.search_goal,u.speed,dt)
	elif not group.found and u.cast=="snipe" and u.cast_left>EnemyAI.SHOT_LOCK:
		_cancel(u)
	else:
		super(u,dt)


func _pursue_as_hero(u: Dictionary, group: Dictionary, dt: float) -> void:
	var run: A = u.build
	u.moving = false
	Combat.tick_skills(u,dt)
	_sync_pursuer(u)
	u.hp = minf(u.max_hp,u.hp+run.stats.hp_regen*dt)
	u.mp = minf(u.max_mp,u.mp+run.stats.regen*dt)
	if u.stun>0 or u.get("item_invulnerable",false): return
	var visible := sees(u,hero)
	if u.cast!="":
		if u.get("item_silence",0.0)>0 or (u.action==Book.THUNDER and not visible):
			_cancel(u)
			return
		_enemy_cast_step(u,dt)
		return
	if not visible:
		u.windup = -1.0
		_walk(u,group.search_goal,u.speed,dt)
		return
	var offset: Vector2 = hero.pos-u.pos
	var distance := offset.length()
	# Wait to use the shorter-range stun before the longer wave. Without
	# this step an approaching mage would spend Q at max range every time.
	var stun_slot := run.slots.find(Book.SEAL)
	if stun_slot>=0 and stun_slot<4 and u.cd[stun_slot]<=EPS and u.mp>=_mana(u,stun_slot) \
			and hero.stun<=0.1 and hero.immune<=0 and u.get("item_silence",0.0)<=0 \
			and distance>run.skill_rows[Book.SEAL].reach and u.windup<0:
		_walk(u,hero.pos,u.speed,dt)
		return
	if u.think_at<=clock and u.next_cast<=clock and u.get("item_silence",0.0)<=0 and u.windup<0:
		var slot := _decide(u,distance)
		if slot>=0:
			if not Combat.face(u,offset.normalized(),dt): return
			var id: int = run.slots[slot]
			Combat.begin(self,u,slot,id,hero.pos,hero.id)
			if visible_at(u.pos): cue.emit("warn",u.pos,u.aim,u.cast_left)
			_enemy_cast_step(u,dt)
			return
		u.think_at = clock+THINK
	if distance>u.range:
		u.windup = -1.0
		_walk(u,hero.pos,u.speed,dt)
	elif not u.get("item_disarm",false) and u.recovery<=0:
		Combat.attack(self,u,hero,dt)


func _mana(u: Dictionary, slot: int) -> int:
	return Combat.price(u.build,u.build.slots[slot],u.build.ranks[slot])


func _decide(u: Dictionary, gap: float) -> int:
	var run: A = u.build
	var chosen := -1
	var score := INF
	for slot in 4:
		var action: int = run.slots[slot]
		if action<0 or u.cd[slot]>EPS or _mana(u,slot)>u.mp: continue
		var scepter: bool = action==Book.THUNDER and run.stats.scepter
		if hero.immune>0 and not scepter: continue
		var row: Dictionary = run.skill_rows[action]
		if action in A.RAZES:
			var error := absf(gap-row.reach)
			if error<=row.radius*0.91 and error<score:
				chosen = slot
				score = error
		elif action==A.NOVA:
			if gap<94 and run.souls>0: return slot
		elif gap <= Combat.reach(run,action):
			if action == Book.SEAL and hero.stun<=0.1: return slot
			if action == Book.THUNDER and (hero.hp<hero.max_hp*0.42 or scepter and hero.immune>0): return slot
			if chosen<0 or action==Book.WAVE: chosen = slot
	return chosen


func _enemy_cast_step(u: Dictionary, dt: float) -> void:
	var label: String = u.cast
	if not Combat.cast_step(self,u,dt): return
	u.next_cast = clock+0.26
	u.think_at = clock+THINK
	if u.record.spells.size()<32: u.record.spells.append(label)


func _defeated(u: Dictionary, group: Dictionary) -> void:
	if u.has("record"): u.record.defeated_at = clock
	super(u,group)


func _sweep() -> void:
	for pack in squads:
		if not pack.has("record"): continue
		var alive := false
		for u: Dictionary in pack.members:
			if u.hp>0: alive = true
		if not alive: pack.record.cleared_at = clock
	super()
