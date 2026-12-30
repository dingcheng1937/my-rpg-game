extends "res://scenes/frontline/battle.gd"
## One reproducible opening, played on the same lane as the continuous match.
## Only this scenario uses the 6.83d combat rolls and shared neutral encounter.

const OPEN := Rules.Data.OPENING
const CAMP := Vector2(640,210)
const PRESETS := [1,6,16]
const STOMP := OPEN.stomp
const SCALE := Skills.SCALE
const TICK := 1.0 / 60.0

var preset: int
var soul_flights: Array[Dictionary] = []
var records := [{"lane":0, "camp":0, "camps":0, "xp":0}, {"lane":0, "camp":0, "camps":0, "xp":0}]
var ticks := 0
var observed_camp_deaths := 0
var _aura_owner: Dictionary


func _init(id := "wind_hunter", level := 1) -> void:
	super(id,true)
	preset = level if level in PRESETS else 1
	_roll.seed = OPEN.seed
	next_wave = 0.0
	camp_timers.clear()
	_aura_owner = rival if _mage else hero
	for u in [hero,rival]:
		u.pos = Vector2(171 if u.team == 0 else 1109,483)
		u.home = u.pos
		var plan := Rival.MAGE_SKILLS if u.hero_id == "ninja_mage" else Rival.HUNTER_SKILLS
		# Advance through the same gates as live play. Level 1 deliberately leaves one point.
		var spent := 0
		for n in range(1,preset+1):
			if n > 1: _grant(u,u.pos,0,Rules.xp_needed(n-1))
			if preset > 1 and u.points > 0 and learn_for(u,plan[spent]): spent += 1
		u.hp = u.max_hp
		u.mp = u.max_mp
		records[u.team].xp = 0


func _stats(u: Dictionary, bag: Array) -> void:
	super(u,bag)
	var row: Dictionary = OPEN[u.hero_id]
	var base: Dictionary = Skills.HEROES[u.hero_id]
	u.armor += u.agility * (OPEN.armor_per_agi - 1.0/7.0)
	u.hp_regen += row.hp_regen - base.hp_regen
	u.dmg += _average(row) - base.dmg
	u.dmg_min = u.dmg - (row.sides-1)*row.dice*0.5
	u.dmg_max = u.dmg + (row.sides-1)*row.dice*0.5


func _spawn_wave(initial: bool) -> void:
	if not initial: return
	super(initial)
	for u in units:
		if u.kind not in LANE_UNITS: continue
		var row: Dictionary = OPEN[u.kind]
		# The map overrides edry's animation but leaves unec's original timing.
		var unec: bool = u.kind == "ranged" and u.team == 1
		u.attack_point = row.unec_point if unec else row.point
		u.dmg = _average(row)
		u.range = Rules.Data.CREEPS[u.kind].reach * SCALE
		u.missile = row.missile * SCALE
		u.swing_time = row.unec_back if unec else row.attack_back
		u.mp = row.mp
		u.max_mp = row.mp
		# Open a lane around the tower and keep the rear caster off the core.
		if u.kind == "melee":
			u.pos.x += 38 if u.team == 0 else -38
			u.pos.y = LANE + (u.pos.y-LANE)*1.375
		else:
			u.pos.x += 29 if u.team == 0 else -29
		u.home = u.pos


func _spawn_camp(_i: int) -> void:
	for kind in ["outrunner","khan"]:
		var row: Dictionary = OPEN[kind]
		var pos := CAMP + Vector2(0,32 if kind == "outrunner" else -22)
		var u := _unit(kind,2,pos,row.hp,_average(row),row.speed*SCALE,row.reach*SCALE,row.period)
		u.camp = 0
		u.level = row.level
		u.armor = row.armor
		u.attack_point = row.point
		u.swing_time = row.attack_back
		u.mp = row.mp
		u.max_mp = row.mp
		u.stomp_left = -1.0
		u.stomp_cd = 0.0
		u.returning = false
		u.outside = 0.0
		u.dir = Vector2.DOWN


func buy_for(_u: Dictionary, _index: int, _variant := -1) -> bool:
	return false


func sell(_slot: int) -> bool:
	return false


func _grant(u: Dictionary, pos: Vector2, gold: int, experience: int, reliable := false) -> void:
	records[u.team].xp += experience
	super(u,pos,gold,experience,reliable)


