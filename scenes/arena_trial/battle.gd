extends RefCounted

const Core = preload("res://combat/core.gd")
var combat_core := Core.new()
## Combat uses feet coordinates everywhere. A cast belongs to its owner until
## release; hit checks after release belong to the projectile or spell instead.
signal cue(kind: String, pos: Vector2, to: Vector2, value: float)
signal notice(text: String)
signal killed(id: int, kind: String, grade: String)

const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const Skills = preload("res://scenes/frontline/abilities.gd")
const Vanguard = preload("res://scenes/arena_trial/vanguard.gd")
const CLEAR_RESTORE := 0.30
const POTION_CD := 8.0
const BOUNDS := Rect2(55,132,1170,415)
const CENTER := Vector2(640,337)
const PILLARS := [Vector2(459,337),Vector2(821,337)]
const PILLAR_RADIUS := 35.0
const FOOT_CLEARANCE := 12.0
const ALTAR_RADIUS := 90.0
const SLAM_RADIUS := 100.0
const CAPTURE_LIMIT := 8.0
const DT := 1.0/60.0
const EPS := 0.00001
const SPELL_KEYS := ["q","w","e","r"]
const START := Vector2(640,365)

var hero: Dictionary
var enemies: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var info: Dictionary
var wave := 0
var phase := "ready"
var clock := 0.0
var capture := 0.0
var target_id := -1
var chasing := false
var potion_cd := 0.0
var last_event := ""
var moving := false
var destination := START
var damage_taken := {}
var interrupts := 0
var blocked_shots := 0
var loadout
var _rng := RandomNumberGenerator.new()
var _last_cast := -100.0
var _captor := {}
var _remainder := 0.0

func _init(run, seed_value := -1) -> void:
	loadout = run
	if seed_value >= 0: _rng.seed = seed_value
	else: _rng.randomize()
	hero = _actor(0, "hero", START)
	hero.merge({"name":"烬林术士", "cd":[0.0,0.0,0.0,0.0], "immune":0.0,
		"drum":0.0, "stacks":0, "stack_left":0.0, "max_hp":0.0, "max_mp":0.0})
	sync_stats()

func _actor(id: int, kind: String, pos: Vector2) -> Dictionary:
	return {"id":id, "kind":kind, "pos":pos, "dir":Vector2.UP if id==0 else pos.direction_to(START),
		"moving":false, "stun":0.0, "flash":0.0, "windup":-1.0, "timer":0.0, "aim":pos,
		"cast":"", "cast_left":0.0, "cast_time":0.0, "cast_id":-1, "recovery":0.0}

func prepare(number: int) -> void:
	wave = maxi(1,number)
	info = Encounters.build(wave,_rng)
	phase = "ready"
	clock = 0.0
	_remainder = 0.0
	_last_cast = -100.0
	last_event = ""
	capture = 0.0
	_captor = {}
	damage_taken.clear()
	interrupts = 0
	blocked_shots = 0
	target_id = -1
	chasing = false
	moving = false
	destination = START
	enemies.clear()
	bolts.clear()
	effects.clear()
	hero.merge(_actor(0,"hero",START),true)
	hero.stacks = 0
	hero.stack_left = 0.0
	loadout.clear_buffs()
	sync_stats()
	for entry in info.units:
		var u := _actor(entry.id,entry.kind,entry.pos)
		u.merge(entry)
		u.wait_for_shot = u.kind=="sniper"
		if u.captor: _captor = u
		enemies.append(u)

func sync_stats() -> void:
	var stats: Dictionary = loadout.stats
	hero.name = "铁誓卫士" if loadout.melee else "烬林术士"
	# Initialise once. Rebuilding the shop, switching equipment or levelling
	# must never grant a second heal. Don't round the underlying fractions.
	if hero.max_hp != stats.max_hp:
		hero.hp = stats.max_hp * (hero.hp / float(hero.max_hp) if hero.max_hp > 0 else 1.0)
		hero.max_hp = stats.max_hp
	if hero.max_mp != stats.max_mp:
		hero.mp = stats.max_mp * (hero.mp / float(hero.max_mp) if hero.max_mp > 0 else 1.0)
		hero.max_mp = stats.max_mp
	hero.range = stats.range * Skills.SCALE
	hero.immune = loadout.immune
	hero.drum = loadout.drum_buff

