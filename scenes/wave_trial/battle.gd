extends RefCounted
## Single run. All timers use simulation time, including projectiles and enemy telegraphs.
signal cue(kind: String, pos: Vector2, dest: Vector2, amount: float)
signal audio(kind: String)
signal message(line: String)

const MID := Vector2(640, 337)
const BOUNDS := Rect2(110, 103, 1060, 430)
const WAVE_NAMES := ["林间伏击", "龙群来袭", "独眼卫队", "古林围猎", "赤甲统领"]
const DIFFICULTIES := ["轻松","进阶","险境"]
const WAVES := [
	["mouse","mouse","rex","mouse","mouse","rex"],
	["mouse","dragon","rex","mouse","dragon","rex","mouse","dragon"],
	["eye","mouse","mouse","rex","dragon","rex","dragon","eye"],
	["dragon","eye","mouse","rex","mouse","eye","rex","dragon","eye","dragon"],
	["boss","rex","mouse","mouse","dragon","rex","eye"]
]
# Max health, attack, speed, attack range, attack time, reward, armor.
const MOBS := {
	"mouse":[110, 17, 69, 36, 1.55, 26, 0],
	"rex":[215, 29, 53, 40, 1.65, 43, 2],
	"dragon":[154, 22, 47, 192, 2.25, 48, 1],
	"eye":[342, 37, 41, 47, 1.85, 69, 3],
	"boss":[1950, 78, 45, 62, 1.75, 320, 5]
}
# Fixed opponents, independent of purchases. W2 at level 9 without boons:
# 160 HP takes three ordinary hits or two with a sword. Q4 crosses 324 with a book.
const HP_BY_WAVE := {
	"mouse":  [110,160,176,188,200],
	"rex":    [215,324,366,416,460],
	"dragon": [154,224,256,280,320],
	"eye":    [342,396,480,550,605],
	"boss":   [1950,1950,1950,1950,2850]
}
const HIT_SCALE := [1.0,1.06,1.15,1.35,1.38]
const REINFORCEMENTS := [1.85,1.60,1.40,1.05,1.10]
const SKILLS := ["潮汐波","光阵","暴击","落雷"]
const POWER := [[110,180,250,320],[120,160,200,240],[10,16,22,28],[450,675,950]]
const COST := [[100,115,130,145],[100,110,120,130],[0,0,0,0],[280,420,680]]
const CD := [[8.5,8.5,8.5,8.5],[7.0,7.0,7.0,7.0],[0.0,0.0,0.0,0.0],[70.0,60.0,50.0]]
const SHOP := [
	["短剑","+24 普攻",165,"Items & Weapon/Kunai"],
	["疾风靴","+35 攻速 · +18 移速",205,"Items & Weapon/Boot"],
	["守卫甲","+175 生命 · +5 护甲",190,"Items & Weapon/Armor"],
	["聚魔环","+180 法力 · 每秒回 4",185,"Items & Weapon/Ring"],
	["赤色吊坠","普攻吸血 15%",235,"Items & Weapon/Amulet"],
	["秘法书","法伤 +25% · 法吸 8%",190,"Spell/BookDarkness"]
]
const BOONS := [
	["追风","攻速 +36，移速 +12","Spell/BookWind"],
	["狩猎","普攻伤害 +25","Items & Weapon/Arrow"],
	["星火","法术伤害 +25%","Spell/OrbFire"],
	["坚壁","生命 +180，护甲 +4","Spell/DefenseUpgrade"],
	["泉涌","每次击杀回复 40 魔法","Spell/OrbWater"],
	["余烬","普攻命中时减少技能冷却 1 秒","Spell/AttackUpgrade"],
	["汲取","造成伤害时恢复 10% 生命","Spell/Heal"],
	["霜痕","普攻使目标减速 40%，持续 2 秒","Spell/BookIce"]
]
var rng := RandomNumberGenerator.new()
var spawn_rng := RandomNumberGenerator.new()
var offer_rng := RandomNumberGenerator.new()
var difficulty := 1
var end_hp := 1.0
var phase := "ready"
var wave := 0
var units: Array = []
var hero: Dictionary
var bolts: Array = []
var effects: Array = []
var marks: Array = []
var pending: Array = []
var next_spawn := 0.0
var kill_count := 0
var wave_kills := 0
var clock := 0.0
var wave_time := 0.0
var seq := 0
var coins := 0
var earned := 0
var inventory: Array = []
var boons: Array = []
var offer: Array = []
var chosen := -1
var skills := [3,1,1,1]
var points := 0
var cooldowns := [0.0,0.0,0.0,0.0]
var atk_time := 0.0
var attack_target := -1
var intent := "idle"
var destination := MID
var cast_slot := -1
var cast_pos := Vector2.ZERO
var cast_id := -1
var cast_wait := -1.0
var order_id := -1
var total_damage := 0.0
var total_cost := 0
var log_lines: Array = []
var test_resist := 0.25
var boss_wait := 4.0

