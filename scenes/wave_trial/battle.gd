extends RefCounted
## Single run. All timers use simulation time, including projectiles and enemy telegraphs.
signal cue(kind: String, pos: Vector2, dest: Vector2, amount: float)
signal audio(kind: String)
signal message(line: String)

const MID := Vector2(640, 337)
const BOUNDS := Rect2(110, 103, 1060, 430)
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Behaviors = preload("res://scenes/wave_trial/skill_behaviors.gd")
const DIFFICULTIES := ["轻松","进阶","险境"]

var hero_id: String
var skill_ids: Array
var triggers := {}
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
var skills: Array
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

static func wave_count() -> int:
	return Data.WAVES.size()

static func wave_enemies(index: int) -> Array:
	return Data.WAVES[index].enemies

static func item_price(index: int) -> int:
	return Data.ITEMS[index].price

func _init(practice := false, seed_value := 0, mode := 1, hero_key: String = Data.RULES.default_hero,
		dummy_key: String = Data.RULES.lab_dummy) -> void:
	difficulty = clampi(mode,0,DIFFICULTIES.size()-1)
	if seed_value != 0: rng.seed = seed_value
	else: rng.randomize()
	# An extra basic attack must never change the next reinforcement or boon.
	spawn_rng.seed = rng.seed ^ 0x142857
	offer_rng.seed = rng.seed ^ 0x30719
	hero_id = hero_key
	var definition: Dictionary = Data.HEROES[hero_id]
	skill_ids = definition.skills.duplicate()
	skills = definition.skill_levels.duplicate()
	hero = _unit("hero", MID, definition.base.hp)
	hero.hero_id = hero_id
	hero.level = definition.start_level
	hero.mp = definition.base.mp
	hero.max_mp = hero.mp
	_recalc()
	units.append(hero)
	if practice:
		phase = "lab"
		hero.pos = Vector2(523,337)
		hero.dir = Vector2.RIGHT
		var dummy := _unit(dummy_key,Vector2(748,337),5000.0)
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
	pending = wave_enemies(wave).duplicate()
	next_spawn = 3.0 if wave==0 or difficulty==0 else 2.5
	wave_time = 0.0
	wave_kills = 0
	earned = 0
	for spot in [Vector2(179,209),Vector2(1070,201),Vector2(1000,467),Vector2(272,470)]:
		if pending.is_empty(): break
		_spawn(spot)

func enemy_health(kind: String, index: int) -> float:
	var stats: Dictionary = Data.ENEMIES[kind]
	if difficulty == 0:
		return stats.hp * (1.0 + index * stats.easy_growth)
	return stats.hp_by_wave[index] * (Data.WAVES[index].hard_hp_scale if difficulty == 2 else 1.0)

func _spawn(pos: Vector2) -> void:
	var kind: String = pending.pop_front()
	var stats: Dictionary = Data.ENEMIES[kind]
	var mob := _unit(kind, pos, enemy_health(kind, wave))
	mob.dmg = stats.dmg * (1.0 if difficulty == 0 else Data.WAVES[wave].hit_scale)
	if difficulty == 2 and wave > 0: mob.dmg *= 1.12
	mob.dir = pos.direction_to(hero.pos)
	mob.level = wave + 1
	mob.armor = stats.armor
	mob.ability_wait = stats.ability_params.get("first", 0.0)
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
	if phase != "break" or i < 0 or i >= Data.ITEMS.size(): return
	if inventory.size() >= 6:
		message.emit("装备栏已满，右键装备可全价退回")
		return
	if coins < item_price(i):
		message.emit("金币还差 %d" % (item_price(i) - coins))
		return
	inventory.append(i)
	coins -= item_price(i)
	_recalc()
	audio.emit("coin")

func sell(i: int) -> void:
	if phase != "break" or i < 0 or i >= inventory.size(): return
	coins += item_price(inventory.pop_at(i))
	_recalc()
	audio.emit("coin")