func start() -> void:
	if phase != "ready" or enemies.is_empty(): return
	sync_stats()
	phase = "fight"

func enemy(id: int) -> Dictionary:
	if id <= 0 or id > enemies.size() or enemies[id-1].hp <= 0: return {}
	return enemies[id-1]

func pick(pos: Vector2) -> int:
	var choice := -1
	var nearest := INF
	for u in enemies:
		if u.hp <= 0: continue
		var height := 37.0 if u.kind=="boss" else 24.0
		var dist := pos.distance_to(u.pos - Vector2(0,height))
		if dist < nearest and dist <= height+10:
			nearest = dist
			choice = u.id
	return choice

func focus(id: int) -> void:
	if phase not in ["ready","fight"]: return
	var u := enemy(id)
	if u.is_empty(): return
	if target_id != id: hero.windup = -1.0
	chasing = false
	target_id = id
	cue.emit("focus",u.pos,u.pos,0.0)

func pursue(id: int) -> void:
	if enemy(id).is_empty(): return
	if phase == "fight":
		# Repeating an attack command on the same unit preserves attack progress.
		if target_id != id or moving or hero.cast != "": stop()
		focus(id)
		chasing = true
	else:
		focus(id)

func cycle_target() -> void:
	for i in enemies.size():
		var id := 1 + ((maxi(target_id,0) + i) % enemies.size())
		if not enemy(id).is_empty():
			focus(id)
			return

func target_hint() -> String:
	var u := enemy(target_id)
	if u.is_empty(): return ""
	if is_blocked(hero.pos,u.pos): return "石柱遮挡"
	if hero.pos.distance_to(u.pos) > hero.range: return "超出射程"
	return ""

func is_blocked(a: Vector2, b: Vector2) -> bool:
	for pillar in PILLARS:
		if Geometry2D.get_closest_point_to_segment(pillar,a,b).distance_to(pillar) <= PILLAR_RADIUS:
			return true
	return false

func capture_active() -> bool:
	return phase=="fight" and not _captor.is_empty() and _captor.hp > 0 and _captor.stun <= 0 \
		and CENTER.distance_to(_captor.pos) <= ALTAR_RADIUS and CENTER.distance_to(hero.pos) > ALTAR_RADIUS

func _nearest(require_shot := false) -> Dictionary:
	var locked := enemy(target_id)
	if not locked.is_empty(): return locked
	var best := {}
	var distance := INF
	for u in enemies:
		if u.hp <= 0 or (require_shot and is_blocked(hero.pos,u.pos)): continue
		var d := Vector2(hero.pos).distance_to(u.pos)
		if d < distance:
			best = u
			distance = d
	return best

func _cancel(u: Dictionary) -> void:
	u.cast = ""
	u.cast_id = -1
	u.cast_left = 0.0
	u.cast_time = 0.0
	u.windup = -1.0

func stop() -> void:
	if phase != "fight": return
	chasing = false
	moving = false
	hero.moving = false
	_cancel(hero)

func move_to(pos: Vector2) -> void:
	if phase != "fight": return
	stop()
	destination = _outside(pos,hero.pos)
	moving = true
	cue.emit("move",destination,destination,0.0)

func _outside(point: Vector2, previous: Vector2) -> Vector2:
	var p := point.clamp(BOUNDS.position,BOUNDS.end)
	for center in PILLARS:
		if p.distance_to(center) < PILLAR_RADIUS + FOOT_CLEARANCE:
			var dir := Vector2(center).direction_to(p)
			if dir.is_zero_approx(): dir = Vector2(center).direction_to(previous)
			p = center + dir * (PILLAR_RADIUS + FOOT_CLEARANCE)
	return p