func _init(practice := false, seed_value := 0, mode := 1) -> void:
	difficulty = clampi(mode,0,DIFFICULTIES.size()-1)
	if seed_value != 0: rng.seed = seed_value
	else: rng.randomize()
	# An extra basic attack must never change the next reinforcement or boon.
	spawn_rng.seed = rng.seed ^ 0x142857
	offer_rng.seed = rng.seed ^ 0x30719
	hero = _unit("hero", MID, 625.0)
	hero.merge({"max_mp":559.0, "mp":559.0, "dmg":57.0, "speed":148.0, "ias":123.0, "spell":1.0, "armor":2.3, "leech":0.0, "regen":3.0, "range":290.0}, true)
	hero.level = 6
	units.append(hero)
	if practice:
		phase = "lab"
		hero.pos = Vector2(523,337)
		hero.dir = Vector2.RIGHT
		var dummy := _unit("eye",Vector2(748,337),5000.0)
		dummy.dir = Vector2.LEFT
		dummy.armor = 0.0
		units.append(dummy)
	else:
		_prepare()

func _unit(kind: String, pos: Vector2, health: float) -> Dictionary:
	var result := {"id":seq,"kind":kind,"pos":pos,"dir":Vector2.DOWN,"hp":health,"max_hp":health,"moving":false,"windup":-1.0,"flash":0.0,"stun":0.0,"level":1,"timer":0.0,"slow":0.0,"armor":0.0}
	seq += 1
	return result

func _prepare() -> void:
	pending = WAVES[wave].duplicate()
	next_spawn = 3.0 if wave==0 or difficulty==0 else 2.5
	wave_time = 0.0
	wave_kills = 0
	earned = 0
	boss_wait = 3.2
	for spot in [Vector2(179,209),Vector2(1070,201),Vector2(1000,467),Vector2(272,470)]:
		_spawn(spot)

func enemy_health(kind: String, index: int) -> float:
	if difficulty==0:
		return MOBS[kind][0]*(1.0+index*0.13 if kind!="boss" else 1.0)
	return HP_BY_WAVE[kind][index]*([1.0,1.06,1.10,1.12,1.15][index] if difficulty==2 else 1.0)

func _spawn(pos: Vector2) -> void:
	var kind: String = pending.pop_front()
	var stats: Array = MOBS[kind]
	var mob := _unit(kind, pos, enemy_health(kind,wave))
	mob.dmg = stats[1]*(1.0 if difficulty==0 else HIT_SCALE[wave])
	if difficulty==2 and wave>0: mob.dmg *= 1.12
	mob.dir = pos.direction_to(hero.pos)
	mob.level = wave+1
	mob.armor = float(stats[6])
	units.append(mob)

func start() -> void:
	if phase == "break":
		if chosen < 0:
			message.emit("先选择一项本局强化")
			return
		if points > 0:
			message.emit("点击下方技能图标，使用升级点")
			return
		wave += 1
		hero.pos = MID
		_prepare()
	elif phase != "ready": return
	phase = "fight"
	stop("hold")
	audio.emit("start")

func buy(i: int) -> void:
	if phase != "break": return
	if inventory.size() >= 6:
		message.emit("装备栏已满，右键装备可全价退回")
		return
	if coins < SHOP[i][2]:
		message.emit("金币还差 %d" % (SHOP[i][2] - coins))
		return
	inventory.append(i)
	coins -= SHOP[i][2]
	_recalc()
	audio.emit("coin")

func sell(i: int) -> void:
	if phase != "break" or i < 0 or i >= inventory.size(): return
	coins += SHOP[inventory.pop_at(i)][2]
	_recalc()
	audio.emit("coin")

func choose(i: int) -> void:
	if phase == "break" and chosen < 0 and i >= 0 and i < offer.size():
		chosen = i
		boons.append(offer[i])
		_recalc()
		audio.emit("bonus")

