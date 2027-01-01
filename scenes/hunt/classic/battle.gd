extends "res://scenes/hunt/classic/wilderness.gd"
## A pursuer is still a single captain in its original group, but attacks
## and casts through the same hero data and combat rules as the player.
const Items = preload("res://scenes/hunt/items.gd")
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
	Encounters683.equip_plan(loadout,preset.slots)
	loadout.claim(35,0)
	loadout.claim(31,1)
	loadout.claim(78,2)
	loadout.claim(62,4)
	if turn == 2: loadout.claim(59,5)
	skill_changed()
	hero.dir = Vector2.UP
	start()


func _spawn(boss: bool, old := Vector2.ZERO) -> bool:
	# Only the practice opener approaches from a fixed, unobstructed lane.
	if boss and training>0 and waves.is_empty():
		_create_squad(SPAWN+Vector2(194,-316),Groups.level_for(self,_rng,true),true)
		return true
	return super(boss,old)


func _create_squad(p: Vector2, level: int, boss: bool, lineup := "", fixed_camp := false) -> Dictionary:
	var group := super(p,level,boss,lineup,fixed_camp)
	if not boss or fixed_camp: return group
	var turn := maxi(1,roundi((level-5)/3.0)+1)
	var u := Encounters683.captain(group,turn,level,clock)
	group.trail = _sector(hero.pos)
	group.search_goal = group.trail
	group.search_step = 0
	group.search_until = clock+8.0
	group.last_seen = -INF
	group.found = false
	if waves.size()>=32: waves.pop_front()
	waves.append(u.record)
	notice.emit("第 %d 轮追猎  ·  Lv.%d %s率队出发" % [turn,u.level,u.name])
	return group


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
		Encounters683.pursue(self,u,group.search_goal,dt)
	elif not group.found and u.cast=="":
		u.windup = -1.0
		if u.stun<=0: _walk(u,group.search_goal,u.speed,dt)
	elif not group.found and u.cast=="snipe" and u.cast_left>EnemyAI.SHOT_LOCK:
		_cancel(u)
	else:
		super(u,dt)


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