func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
	# Walk around the closest obstruction first, even for a direct click
	# through the centre of a pillar.
	var p: Vector2 = u.pos
	if u.id == 0 or u.melee:
		var closest := INF
		var waypoint := goal
		for center in PILLARS:
			var foot := Geometry2D.get_closest_point_to_segment(center,p,goal)
			if foot.distance_to(center) >= PILLAR_RADIUS + FOOT_CLEARANCE - 0.05: continue
			if p.distance_to(center) >= closest: continue
			closest = p.distance_to(center)
			var radial := Vector2(center).direction_to(p)
			var angle := radial.angle_to(goal-center)
			waypoint = center + radial.rotated(clampf(angle,-0.48,0.48))*(PILLAR_RADIUS+FOOT_CLEARANCE+4)
		goal = waypoint
	var next := _outside(p.move_toward(goal,speed*dt),p)
	u.moving = p.distance_squared_to(next)>0.0001
	if u.moving:
		u.dir = p.direction_to(next)
		u.pos = next

func abilities() -> Array:
	return Vanguard.BOOK if loadout.melee else Skills.MAGE

func cost(i: int) -> int:
	var rank := maxi(0,loadout.ranks[i]-1)
	if i==3 and not loadout.melee and loadout.stats.scepter: return Skills.SCEPTER_COST[rank]
	return abilities()[i].cost[rank]

func delay(i: int) -> float:
	return abilities()[i].cd[maxi(0,loadout.ranks[i]-1)]

func power(i: int) -> int:
	return abilities()[i].power[maxi(0,loadout.ranks[i]-1)]

func reach(i: int) -> float:
	if i==3 and not loadout.melee and loadout.stats.scepter: return Skills.SCEPTER_REACH
	return abilities()[i].reach

func _reject(reason: String) -> bool:
	notice.emit(reason)
	return false

func use_item(i: int) -> bool:
	if phase != "fight" or hero.hp <= 0: return false
	if hero.stun > 0: return _reject("眩晕中，无法使用道具")
	if not loadout.activate(i): return _reject(loadout.message)
	sync_stats()
	cue.emit("buff",hero.pos,hero.pos,maxf(hero.immune,hero.drum))
	notice.emit(loadout.message)
	return true

func use_potion(i: int) -> bool:
	if phase not in ["fight","ready"] or i not in [0,1] or hero.hp <= 0: return false
	if hero.stun > 0: return _reject("眩晕中，无法使用药剂")
	if potion_cd > EPS: return _reject("药剂冷却还剩 %.1f 秒" % potion_cd)
	if loadout.potions[i] <= 0: return _reject("药剂不足，整备时可在商店购买")
	var key := "hp" if i == 0 else "mp"
	var label := "生命" if i == 0 else "法力"
	var cap: float = hero["max_"+key]
	var amount := minf(cap - hero[key], cap * loadout.POTION_FRACTION)
	if amount <= EPS: return _reject(label+"已满")
	hero[key] += amount
	loadout.potions[i] -= 1
	potion_cd = POTION_CD
	cue.emit("heal" if i == 0 else "mana",hero.pos,hero.pos,amount)
	notice.emit("%s +%d  ·  剩余 %d 瓶" % [label,roundi(amount),loadout.potions[i]])
	return true

func can_aim(i: int) -> bool:
	if phase != "fight" or hero.hp <= 0 or i<0 or i>3: return false
	if i==2: return _reject(abilities()[i].name+"是被动技能")
	if hero.stun>0: return _reject("眩晕中，无法施法")
	if hero.cast!="": return _reject("正在施法")
	if loadout.ranks[i]<=0: return _reject("技能尚未学习")
	if hero.cd[i]>0: return _reject("冷却还剩 %.1f 秒" % hero.cd[i])
	if not Core.can_pay(hero, cost(i)): return _reject("法力不足")
	return true