func can_upgrade(i: int) -> bool:
	return skills[i]<POWER[i].size() and (i!=3 or hero.level >= (11 if skills[3]==1 else 16))

func upgrade(i: int) -> void:
	if phase!="break" or points<=0: return
	if not can_upgrade(i):
		if skills[i]>=POWER[i].size(): message.emit("该技能已经满级")
		else: message.emit("终极技能下次升级需要 %d 级" % (11 if skills[3]==1 else 16))
		return
	points -= 1
	skills[i] += 1
	audio.emit("bonus")

func _recalc() -> void:
	var lvl: int = hero.level - 6
	var ratio: float = hero.hp / hero.max_hp
	var mana_ratio: float = hero.mp / hero.max_mp
	hero.max_hp = 625.0 + 30*lvl + 175*inventory.count(2) + 180*boons.count(3)
	hero.max_mp = 559.0 + 40*lvl + 180*inventory.count(3)
	hero.hp = hero.max_hp * ratio
	hero.mp = hero.max_mp * mana_ratio
	hero.armor = 2.3 + 0.2*lvl + 5*inventory.count(2) + 4*boons.count(3)
	hero.dmg = 57.0 + 3*lvl + 24*inventory.count(0) + 25*boons.count(1)
	hero.ias = 123.0 + 1.5*lvl + 35*inventory.count(1) + 36*boons.count(0)
	hero.speed = 148.0 + 18*inventory.count(1) + 12*boons.count(0)
	hero.spell = 1.0 + 0.25*(inventory.count(5)+boons.count(2))
	hero.leech = 0.15*inventory.count(4)
	hero.regen = 3.0 + 4*inventory.count(3)

func equip_for_practice(run) -> void:
	if phase!="lab": return
	hero.level = run.hero.level
	inventory = run.inventory.duplicate()
	boons = run.boons.duplicate()
	skills = run.skills.duplicate()
	_recalc()
	hero.hp = hero.max_hp
	hero.mp = hero.max_mp

# Copy just the state needed for the next fight. The real shop stays live
# on its own object, so a trial can never spend coins or award experience.
func preview_wave(shop, bare: bool) -> void:
	assert(shop.phase=="break" and shop.points==0 and shop.chosen>=0)
	phase = "break"
	difficulty = shop.difficulty
	wave = shop.wave
	hero = shop.hero.duplicate(true)
	units = [hero]
	seq = shop.seq
	coins = shop.coins
	skills = shop.skills.duplicate()
	boons = shop.boons.duplicate()
	cooldowns = shop.cooldowns.duplicate()
	chosen = shop.chosen
	inventory = [] if bare else shop.inventory.duplicate()
	if bare: _recalc()
	rng.state = shop.rng.state
	spawn_rng.state = shop.spawn_rng.state
	offer_rng.state = shop.offer_rng.state
	start()

func power(i: int) -> int:
	return POWER[i][skills[i]-1]

func cost(i: int) -> int:
	return COST[i][skills[i]-1]

func delay(i: int) -> float:
	return CD[i][skills[i]-1]

func _finish(win: bool) -> void:
	end_hp = hero.hp / hero.max_hp
	stop()
	bolts.clear()
	effects.clear()
	marks.clear()
	hero.moving = false
	if not win:
		phase = "defeat"
		audio.emit("loss")
	elif wave == WAVES.size()-1:
		phase = "victory"
		audio.emit("win")
	else:
		phase = "break"
		hero.level += 3
		points = 1
		_recalc()
		hero.hp = minf(hero.max_hp, hero.hp+hero.max_hp*0.30)
		hero.mp = minf(hero.max_mp, hero.mp+hero.max_mp*0.30)
		for i in 4: cooldowns[i] = maxf(0,cooldowns[i]-20.0)
		atk_time = 0.0
		chosen = -1
		offer.clear()
		var pool: Array = []
		for j in BOONS.size():
			if not boons.has(j): pool.append(j)
		for j in 3: offer.append(pool.pop_at(offer_rng.randi_range(0,pool.size()-1)))
		audio.emit("bonus")

func enemy(id: int) -> Dictionary:
	for u in units:
		if u.id == id and id!=0 and u.hp>0: return u
	return {}

func nearest(pos: Vector2, limit: float) -> Dictionary:
	var best := {}
	for u in units:
		if u.id==0 or u.hp<=0: continue
		var d := pos.distance_to(u.pos)
		if d<=limit:
			limit=d
			best=u
	return best