func choose(i: int) -> void:
	if phase == "break" and chosen < 0 and i >= 0 and i < offer.size():
		chosen = i
		boons.append(offer[i])
		_recalc()
		audio.emit("bonus")

func skill(i: int) -> Dictionary:
	return Data.SKILLS[skill_ids[i]]

func params(i: int, rank := 0) -> Dictionary:
	return skill_params(skill(i), rank if rank > 0 else skills[i])

static func skill_params(s: Dictionary, level: int) -> Dictionary:
	var p := {}
	var values: Dictionary = s.params
	for key in values:
		p[key] = values[key][level - 1] if values[key] is Array else values[key]
	return p

func description(i: int, rank := 0) -> String:
	return skill_description(skill(i), rank if rank > 0 else skills[i], hero.spell)

static func skill_description(s: Dictionary, level: int, spell_power: float) -> String:
	var values := skill_params(s, level)
	values.cost = s.cost[level - 1]
	values.cd = s.cd[level - 1]
	values.power = s.power[level - 1]
	if s.behavior not in ["passive_crit", "self_buff"]:
		values.power = roundi(values.power * spell_power)
	var result: String = s.desc
	for key in values:
		var v: Variant = values[key]
		var label := str(v).trim_suffix(".0") if v is float else str(v)
		result = result.replace("{" + key + "}", label)
	return result

func can_upgrade(i: int) -> bool:
	if i < 0 or i >= skills.size(): return false
	var s := skill(i)
	return skills[i] < s.power.size() and hero.level >= s.level_req[skills[i]]

func upgrade(i: int) -> void:
	if phase != "break" or points <= 0 or i < 0 or i >= skills.size(): return
	if not can_upgrade(i):
		var s := skill(i)
		if skills[i] >= s.power.size(): message.emit("该技能已经满级")
		else: message.emit("%s 下次升级需要 %d 级" % [s.name, s.level_req[skills[i]]])
		return
	points -= 1
	skills[i] += 1
	audio.emit("bonus")

func _recalc() -> void:
	var h: Dictionary = Data.HEROES[hero_id]
	var lvl: int = hero.level - h.start_level
	var ratio: float = hero.hp / hero.max_hp
	var mana_ratio: float = hero.mp / hero.max_mp
	var stats := {}
	for key in h.base:
		stats[key] = h.base[key] + h.growth.get(key, 0.0) * lvl
	triggers.clear()
	_apply_modifiers(stats, Data.ITEMS, inventory)
	_apply_modifiers(stats, Data.BOONS, boons)
	for effect in effects:
		if effect.type == "self_buff":
			stats[effect.stat] += effect.amount
	for key in stats:
		if key in ["hp", "mp"]: hero["max_" + key] = stats[key]
		else: hero[key] = stats[key]
	hero.hp = hero.max_hp * ratio
	hero.mp = hero.max_mp * mana_ratio

# Apply each row once in shop order, even when the same item is bought repeatedly.
func _apply_modifiers(stats: Dictionary, catalog: Array, held: Array) -> void:
	for i in catalog.size():
		var count := held.count(i)
		if not count: continue
		var row: Dictionary = catalog[i]
		for key in row.mods:
			stats[key] += row.mods[key] * count
		for key in row.triggers:
			triggers[key] = triggers.get(key, 0.0) + row.triggers[key] * count

func equip_for_practice(run) -> void:
	if phase!="lab": return
	hero_id = run.hero_id
	hero.hero_id = hero_id
	skill_ids = run.skill_ids.duplicate()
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
	hero_id = shop.hero_id
	skill_ids = shop.skill_ids.duplicate()
	triggers = shop.triggers.duplicate()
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
	return skill(i).power[skills[i]-1]

func cost(i: int) -> int:
	return skill(i).cost[skills[i]-1]

func delay(i: int) -> float:
	return skill(i).cd[skills[i]-1]