func aim_error(i: int, point: Vector2, id: int) -> String:
	if i == 0:
		return "请选择施放方向" if hero.pos.is_equal_approx(point) else ""
	if i == 3:
		var u := enemy(id)
		if u.is_empty(): return "请选择一名敌人"
		point = u.pos
		if loadout.melee and is_blocked(hero.pos,point): return "石柱遮挡"
	if hero.pos.distance_to(point) > reach(i): return "超出施法距离"
	if i == 1 and loadout.melee and not point.is_equal_approx(_outside(point,hero.pos)):
		return "无法在此落地"
	return ""

func cast_at(i: int, point: Vector2, id := -1) -> bool:
	if not can_aim(i): return false
	var error := aim_error(i,point,id)
	if not error.is_empty(): return _reject(error)
	if i == 3: point = enemy(id).pos
	# A leap can be an escape. Keep the lock, without running straight back.
	var resume: bool = chasing and not (loadout.melee and i==1)
	stop()
	chasing = resume
	hero.dir = hero.pos.direction_to(point)
	if hero.dir.is_zero_approx(): hero.dir = Vector2.UP
	hero.cast = SPELL_KEYS[i]
	hero.cast_id = id if i==3 else -1
	hero.aim = point
	hero.cast_time = abilities()[i].windup
	hero.cast_left = hero.cast_time
	return true

func _release(i: int) -> void:
	combat_core.release(hero, hero.cd, i, cost(i), delay(i))
	hero.recovery = loadout.base.backswing
	cue.emit("cast_"+SPELL_KEYS[i],hero.pos,hero.aim,0.0)
	if loadout.melee:
		Vanguard.release(self,i)
	else:
		_mage_release(i)
	_cancel(hero)

func _mage_release(i: int) -> void:
	var duration := Skills.WAVE_TRAVEL if i==0 else (Skills.SEAL_DELAY if i==1 else Skills.STRIKE_DELAY)
	var pos: Vector2 = hero.pos if i==0 else hero.aim
	var key: String = SPELL_KEYS[i]
	effects.append({"kind":key, "pos":pos, "dir":hero.dir, "radius":Skills.MAGE[i].radius,
		"left":duration, "duration":duration, "id":hero.cast_id, "power":power(i), "hit":[]})
	if loadout.ranks[2]>0:
		hero.stacks = mini(Skills.BURN_MAX,hero.stacks+1)
		hero.stack_left = Skills.BURN_TIME
		loadout.set_embers(hero.stacks)

func _hero_step(dt: float) -> void:
	hero.moving = false
	if hero.stun>0: return
	if hero.cast!="":
		if hero.cast=="r":
			var victim := enemy(hero.cast_id)
			if victim.is_empty():
				_cancel(hero)
				return
			hero.aim = victim.pos
		if Core.advance_cast(hero, dt, EPS): _release(SPELL_KEYS.find(hero.cast))
		return
	if moving:
		_walk(hero,destination,loadout.stats.speed * Skills.SCALE,dt)
		if not hero.moving or destination.distance_to(hero.pos)<=0.01: moving = false
		return
	if chasing:
		var prey := enemy(target_id)
		if prey.is_empty():
			chasing = false
		elif hero.pos.distance_to(prey.pos) > hero.range or is_blocked(hero.pos,prey.pos):
			hero.windup = -1.0
			_walk(hero,prey.pos,loadout.stats.speed * Skills.SCALE,dt)
			return
	if hero.timer>0 or hero.recovery>0: return
	var target := _nearest(true)
	if target.is_empty() or hero.pos.distance_to(target.pos)>hero.range or is_blocked(hero.pos,target.pos):
		hero.windup = -1.0
		return
	if hero.get("attack_id",-1)!=target.id:
		hero.attack_id = target.id
		hero.windup = -1.0
	hero.dir = hero.pos.direction_to(target.pos)
	if Core.attack(hero, dt, loadout.stats.attack_point, loadout.stats.period, 1.0-EPS):
		if loadout.melee:
			_melee_strike(target)
		else:
			_shoot(hero,target,loadout.stats.dmg,loadout.base.projectile_speed*Skills.SCALE)