func pick(pos: Vector2, tolerance := 0.0) -> Dictionary:
	var best := {}
	var limit := INF
	for u in units:
		if u.id==0 or u.hp<=0: continue
		var d := pos.distance_to(center(u))
		if d < (60 if u.kind=="boss" else 34)+tolerance and d<limit:
			limit=d
			best=u
	return best

func center(u: Dictionary) -> Vector2:
	return u.pos-Vector2(0, 48 if u.kind=="boss" else (30 if u.id==0 else 22))

func stop(mode := "idle") -> void:
	intent = mode
	attack_target = -1
	order_id = -1
	cast_slot = -1
	cast_id = -1
	cast_wait = -1.0
	hero.windup = -1.0
	hero.moving = false

func issue(pos: Vector2, attack_move := false) -> void:
	if phase not in ["fight","lab","ready"]: return
	var victim := pick(pos)
	if phase=="ready" and not victim.is_empty():
		message.emit("按空格开战")
		return
	if not victim.is_empty() and victim.id==attack_target and hero.windup>=0:
		intent = "chase"
		order_id = victim.id
		return
	stop()
	if not victim.is_empty():
		intent = "chase"
		order_id = victim.id
		cue.emit("attack",victim.pos,Vector2.ZERO,0.0)
	else:
		intent = "advance" if attack_move else "move"
		destination = pos.clamp(BOUNDS.position,BOUNDS.end)
		cue.emit("move",destination,Vector2.ZERO,0.0)

func cast(i: int, pos: Vector2) -> void:
	if phase not in ["fight","lab"]: return
	if i==2:
		message.emit("暴击为被动技能，普攻自动触发")
		return
	if cooldowns[i]>0:
		message.emit("技能冷却中 · %.1f 秒" % cooldowns[i])
		return
	if hero.mp < cost(i):
		message.emit("法力不足")
		return
	var v := pick(pos,38.0)
	if i==3 and v.is_empty():
		message.emit("落雷需要选中敌人")
		return
	stop("cast")
	cast_slot = i
	cast_pos = pos
	cast_id = v.id if i==3 else -1

func _walk(point: Vector2, dt: float) -> void:
	hero.dir = hero.pos.direction_to(point)
	hero.moving = true
	hero.pos = hero.pos.move_toward(point,hero.speed*dt).clamp(BOUNDS.position,BOUNDS.end)

func _casting(dt: float) -> void:
	var v := enemy(cast_id)
	if cast_slot==3:
		if v.is_empty():
			stop()
			return
		cast_pos = center(v)
	var from := center(hero)
	var dir := from.direction_to(cast_pos)
	if dir==Vector2.ZERO: dir = Vector2.RIGHT
	if cast_wait<0 and cast_slot!=0 and from.distance_to(cast_pos)>[0,300,0,288][cast_slot]:
		_walk(cast_pos+Vector2(0,30),dt)
		return
	hero.dir = dir
	hero.windup = -1.0
	if cast_wait<0: cast_wait = 0.45
	cast_wait -= dt
	hero.windup = clampf(1.0-cast_wait/0.45,0.0,1.0)
	if cast_wait>0: return
	var i := cast_slot
	var damage: float = power(i)*hero.spell
	hero.mp -= cost(i)
	total_cost += cost(i)
	cooldowns[i] = delay(i)
	match i:
		0:
			var end := from+dir*460.0
			effects.append({"type":"wave","pos":from,"origin":from,"dir":dir,"dmg":damage,"hit":[],"t":0.45})
			cue.emit("q",from,end,0.0)
			audio.emit("q")
		1:
			effects.append({"type":"seal","pos":cast_pos,"dmg":damage,"t":0.50,"stun":[1.6,1.9,2.2,2.5][skills[1]-1]})
			audio.emit("w")
		3:
			effects.append({"type":"strike","pos":cast_pos,"dmg":damage,"t":0.25,"target":cast_id})
			audio.emit("r")
	stop("idle" if phase=="lab" else "hold")