func _finish(win: bool) -> void:
	end_hp = hero.hp / hero.max_hp
	stop()
	bolts.clear()
	var had_buff := effects.any(func(e): return e.type == "self_buff")
	effects.clear()
	if had_buff: _recalc()
	marks.clear()
	hero.moving = false
	if not win:
		phase = "defeat"
		audio.emit("loss")
	elif wave == wave_count()-1:
		phase = "victory"
		audio.emit("win")
	else:
		phase = "break"
		hero.level += Data.RULES.clear_levels
		points = 0
		for i in skills.size():
			if can_upgrade(i):
				points = 1
				break
		_recalc()
		hero.hp = minf(hero.max_hp, hero.hp+hero.max_hp*Data.RULES.clear_recover)
		hero.mp = minf(hero.max_mp, hero.mp+hero.max_mp*Data.RULES.clear_recover)
		for i in 4: cooldowns[i] = maxf(0,cooldowns[i]-Data.RULES.clear_cd_refund)
		atk_time = 0.0
		chosen = -1
		offer.clear()
		var pool: Array = []
		for j in Data.BOONS.size():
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
		if d < Data.ENEMIES[u.kind].pick_radius+tolerance and d<limit:
			limit=d
			best=u
	return best

func center(u: Dictionary) -> Vector2:
	return u.pos-Vector2(0, 30 if u.id==0 else Data.ENEMIES[u.kind].center_y)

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
	if phase not in ["fight", "lab"] or i < 0 or i >= skills.size(): return
	var s := skill(i)
	if s.target == "passive":
		message.emit("%s 为被动技能，普攻自动触发" % s.name)
		return
	if cooldowns[i] > 0:
		message.emit("技能冷却中 · %.1f 秒" % cooldowns[i])
		return
	if hero.mp < cost(i):
		message.emit("法力不足")
		return
	var victim := pick(pos, 38.0) if s.target == "enemy" else {}
	if s.target == "enemy" and victim.is_empty():
		message.emit("%s 需要选中敌人" % s.name)
		return
	stop("cast")
	cast_slot = i
	cast_pos = center(hero) if s.target == "self" else pos
	cast_id = victim.get("id", -1)

func _walk(point: Vector2, dt: float) -> void:
	hero.dir = hero.pos.direction_to(point)
	hero.moving = true
	hero.pos = hero.pos.move_toward(point,hero.speed*dt).clamp(BOUNDS.position,BOUNDS.end)

func _casting(dt: float) -> void:
	var i := cast_slot
	var s := skill(i)
	if s.target == "enemy":
		var v := enemy(cast_id)
		if v.is_empty():
			stop()
			return
		cast_pos = center(v)
	var from := center(hero)
	var dir: Vector2 = hero.dir if s.target == "self" else from.direction_to(cast_pos)
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
	if cast_wait < 0 and s.target in ["enemy", "ground"] and from.distance_to(cast_pos) > s.cast_range:
		_walk(cast_pos + Vector2(0, 30), dt)
		return
	hero.dir = dir
	if cast_wait < 0: cast_wait = s.windup
	cast_wait -= dt
	hero.windup = clampf(1.0 - cast_wait / s.windup, 0.0, 1.0) if s.windup > 0 else 1.0
	if cast_wait > 0: return
	hero.mp -= cost(i)
	total_cost += cost(i)
	cooldowns[i] = delay(i)
	Behaviors.release(self, i, from, dir)
	if s.sfx: audio.emit("skill/" + skill_ids[i])
	stop("idle" if phase == "lab" else "hold")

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
		var mult := Behaviors.attack_multiplier(self)
		var amount: float = maxf(0.0, hero.dmg + rng.randi_range(-9, 9)) * mult
		_bolt(center(hero), v, amount, true, Data.HEROES[hero_id].bolt_speed)
		audio.emit("bow")