func _melee_strike(target: Dictionary) -> void:
	Vanguard.strike(self,target)

func _shoot(u: Dictionary, target: Dictionary, amount: float, speed: float) -> void:
	bolts.append({"pos":u.pos, "dir":u.dir, "friendly":u.id==hero.id, "id":target.id,
		"amount":amount, "speed":speed, "source":u.name})

func _advance_bolts(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		var victim := enemy(bolt.id) if bolt.friendly else hero
		if not victim.is_empty():
			bolt.dir = bolt.pos.direction_to(victim.pos)
			bolt.pos = bolt.pos.move_toward(victim.pos,bolt.speed*dt)
			if bolt.pos.distance_to(victim.pos)>0.1: continue
			if bolt.friendly: _hit(victim,bolt.amount,false)
			else: _hurt(bolt.amount,bolt.source+"普攻",false)
		bolts.remove_at(i)

func _advance_spells(dt: float) -> void:
	for i in range(effects.size()-1,-1,-1):
		var e := effects[i]
		e.left = maxf(0.0,e.left-dt)
		if e.kind=="q":
			var tip: Vector2 = e.pos + e.dir*reach(0)*dt/e.duration
			e.radius = lerpf(Skills.MAGE[0].radius,Skills.WAVE_END,1.0-e.left/e.duration)
			for u in enemies:
				if u.hp<=0 or u.id in e.hit: continue
				var contact := Geometry2D.get_closest_point_to_segment(u.pos,e.pos,tip)
				if contact.distance_to(u.pos)<=e.radius:
					e.hit.append(u.id)
					_hit(u,e.power,true)
			e.pos = tip
		elif e.kind=="w" and e.left<=EPS:
			cue.emit("w",e.pos,e.pos,e.radius)
			for u in enemies:
				if u.hp<=0 or e.pos.distance_to(u.pos)>e.radius: continue
				stun_enemy(u,Skills.SEAL_STUN[loadout.ranks[1]-1])
				_hit(u,e.power,true)
		elif e.kind=="r":
			var target := enemy(e.id)
			if not target.is_empty():
				e.pos = target.pos
				if e.left<=EPS:
					cue.emit("r",hero.pos,target.pos,0.0)
					_hit(target,e.power,true)
		if e.left<=EPS: effects.remove_at(i)

func stun_enemy(u: Dictionary, seconds: float) -> void:
	if u.cast!="":
		interrupts += 1
		last_event = "打断了%s的%s" % [u.name,Encounters.WARNINGS[u.cast]]
		notice.emit(last_event)
		cue.emit("interrupt",u.pos,u.pos,0.0)
	_cancel(u)
	Core.extend_status(u, "stun", seconds)

func _patient(healer: Dictionary) -> Dictionary:
	var patient := {}
	var ratio := INF
	for u in enemies:
		if u.hp<=0 or u.id==healer.id: continue
		var fraction: float = u.hp/u.max_hp
		if fraction<ratio:
			ratio = fraction
			patient = u
	return patient

func _begin_threat(u: Dictionary) -> bool:
	if u.special=="" or clock+EPS<u.next_cast or clock-_last_cast+EPS<Encounters.CAST_GAP: return false
	# A short cooldown must not let a previous caster steal the fourth opening
	# slot, or starve the last caster in a dense endless formation.
	for other in enemies:
		if other.hp>0 and other.stun<=0 and other.recovery<=0 and other.special!="" \
				and other.next_cast<u.next_cast: return false
	var victim := _patient(u) if u.special=="heal" else hero
	if victim.is_empty(): return false
	u.wait_for_shot = false
	u.windup = -1.0
	u.cast = u.special
	u.cast_left = Encounters.CAST_TIME
	u.cast_time = u.cast_left
	u.cast_id = victim.id
	u.aim = victim.pos
	u.dir = u.pos.direction_to(victim.pos)
	_last_cast = clock
	# Stagger openings and use a shared gap, including when the formation shrinks.
	u.next_cast = maxf(info.opener_end,clock+maxf(8.0,13.0-floori((wave-1)/5.0)))
	cue.emit("warn",u.pos,u.aim,u.cast_left)
	return true

func _threat_step(u: Dictionary, dt: float) -> void:
	var victim := enemy(u.cast_id) if u.cast=="heal" else hero
	if victim.is_empty():
		_cancel(u)
		return
	if u.cast!="slam":
		u.aim = victim.pos
		u.dir = u.pos.direction_to(u.aim)
	if not Core.advance_cast(u, dt, EPS): return
	match u.cast:
		"heal":
			var amount: float = minf(victim.max_hp-victim.hp,u.spell_power)
			Core.restore(victim, amount)
			if amount>0: cue.emit("heal",victim.pos,victim.pos,amount)
		"snipe":
			if is_blocked(u.pos,hero.pos):
				blocked_shots += 1
				last_event = "石柱挡下了狙击"
				notice.emit(last_event)
				cue.emit("block",hero.pos,hero.pos,0.0)
			else:
				cue.emit("snipe",u.pos,hero.pos,u.spell_power)
				_hurt(u.spell_power,"物理狙击",false)
		"curse":
			cue.emit("curse",u.pos,hero.pos,u.spell_power)
			_hurt(u.spell_power,"魔法爆发",true)
		"slam":
			cue.emit("slam",u.pos,u.aim,SLAM_RADIUS)
			if hero.pos.distance_to(u.aim)<=SLAM_RADIUS:
				_hurt(u.spell_power,"首领重击",false)
				hero.stun = 0.7
				_cancel(hero)
	_cancel(u)
	u.recovery = 0.7

func _mob_step(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.recovery>0: return
	if u.cast!="":
		_threat_step(u,dt)
		return
	if _begin_threat(u): return
	# The sniper keeps its advertised opening angle until its first shot.
	if u.wait_for_shot: return
	var goal: Vector2 = hero.pos
	if u.captor and CENTER.distance_to(hero.pos)>ALTAR_RADIUS:
		goal = CENTER
	var d := goal.distance_to(u.pos)
	if d>u.range:
		u.windup = -1.0
		_walk(u,goal,u.speed,dt)
		return
	if goal!=hero.pos or u.timer>0: return
	if is_blocked(u.pos,hero.pos):
		u.windup = -1.0
		return
	u.dir = u.pos.direction_to(hero.pos)
	var point := minf(0.26,u.period*0.3)
	if Core.attack(u, dt, point, u.period, 1.0-EPS):
		if u.melee:
			_hurt(u.dmg,u.name+"普攻",false)
			u.recovery = 0.45
		else: _shoot(u,hero,u.dmg,342.0)

func _separate() -> void:
	# Split overlapping footprints without moving a channelled aim point.
	for i in enemies.size():
		var a := enemies[i]
		if a.hp<=0: continue
		# Keep stunned foes visible and clickable when the knight lands on them.
		if a.cast=="" and (a.stun<=0 or loadout.melee):
			var room := 64.0 if a.kind=="boss" else (54.0 if loadout.melee else 46.0)
			var away: Vector2 = a.pos-hero.pos
			if away.length()<room:
				var normal := away.normalized() if not away.is_zero_approx() else Vector2.DOWN
				a.pos = _outside(a.pos+normal*(room-away.length())*0.45,a.pos)
		for j in range(i+1,enemies.size()):
			var b := enemies[j]
			if b.hp<=0: continue
			var gap: float = a.pos.distance_to(b.pos)
			var spacing := 80.0 if a.kind=="boss" or b.kind=="boss" else 56.0
			if gap>=spacing: continue
			var normal: Vector2 = a.pos.direction_to(b.pos) if gap>0 else Vector2.RIGHT
			var push := normal*(spacing-gap)*0.4
			if a.cast=="" and a.stun<=0: a.pos = _outside(a.pos-push,a.pos)
			if b.cast=="" and b.stun<=0: b.pos = _outside(b.pos+push,b.pos)

func _hit(u: Dictionary, amount: float, spell: bool) -> void:
	if u.hp<=0: return
	if spell:
		amount = combat_core.damage(u, amount)
	else:
		amount = combat_core.damage(u, amount, Core.Mitigation.ARMOR, u.armor)
	u.flash = 0.16
	cue.emit("magic" if spell else "hit",u.pos,u.pos,amount)
	if u.hp>0: return
	_cancel(u)
	if u.id==target_id:
		target_id = -1
		chasing = false
		hero.windup = -1.0
	cue.emit("kill",u.pos,u.pos,0.0)
	killed.emit(u.id,u.kind,u.grade)

func _hurt(amount: float, source: String, spell: bool) -> void:
	if hero.hp<=0: return
	if spell and hero.immune>0:
		last_event = "魔免挡下了"+source
		notice.emit(last_event)
		cue.emit("block",hero.pos,hero.pos,0.0)
		return
	amount = combat_core.damage(hero, amount,
		Core.Mitigation.RESISTANCE if spell else Core.Mitigation.ARMOR,
		loadout.stats.resistance if spell else loadout.stats.armor)
	hero.flash = 0.16
	damage_taken[source] = damage_taken.get(source,0.0)+amount
	last_event = "%s造成 %d 点伤害" % [source,roundi(amount)]
	cue.emit("hurt",hero.pos,hero.pos,amount)

func _tick_actor(u: Dictionary, dt: float, attack_speed := 1.0) -> void:
	Core.tick_status(u, "timer", dt * attack_speed)
	Core.tick_status(u, "stun", dt)
	Core.tick_status(u, "flash", dt)
	Core.tick_status(u, "recovery", dt)

func _finish(win: bool) -> void:
	stop()
	for u in enemies: _cancel(u)
	bolts.clear()
	effects.clear()
	phase = "won" if win else "lost"
	if win:
		Core.restore(hero, hero.max_hp * CLEAR_RESTORE)
		Core.restore(hero, hero.max_mp * CLEAR_RESTORE, true)
		potion_cd = 0.0
		hero.cd = [0.0,0.0,0.0,maxf(0,hero.cd[3]-20.0)]

func step(dt: float) -> void:
	if phase=="ready":
		sync_stats()
		potion_cd = maxf(0.0,potion_cd-maxf(0.0,dt))
	if phase!="fight" or dt<=0: return
	_remainder += dt
	while _remainder+EPS>=DT and phase=="fight":
		_remainder -= DT
		_tick(DT)

func _tick(dt: float) -> void:
	clock += dt
	potion_cd = maxf(0.0,potion_cd-dt)
	loadout.tick(dt)
	sync_stats()
	_tick_actor(hero,dt)
	if hero.stacks>0:
		hero.stack_left -= dt
		if hero.stack_left<=0:
			hero.stacks = 0
			loadout.set_embers(0)
	if hero.hp<=0:
		_finish(false)
		return
	Core.restore(hero, loadout.stats.hp_regen*dt)
	Core.restore(hero, loadout.stats.regen*dt, true)
	Core.tick_cooldowns(hero.cd, dt)
	# A stun must land strictly before the deadline. Resolve enemy releases
	# first at equal frame times, and never advance a new spell on its birth tick.
	for u in enemies:
		if u.hp<=0: continue
		_tick_actor(u,dt)
		_mob_step(u,dt)
	_separate()
	_advance_spells(dt)
	_advance_bolts(dt)
	if hero.hp<=0:
		_finish(false)
		return
	_hero_step(dt)
	if capture_active():
		capture = minf(CAPTURE_LIMIT,capture+dt)
		if capture>=CAPTURE_LIMIT-EPS:
			capture = CAPTURE_LIMIT
			last_event = "盾卫独占祭坛累计 8 秒，阵地失守"
			_finish(false)
			return
	for u in enemies:
		if u.hp>0: return
	_finish(true)