func _lane_reward(u: Dictionary, source: Dictionary) -> void:
	var prior := coins if u.team == 1 else rival_coins
	super(u,source)
	records[1-u.team].lane += (coins if u.team == 1 else rival_coins) - prior


func _camp_reward(u: Dictionary, source: Dictionary) -> void:
	if visible_to(0,u): observed_camp_deaths += 1
	var row: Dictionary = OPEN[u.kind]
	var receivers := []
	for h in [hero,rival]:
		if h.hp > 0 and h.pos.distance_to(u.pos) <= Rules.XP_RANGE * SCALE:
			receivers.append(h)
	var share := floori(float(row.xp)/receivers.size()) if not receivers.is_empty() else 0
	for h in [hero,rival]:
		var bounty := 0
		if h.id == source.get("id",-1) and h.buyback_penalty <= 0:
			bounty = row.gold + _dice(row.gold_dice,row.gold_sides)
			records[h.team].camp += bounty
			records[h.team].camps += 1
			if h.team == 0: kills += 1
		_grant(h,center(u),bounty,share if h in receivers else 0)
	if hero in receivers:
		var label := "半人马可汗" if u.kind == "khan" else "半人马先行者"
		message.emit("%s  ·  经验 +%d%s" % [label,share,"  ·  双方平分" if receivers.size() == 2 else ""])


func _average(row: Dictionary) -> float:
	return row.base + row.dice * (row.sides + 1) * 0.5


func _dice(count: int, sides: int) -> int:
	var value := 0
	for die in count: value += _roll.randi_range(1,sides)
	return value


func _attack_damage(u: Dictionary, v: Dictionary) -> float:
	if u.building: return super(u,v)
	var row: Dictionary = OPEN[u.hero_id if u.kind == "hero" else u.kind]
	var raw: float = u.dmg - _average(row) + row.base + _dice(row.dice,row.sides)
	if u.kind == "khan": return raw * (0.4 if v.building else 1.0)
	var kind: String = "melee" if u.kind == "outrunner" else u.kind
	if v.team == 2: # Heavy armor, from the inherited centaur objects.
		return raw * {"melee":1.25,"ranged":0.75}.get(kind,1.0)
	return raw * Rules.attack_multiplier(kind,v.kind)


func _collect(u: Dictionary, source: Dictionary) -> void:
	if source.hero_id != "wind_hunter" or source.hp <= 0 or source.ranks[1] == 0: return
	if source.souls >= Skills.CHARGE_LIMIT[source.ranks[1]-1]: return
	soul_flights.append({"pos":u.pos,"dest":source.id,"elapsed":0.0,
		"count":Skills.CHARGE_ON_KILL if u.kind == "hero" else Skills.CHARGE_ON_CREEP})


func _souls(dt: float) -> void:
	var stride: float = OPEN.soul_speed * SCALE * OPEN.soul_tick
	for i in range(soul_flights.size()-1,-1,-1):
		var flight := soul_flights[i]
		var owner: Dictionary = _ids[flight.dest]
		if owner.hp <= 0:
			soul_flights.remove_at(i)
			continue
		flight.elapsed += dt
		while flight.elapsed + 0.000001 >= OPEN.soul_tick:
			flight.elapsed -= OPEN.soul_tick
			flight.pos = flight.pos.move_toward(owner.pos,stride)
			# Projectile_HomingOnTick tests one remaining stride AFTER advancing.
			if flight.pos.distance_to(owner.pos) <= stride + 0.0001:
				_gain_plumes(owner,flight.count)
				if visible_to(0,owner): cue.emit("soul_arrive",center(owner),Vector2.ZERO,flight.count)
				soul_flights.remove_at(i)
				break


func _inside_aura(v: Dictionary) -> bool:
	return not v.building and v.team != _aura_owner.team and _aura_owner.hp > 0 and _aura_owner.ranks[2] > 0 \
			and _aura_owner.pos.distance_to(v.pos) <= Skills.AURA_RANGE


func armor_of(v: Dictionary) -> float:
	if _inside_aura(v): return v.armor - Skills.AURA_REDUCTION[_aura_owner.ranks[2]-1]
	return v.armor - v.get("shred",0.0)