func _bolt(origin: Vector2, v: Dictionary, amount: float, friendly: bool, speed: float) -> void:
	bolts.append({"pos":origin, "dir":origin.direction_to(center(v)), "id":v.id, "friendly":friendly, "dmg":amount, "speed":speed})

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
	var drain: float = triggers.get("drain", 0.0)
	if spell < 0:
		drain += hero.leech
		if triggers.has("on_hit_slow"): v.slow = triggers.on_hit_slow
		if triggers.has("on_hit_cdr"):
			for i in skills.size(): cooldowns[i] = maxf(0, cooldowns[i] - triggers.on_hit_cdr)
	else:
		drain += triggers.get("spell_leech", 0.0)
	if drain>0 and hero.hp>0:
		hero.hp = minf(hero.max_hp,hero.hp+amount*drain)
	if target_dummy:
		log_lines.push_front(("%s    %.1f" % [skill(spell).name if spell>=0 else "普攻",amount]).trim_suffix(".0"))
		if log_lines.size()>3: log_lines.pop_back()
		if v.hp<=0: v.hp = v.max_hp
		return
	if v.hp>0: return
	cue.emit("kill",p,Vector2.ZERO,0.0)
	kill_count += 1
	wave_kills += 1
	var reward: int = Data.ENEMIES[v.kind].reward
	coins += reward
	earned += reward
	cue.emit("gold",p+Vector2(0,21),Vector2.ZERO,float(reward))
	if triggers.has("on_kill_mana"): hero.mp = minf(hero.max_mp, hero.mp + triggers.on_kill_mana)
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
		b.pos = b.pos.move_toward(p,dt * b.speed)
		if b.pos.distance_squared_to(p)<1:
			_damage(v,b.dmg)
			bolts.remove_at(j)
	# Released spells advance in this same frame, in reverse insertion order.
	for j in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[j]
		Behaviors.tick(self, e, dt)
		if e.t <= 0:
			effects.remove_at(j)
			if e.type == "self_buff": _recalc()
	for j in range(marks.size()-1,-1,-1):
		var m: Dictionary = marks[j]
		m.t -= dt
		if m.t<=0:
			cue.emit("boss",m.pos,Vector2.ZERO,m.radius)
			audio.emit("slam")
			if hero.pos.distance_to(m.pos) <= m.radius: _damage(hero, m.dmg)
			marks.remove_at(j)

func _mob_step(mob: Dictionary, dt: float) -> void:
	mob.moving = false
	if mob.stun>0 or mob.hp<=0: return
	var stats: Dictionary = Data.ENEMIES[mob.kind]
	var p: Vector2 = mob.pos
	var d := p.distance_to(hero.pos)
	var reach: float = stats.reach
	mob.dir = p.direction_to(hero.pos)
	mob.timer = maxf(0,mob.timer-dt)
	if stats.ability == "slam":
		mob.ability_wait -= dt
		if mob.ability_wait <= 0:
			var params: Dictionary = stats.ability_params
			mob.ability_wait = params.interval
			marks.append({"pos": hero.pos, "t": params.telegraph, "duration": params.telegraph,
				"radius": params.radius, "dmg": params.dmg[difficulty], "source": stats.name})
			audio.emit("warn")
	if mob.windup >= 0:
		mob.windup += dt / stats.windup
		if mob.windup >= 1:
			mob.timer = stats.recovery
			mob.windup = -1.0
			if stats.attack == "ranged": _bolt(center(mob), hero, mob.dmg, false, stats.bolt_speed)
			elif d<reach+24: _damage(hero,mob.dmg)
		return
	var push := Vector2.ZERO
	for other in units:
		if other.id==0 or other.id==mob.id or other.hp<=0: continue
		var space := maxf(stats.spacing, Data.ENEMIES[other.kind].spacing)
		var gap := p.distance_to(other.pos)
		if gap<space:
			push += other.pos.direction_to(p)*(space-gap)*4.0
	if d>reach:
		mob.moving=true
		p += mob.dir * stats.speed * (1.0 - Data.RULES.slow_ratio if mob.slow > 0 else 1.0) * dt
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
			next_spawn = 1.85 if difficulty==0 else Data.WAVES[wave].reinforce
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