func _hero_step(dt: float) -> void:
	hero.moving = false
	if intent=="cast":
		_casting(dt)
		return
	if intent=="move":
		_walk(destination,dt)
		if hero.pos.distance_to(destination)<1:
			stop("hold" if phase=="fight" else "idle")
		return
	if phase=="ready" or intent=="idle": return
	var v := enemy(order_id if intent=="chase" else attack_target)
	if v.is_empty() and intent=="chase":
		stop("idle" if phase=="lab" else "hold")
		return
	if intent!="chase" and (v.is_empty() or hero.pos.distance_to(v.pos)>hero.range):
		v = nearest(hero.pos,hero.range)
	if v.is_empty():
		hero.windup = -1.0
		attack_target = -1
		if intent=="advance":
			_walk(destination,dt)
			if hero.pos.distance_to(destination)<1: stop("hold")
		return
	if v.id!=attack_target: hero.windup = -1.0
	attack_target = v.id
	hero.dir = hero.pos.direction_to(v.pos)
	if hero.pos.distance_to(v.pos)>hero.range and hero.windup<0:
		if intent=="chase": _walk(v.pos,dt)
		return
	if atk_time > 0: return
	if hero.windup<0: hero.windup = 0.0
	hero.windup += dt*hero.ias/78.0
	if hero.windup>=1:
		hero.windup = -1.0
		atk_time = 92.0/hero.ias
		var crit := rng.randf()*100 < power(2)
		var amount: float = (hero.dmg+rng.randi_range(-9,9))*(2.0 if crit else 1.0)
		_bolt(center(hero),v,amount,true)
		audio.emit("bow")

func _bolt(origin: Vector2, v: Dictionary, amount: float, friendly: bool) -> void:
	bolts.append({"pos":origin, "dir":origin.direction_to(center(v)), "id":v.id, "friendly":friendly, "dmg":amount})

func _damage(v: Dictionary, amount: float, spell := -1) -> void:
	if v.hp<=0.0: return
	var target_dummy: bool = phase=="lab" and v.id!=0
	if spell<0:
		amount /= 1.0 + 0.06*v.armor
	elif target_dummy:
		amount *= 1.0-test_resist
	amount = minf(v.hp,amount)
	v.hp = maxf(0,v.hp-amount)
	v.flash = 1.0
	var p := center(v)
	cue.emit("hit",p,Vector2.ZERO,0.0)
	if v.id==0:
		cue.emit("hurt",p,Vector2.ZERO,amount)
		return
	cue.emit("damage" if spell<0 else "magic",p,Vector2.ZERO,amount)
	total_damage += amount
	var drain: float = 0.1 if boons.has(6) else 0.0
	if spell<0:
		drain += hero.leech
		if boons.has(7): v.slow = 2.0
		if boons.has(5):
			for i in 4: cooldowns[i] = maxf(0,cooldowns[i]-1)
	else:
		drain += 0.08*inventory.count(5)
	if drain>0 and hero.hp>0:
		hero.hp = minf(hero.max_hp,hero.hp+amount*drain)
	if target_dummy:
		log_lines.push_front(("%s    %.1f" % [SKILLS[spell] if spell>=0 else "普攻",amount]).trim_suffix(".0"))
		if log_lines.size()>3: log_lines.pop_back()
		if v.hp<=0: v.hp = v.max_hp
		return
	if v.hp>0: return
	cue.emit("kill",p,Vector2.ZERO,0.0)
	kill_count += 1
	wave_kills += 1
	var reward: int = MOBS[v.kind][5]
	coins += reward
	earned += reward
	cue.emit("gold",p+Vector2(0,21),Vector2.ZERO,float(reward))
	if boons.has(4): hero.mp = minf(hero.max_mp,hero.mp+40)
	audio.emit("hit")