func _world_step(dt: float) -> void:
	ticks += 1
	_souls(dt)
	for u in units:
		if u.timer < dt+0.000001: u.timer = 0.0
		if u.building or u.hp <= 0: continue
		if _inside_aura(u):
			u.shred = Skills.AURA_REDUCTION[_aura_owner.ranks[2]-1]
			u.shred_left = OPEN.aura_hero if u.kind == "hero" else OPEN.aura_unit
		elif u.get("shred",0) > 0:
			u.shred_left -= dt
			if u.shred_left <= 0.00001: u.shred = 0
		if u.kind != "hero":
			u.hp = minf(u.max_hp,u.hp + OPEN[u.kind].hp_regen * dt)
		if u.team == 2: u.stomp_cd = maxf(0.0,u.stomp_cd-dt)
	for cds in [cooldowns,rival_cooldowns]:
		for i in 4:
			if cds[i] <= dt+0.000001: cds[i] = 0.0


func is_day() -> bool:
	return fmod(clock,OPEN.day_seconds*2.0) < OPEN.day_seconds


func visible_at(team: int, pos: Vector2) -> bool:
	if phase != "fight": return true
	var day := is_day()
	for u in units:
		if u.team != team or u.hp <= 0: continue
		var sight: float = OPEN.creep_day if day else OPEN.creep_night
		if u.kind == "hero": sight = OPEN.hero_day if day else OPEN.hero_night
		if u.pos.distance_squared_to(pos) <= (sight*SCALE)*(sight*SCALE): return true
	return false


func _in_camp(_u: Dictionary, _team := 0) -> bool:
	# Explicit attacks and spells use normal reach, including when pulling.
	return true


func _can_acquire_neutral(u: Dictionary, v: Dictionary) -> bool:
	if u.building or v.returning or v.target < 0: return false
	return u.kind != "hero" or v.target == u.id


func _draw_aggro(u: Dictionary) -> void:
	if u.aggro_wait > 0: return
	u.aggro_wait = OPEN.aggro_cd
	for defender in units:
		if defender.team == u.team or defender.team == 2 or defender.kind == "hero" or defender.hp <= 0: continue
		var limit: float = defender.range if defender.building else OPEN.aggro_range*SCALE
		if defender.pos.distance_to(u.pos) > limit: continue
		if defender.target != u.id: defender.windup = -1.0
		defender.target = u.id
		defender.aggro = OPEN.aggro_seconds


func _alert(target: Dictionary) -> void:
	for member in units:
		if member.team != 2 or member.returning or member.hp <= 0: continue
		if member.target != target.id:
			member.windup = -1.0
			member.target = target.id
		member.aggro = OPEN.aggro_seconds


func _damage(source: Dictionary, v: Dictionary, amount: float, spell := false, pure := false) -> void:
	var before: float = v.hp
	super(source,v,amount,spell,pure)
	if v.hp >= before: return
	if v.team == 2 and not v.returning and source.get("hp",0) > 0 and not source.building:
		_alert(source)
	elif source.team == 2 and v.kind in LANE_UNITS and v.aggro <= 0:
		v.target = source.id
		v.aggro = OPEN.aggro_seconds
		v.windup = -1.0


func _unit_step(u: Dictionary, dt: float) -> void:
	if u.team != 2:
		super(u,dt)
		return
	if u.stomp_left >= 0.0:
		u.stomp_left -= dt
		if u.stomp_left <= 0.00001: _stomp(u)
		return
	var guard: float = OPEN.guard_distance*SCALE
	if u.pos.distance_to(u.home) > guard:
		u.outside += dt
		if u.outside >= OPEN.return_time:
			u.returning = true
			u.windup = -1.0
			u.target = -1
	else:
		u.outside = 0.0
	if u.returning:
		_walk(u,u.home,dt)
		if u.pos.distance_to(u.home) < 3.0: u.returning = false
		return
	var visitor: Dictionary = _ids.get(u.target,{})
	if visitor.is_empty() or visitor.hp <= 0 or u.pos.distance_to(visitor.pos) > guard*1.5:
		u.target = -1
		u.windup = -1.0
		visitor = {}
		var distance: float = OPEN[u.kind].acquire * SCALE
		for v in units:
			if v.team == 2 or v.building or v.hp <= 0: continue
			var gap: float = u.pos.distance_to(v.pos)
			if gap <= distance:
				distance = gap
				visitor = v
		if not visitor.is_empty(): _alert(visitor)
	if visitor.is_empty():
		_walk(u,u.home,dt)
		return
	if u.kind == "khan" and u.mp >= STOMP.cost and u.stomp_cd <= 0.00001 and _should_stomp(u):
		u.stomp_left = STOMP.windup
		u.windup = -1.0
		u.swing_left = 0.0
	elif u.pos.distance_to(visitor.pos) > u.range:
		u.windup = -1.0
		_walk(u,visitor.pos,dt)
	else:
		_attack(u,visitor,dt)