func _projectiles(dt: float) -> void:
	for j in range(bolts.size()-1,-1,-1):
		var b: Dictionary = bolts[j]
		var v := enemy(b.id) if b.friendly else hero
		if v.is_empty():
			bolts.remove_at(j)
			continue
		var p := center(v)
		b.dir = b.pos.direction_to(p)
		b.pos = b.pos.move_toward(p,dt*(540 if b.friendly else 232))
		if b.pos.distance_squared_to(p)<1:
			_damage(v,b.dmg)
			bolts.remove_at(j)
	for j in range(effects.size()-1,-1,-1):
		var e: Dictionary = effects[j]
		e.t -= dt
		match e.type:
			"wave":
				var a: Vector2 = e.pos
				e.pos = e.origin+e.dir*460.0*(1.0-maxf(0,e.t)/0.45)
				for u in units:
					if u.id==0 or e.hit.has(u.id) or u.hp<=0: continue
					var hit := Geometry2D.get_closest_point_to_segment(center(u),a,e.pos)
					if hit.distance_to(center(u))<=58:
						e.hit.append(u.id)
						_damage(u,e.dmg,0)
			"seal":
				if e.t<=0:
					cue.emit("w",e.pos,Vector2.ZERO,0.0)
					for u in units:
						if u.id>0 and u.hp>0 and center(u).distance_to(e.pos)<=90:
							u.stun = e.stun
							u.windup = -1.0
							_damage(u,e.dmg,1)
			"strike":
				if e.t<=0:
					var v := enemy(e.target)
					if not v.is_empty():
						cue.emit("r",center(v),Vector2.ZERO,0.0)
						_damage(v,e.dmg,3)
		if e.t<=0: effects.remove_at(j)
	for j in range(marks.size()-1,-1,-1):
		var m: Dictionary = marks[j]
		m.t -= dt
		if m.t<=0:
			cue.emit("boss",m.pos,Vector2.ZERO,0.0)
			audio.emit("slam")
			if hero.pos.distance_to(m.pos)<=105: _damage(hero,[196.0,340.0,410.0][difficulty])
			marks.remove_at(j)

func _mob_step(mob: Dictionary, dt: float) -> void:
	mob.moving = false
	if mob.stun>0 or mob.hp<=0: return
	var stats: Array = MOBS[mob.kind]
	var p: Vector2 = mob.pos
	var d := p.distance_to(hero.pos)
	var reach: float = stats[3]
	mob.dir = p.direction_to(hero.pos)
	mob.timer = maxf(0,mob.timer-dt)
	if mob.kind=="boss":
		boss_wait -= dt
		if boss_wait<=0:
			boss_wait=4.8
			marks.append({"pos":hero.pos,"t":1.35})
			audio.emit("warn")
	if mob.windup>=0:
		mob.windup += dt/(0.57 if mob.kind=="boss" else 0.35)
		if mob.windup>=1:
			mob.timer = stats[4]-0.35
			mob.windup = -1.0
			if mob.kind=="dragon": _bolt(center(mob),hero,mob.dmg,false)
			elif d<reach+24: _damage(hero,mob.dmg)
		return
	var push := Vector2.ZERO
	for other in units:
		if other.id==0 or other.id==mob.id or other.hp<=0: continue
		var space := 51 if "boss" in [other.kind,mob.kind] else 33
		var gap := p.distance_to(other.pos)
		if gap<space:
			push += other.pos.direction_to(p)*(space-gap)*4.0
	if d>reach:
		mob.moving=true
		p += mob.dir*stats[2]*(0.6 if mob.slow>0 else 1.0)*dt
	elif mob.timer<=0:
		mob.windup=0.0
	mob.pos = (p+push*dt).clamp(BOUNDS.position,BOUNDS.end)

func step(dt: float) -> void:
	if phase not in ["ready","lab","fight"]: return
	if phase=="fight" and hero.hp<=0:
		_finish(false)
		return
	for u in units:
		u.flash = maxf(0,u.flash-dt*6.0)
		u.stun = maxf(0,u.stun-dt)
		u.slow = maxf(0,u.slow-dt)
	if phase=="ready":
		_hero_step(dt)
		return
	if phase=="fight":
		clock+=dt
		wave_time+=dt
		hero.hp = minf(hero.max_hp,hero.hp+dt*1.5)
		hero.mp = minf(hero.max_mp,hero.mp+dt*hero.regen)
		next_spawn-=dt
		if not pending.is_empty() and next_spawn<=0:
			var spots := [Vector2(128,327),Vector2(1155,333),Vector2(672,119),Vector2(513,518)]
			var spawn: Vector2 = spots[spawn_rng.randi_range(0,3)]
			if spawn.distance_to(hero.pos)<240: spawn = 2*MID-spawn
			_spawn(spawn.clamp(BOUNDS.position,BOUNDS.end))
			next_spawn = 1.85 if difficulty==0 else REINFORCEMENTS[wave]
	for i in 4: cooldowns[i] = maxf(0,cooldowns[i]-dt)
	atk_time = maxf(0,atk_time-dt)
	_hero_step(dt)
	_projectiles(dt)
	for j in range(units.size()-1,0,-1):
		var u: Dictionary = units[j]
		if u.hp<=0: units.remove_at(j)
		elif phase=="fight": _mob_step(u,dt)
	if phase=="fight":
		if hero.hp<=0: _finish(false)
		elif pending.is_empty() and units.size()==1: _finish(true)