func _stomp_victim(u: Dictionary, v: Dictionary) -> bool:
	return v.team != 2 and v.hp > 0 and not v.building and v.get("immune",0.0) <= 0.0 \
			and u.pos.distance_to(v.pos) <= STOMP.radius * SCALE


func _should_stomp(u: Dictionary) -> bool:
	var count := 0
	for v in units:
		if _stomp_victim(u,v):
			count += 1
			if count >= 2: return true
	return false


func _stomp(u: Dictionary) -> void:
	u.stomp_left = -1.0
	u.stomp_cd = STOMP.cooldown
	u.mp -= STOMP.cost
	u.fired += 1
	u.swing_left = u.swing_time
	if visible_to(0,u):
		cue.emit("stomp",u.pos,Vector2.ZERO,STOMP.radius*SCALE)
		audio.emit("hit")
	for v in units:
		if not _stomp_victim(u,v): continue
		_stun(v,STOMP.hero_stun if v.kind == "hero" else STOMP.unit_stun)
		_damage(u,v,STOMP.damage,true)


func _radius(u: Dictionary) -> float:
	if u.building: return 28.0 if u.kind == "tower" else 36.0
	match u.kind:
		"hero", "khan": return 14.0
		"outrunner": return 12.0
	return 13.0


func _move_goal(pos: Vector2) -> Vector2:
	var goal := super(pos)
	# A click inside a friendly tower or core should finish at the base of the
	# structure. Otherwise collision pushes the hero back on every tick forever.
	for v in units:
		if not v.building or v.hp <= 0: continue
		var gap := _radius(hero) + _radius(v)
		if goal.distance_to(v.pos) >= gap: continue
		var direction: Vector2 = v.pos.direction_to(hero.pos)
		if direction.is_zero_approx(): direction = Vector2.RIGHT
		return (v.pos + direction*(gap+0.25)).clamp(BOUNDS.position, BOUNDS.end)
	return goal


func _walk(u: Dictionary, point: Vector2, dt: float) -> void:
	# Route around an occupied point. Keep steering on one side of a unit until
	# its centre is behind us, so straight-line clicks don't oscillate in a wave.
	var ahead: Vector2 = u.pos.direction_to(point)
	var nearest := INF
	var steer := point
	for v in units:
		if u.id == v.id or v.hp <= 0: continue
		var offset: Vector2 = v.pos-u.pos
		var along := ahead.dot(offset)
		var gap := _radius(u)+_radius(v)
		if along <= 0 or along > gap + 10.0 or along >= nearest: continue
		if offset.length_squared() > (gap+12.0)*(gap+12.0): continue
		if point.distance_to(v.pos) < gap: continue
		var across := ahead.orthogonal().dot(offset)
		if absf(across) >= gap: continue
		var side := -1.0 if across > 0 else 1.0
		steer = v.pos + ahead.orthogonal() * side * (gap+4.0)
		if not BOUNDS.has_point(steer): steer = v.pos - ahead.orthogonal()*side*(gap+4.0)
		nearest = along
	super(u,steer,dt)


func _separate(_dt: float) -> void:
	for i in units.size():
		var a: Dictionary = units[i]
		if a.hp <= 0: continue
		for j in range(i+1,units.size()):
			var v: Dictionary = units[j]
			if v.hp <= 0 or (a.building and v.building): continue
			if absf(a.pos.x - v.pos.x) > 64.0: continue
			var delta: Vector2 = v.pos-a.pos
			var gap := _radius(a)+_radius(v)
			if delta.length_squared() >= gap*gap: continue
			var normal := delta.normalized() if delta.length_squared() > 0.0001 else Vector2.UP
			var push := normal*(gap-delta.length())
			var share := 0.5
			if a.building or (not v.building and not a.moving and v.moving): share = 0.0
			elif v.building or (not v.moving and a.moving): share = 1.0
			a.pos = (a.pos-push*share).clamp(BOUNDS.position,BOUNDS.end)
			v.pos = (v.pos+push*(1.0-share)).clamp(BOUNDS.position,BOUNDS.end)
