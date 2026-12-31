extends "res://scenes/arena_trial/battle.gd"
## A hunt is one continuous fight. Camera, opening a reward and pausing are
## owned by the scene, so all deadlines below use the simulation clock.
const Groups = preload("res://scenes/hunt/squads.gd")
const Exploration = preload("res://scenes/hunt/exploration.gd")
const EnemyAI = preload("res://scenes/hunt/enemy_ai.gd")
const ItemEffects = preload("res://scenes/hunt/item_effects.gd")
const Extra = preload("res://scenes/hunt/supplies.gd")
const Ranger = preload("res://scenes/hunt/ranger.gd")
const WORLD_SIZE := Groups.WORLD_SIZE
const SPAWN := Groups.SPAWN
const BOSS_INTERVAL := 180.0
const BOSS_LIMIT := 2
const CHEST_RANGE := 86.0
const FIELD_MARGIN := Vector2(38,86)
const ALERT_RANGE := 172.0
const LEASH := 490.0
const Combat = preload("res://scenes/hunt/combat.gd")
const Spellcraft = preload("res://scenes/hunt/spellcraft.gd")
const Profiles = preload("res://scenes/hunt/hero_profiles.gd")
const SCALE := Skills.SCALE
const SKILL_BUFFER := 0.18
const Book = preload("res://scenes/hunt/skill_book.gd")
const SpellEffects = preload("res://scenes/hunt/skill_effects.gd")

var spells := SpellEffects.new()
var queued_cast := {}
var _attack_move := false
var magic := Spellcraft.new()
var roll := RandomNumberGenerator.new()
var approach := {}
var halted := false
var dying := false
var finishing := false
var hits := 0
var shots := 0

var squads: Array[Dictionary] = []
var spawn_point: Vector2
var chests: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var boss_count := 0
var next_boss_at := BOSS_INTERVAL
var kills := 0
var captain_kills := 0
var boss_kills := 0
var cleared_squads := 0
var item_effects := ItemEffects.new()
var supplies := Extra.new()
var exploration := Exploration.new()
var _attacker := {}
var _by_id := {}
var _by_squad := {}
var _pending: Array[Dictionary] = []
var _active: Array[Dictionary] = []
var _last_squad := 0
var _last_enemy := 0
var _presence_check := 0.0
var _danger_until := 0.0
var _dirty := false


func _init(run, seed_value := -1, origin := SPAWN) -> void:
	super(run,seed_value)
	roll.seed = _rng.seed ^ 0x683D
	magic.effects = effects
	if loadout.free_build: spells.changed(self)
	spawn_point = origin
	hero.pos = origin
	hero.dir = Vector2.DOWN
	hero.aim = origin
	destination = origin
	info = {"altar":false}
	_setup_world()


func _setup_world() -> void:
	obstacles = Groups.terrain(_rng)
	exploration.init_fog()
	for i in Groups.CAMPS:
		if i < Groups.OPENING.size():
			_create_squad(Groups.OPENING[i],Groups.OPENING_LEVELS[i],false)
		elif not _spawn(false):
			_pending.append({"at":1.0,"from":Vector2.ZERO})
	Groups.scatter_opening(self,_rng.seed)
	exploration.populate(self)


func _spawn(boss: bool, old := Vector2.ZERO) -> bool:
	var p := Groups.location(self,_rng,boss,old)
	if p == Vector2.ZERO: return false
	var level := Groups.level_for(self,_rng,boss)
	_create_squad(p,level,boss)
	return true


func _squad_focus() -> Vector2:
	return hero.pos


func _create_squad(p: Vector2, level: int, boss: bool, lineup := "", fixed_camp := false) -> Dictionary:
	_last_squad += 1
	var chasing_hero := boss and not fixed_camp
	var group := {
		"id":_last_squad, "home":p, "pos":p, "level":level, "tier":Groups.tier_for(level,boss),
		"boss":boss, "captain_id":_last_enemy+1, "active":chasing_hero, "fixed_camp":fixed_camp,
		"elite":boss or (not fixed_camp and level >= 5 and _last_squad > Groups.OPENING.size() and _last_squad % 2 == 1),
		"state":"chase" if chasing_hero else "idle", "members":[], "spell_at":clock+1.0,
	}
	squads.append(group)
	_by_squad[group.id] = group
	var roles := Groups.formation(group,_rng) if lineup.is_empty() else lineup
	var turn := _rng.randf_range(0.0,TAU)
	var focus := _squad_focus()
	if chasing_hero and roles.begins_with("BGHC"):
		# Start the caster on a forward flank, within spell range before
		# the guard can take the first team cast. Vary the approach side.
		turn = p.direction_to(focus).angle() - TAU*2/(roles.length()-1) + (0.82 if turn < PI else -0.82)
	for j in roles.length():
		var kind: String = Encounters.ROLE[roles[j]]
		var pos := p
		if j > 0:
			var theta := turn + TAU * (j-1) / (roles.length()-1)
			pos += Vector2.from_angle(theta) * (88.0 if boss else 72.0)
		_last_enemy += 1
		var u := _actor(_last_enemy,kind,pos)
		u.merge(Groups.stats(kind,level,j==0))
		u.attack_point = minf(0.26,u.period*0.3)
		u.projectile_speed = 0.0 if u.melee else 342.0
		u.hit_recovery = 0.45 if u.melee else 0.0
		u.roll = Profiles.FIXED
		u.merge({"level":level, "captain":j==0, "boss":boss, "squad_id":group.id,
			"home":pos, "next_cast":clock+1.5+j*0.7})
		if group.elite and not fixed_camp:
			u.veteran = chasing_hero and level >= EnemyAI.VETERAN_LEVEL
			u.threat_scale = EnemyAI.VETERAN_THREAT_SCALE if u.veteran else EnemyAI.ELITE_THREAT_SCALE
		if j == 0 and group.elite: EnemyAI.equip_captain(u)
		u.dir = pos.direction_to(focus)
		group.members.append(u)
		enemies.append(u)
		_by_id[u.id] = u
	if boss:
		boss_count += 1
	if chasing_hero:
		notice.emit("首领小队正在追踪你  ·  Lv.%d" % level)
	return group


func _schedule() -> void:
	while clock+EPS >= next_boss_at:
		next_boss_at += BOSS_INTERVAL
		if boss_count < BOSS_LIMIT: _spawn(true)
	for i in range(_pending.size()-1,-1,-1):
		var entry := _pending[i]
		if clock < entry.at: continue
		if _spawn(false,entry.from):
			_pending.remove_at(i)
		else:
			entry.at = clock + 1.0


func enemy(id: int) -> Dictionary:
	return _by_id.get(id,{})


func visible_at(p: Vector2) -> bool:
	return exploration.visible_at(self,p)


func pick(pos: Vector2) -> int:
	var choice := -1
	var nearest := INF
	for u in enemies:
		if u.hp <= 0: continue
		var height := 37.0 if u.kind == "boss" else 24.0
		var dist := pos.distance_to(u.pos - Vector2(0,height))
		if dist < nearest and dist <= height+10 and visible_at(u.pos):
			nearest = dist
			choice = u.id
	return choice


func focus(id: int) -> void:
	var u := enemy(id)
	if not u.is_empty() and visible_at(u.pos): super(id)


func cycle_target() -> void:
	var next := -1
	var first := -1
	for u in enemies:
		if u.hp <= 0 or hero.pos.distance_to(u.pos) > 425: continue
		if first == -1: first = u.id
		if u.id > target_id:
			next = u.id
			break
	if first > 0: focus(first if next < 0 else next)


func _nearest(require_shot := false) -> Dictionary:
	if require_shot:
		# Do not let a new automatic attack steal a buffered cooldown input.
		if not queued_cast.is_empty(): return {}
		if supplies.channel>0 or hero.get("item_disarm",false): return {}
		if not chasing and (hero.get("item_hidden",false) or supplies.smoked(self)): return {}
	var locked := enemy(target_id)
	if not locked.is_empty() and visible_at(locked.pos) and (chasing or hero.pos.distance_to(locked.pos) <= hero.range):
		return locked
	var best := {}
	var distance := INF
	for u in enemies:
		if u.hp <= 0: continue
		var d: float = hero.pos.distance_to(u.pos)
		if d >= distance: continue
		if require_shot and (d > hero.range or is_blocked(hero.pos,u.pos)): continue
		if not visible_at(u.pos): continue
		best = u
		distance = d
	return best


func nearest_chest() -> Dictionary:
	var nearest := {}
	var best := supplies.pickup_range(self)
	for chest in chests:
		var d: float = hero.pos.distance_to(chest.pos)
		if d <= best:
			nearest = chest
			best = d
	return nearest


func open_chest(id: int) -> Dictionary:
	if phase != "fight" or hero.hp <= 0: return {}
	for i in chests.size():
		if chests[i].id != id: continue
		if hero.pos.distance_to(chests[i].pos) > supplies.pickup_range(self): return {}
		supplies.collected(self,chests[i].pos)
		return chests.pop_at(i)
	return {}


func is_blocked(a: Vector2, b: Vector2) -> bool:
	for o in obstacles:
		var p: Vector2 = o.pos
		if absf(a.x-p.x) > absf(a.x-b.x)+o.radius or absf(a.y-p.y) > absf(a.y-b.y)+o.radius: continue
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) <= o.radius: return true
	return false


func target_hint() -> String:
	var u := enemy(target_id)
	if u.is_empty(): return ""
	if is_blocked(hero.pos,u.pos): return "地形遮挡"
	return "超出射程" if hero.pos.distance_to(u.pos)>hero.range else ""


func sync_stats() -> void:
	super()
	hero.hero_id = loadout.hero_id
	hero.build = loadout
	hero.name = loadout.hero_title()
	if not hero.has("plumes"): hero.plumes = 0
	if not hero.has("fired"): hero.fired = 0


func skill_changed() -> void:
	if loadout.skill_rank(Book.SOUL)==0: magic.discard(hero)
	if not approach.is_empty() and skill_id(approach.slot)!=approach.action: approach.clear()
	if loadout.free_build: spells.changed(self)
	sync_stats()


func skill_id(i: int) -> int:
	if i < 0 or i > 3: return -1
	if loadout.free_build: return loadout.slots[i]
	return loadout.profile.groups[i]


func _entry(i: int) -> Dictionary:
	var id := skill_id(i)
	return loadout.skill_rows[id] if id >= 0 else Book.EMPTY


func abilities() -> Array:
	return [_entry(0),_entry(1),_entry(2),_entry(3)]


func cost(i: int) -> int:
	var action := skill_id(i)
	return 0 if action<0 else Combat.price(loadout,action,maxi(1,loadout.ranks[i]))


func reach(i: int) -> float:
	var action := skill_id(i)
	return 0.0 if action<0 else Combat.reach(loadout,action)


func radius(i: int) -> float:
	var id := skill_id(i)
	if id == Book.STAR: return Ranger.radius(self,3)
	if id == Book.VORTEX and loadout.stats.scepter: return _entry(i).radius + 40.0
	return _entry(i).radius


func power(i: int) -> int:
	var value: int = _entry(i).power[maxi(0,loadout.ranks[i]-1)]
	if skill_id(i) == Book.ARROW: value += int(loadout.stats.agility)
	if skill_id(i) == Book.STAR and loadout.stats.scepter: value += 120
	return value


func aim_error(i: int, point: Vector2, id: int) -> String:
	match _entry(i).target:
		"self","facing": return ""
		"direction": return "请选择施放方向" if point.is_equal_approx(hero.pos) else ""
		"enemy":
			var target := enemy(id)
			if target.is_empty() or not visible_at(target.pos): return "请选择一名敌人"
			if target.get("item_invulnerable",false): return "目标暂时无敌"
			point = target.pos
			if skill_id(i) == Book.HAMMER and is_blocked(hero.pos,point): return "地形遮挡"
		"ground": pass
		_: return "请先装配主动技能"
	if _mobility_spell(i):
		if hero.pos.distance_to(point) > reach(i): return "超出施法距离"
		if hero.get("item_root", 0.0) > 0: return "定身中，无法位移"
		if not point.is_equal_approx(_outside(point, hero.pos)): return "无法在此落地"
	return ""


func stop() -> void:
	queued_cast.clear()
	approach.clear()
	_attack_move = false
	halted = true
	super()


func _mobility_spell(i: int) -> bool:
	return skill_id(i) in [Book.LEAP,Book.VAULT,Book.BLINK]


func leaping() -> bool:
	return hero.cast_time > 0 and skill_id(SPELL_KEYS.find(hero.cast)) == Book.LEAP


func move_to(pos: Vector2) -> void:
	if phase!="fight" or dying: return
	# No moving shot window. A projectile belongs to the world after launch.
	stop()
	halted = false
	destination = _outside(pos,hero.pos)
	moving = true
	cue.emit("move",destination,destination,0.0)


func pursue(id: int) -> void:
	var prey := enemy(id)
	if prey.is_empty() or not visible_at(prey.pos): return
	_attack_move = false
	approach.clear()
	if phase=="fight" and hero.cast!="":
		# A right click during the windup orders the next attack, without
		# changing the spell's aim or interrupting an ongoing cast.
		moving = false
		focus(id)
		chasing = true
	else: super(id)
	if chasing: halted = false


func attack_move(point: Vector2) -> void:
	if phase != "fight": return
	var target := -1
	var best := 95.0
	for u in enemies:
		if u.hp <= 0: continue
		var dist: float = point.distance_to(u.pos-Vector2(0,24))
		if dist < best and visible_at(u.pos):
			target = u.id
			best = dist
	if target >= 0:
		pursue(target)
	else:
		move_to(point)
		_attack_move = true


func can_aim(i: int) -> bool:
	if phase != "fight" or i < 0 or i > 3 or hero.hp <= 0: return false
	if hero.stun > 0: return _reject("眩晕中，无法施法")
	if _entry(i).target == "passive": return _reject("被动技能无法施放")
	if loadout.ranks[i] <= 0 or skill_id(i) < 0: return _reject("请先装配主动技能")
	if hero.cast == SPELL_KEYS[i]: return _reject("正在施放该技能")
	if hero.cast_left > SKILL_BUFFER+EPS: return _reject("正在施法")
	if hero.cd[i] > SKILL_BUFFER+EPS: return _reject("冷却还剩 %.1f 秒" % hero.cd[i])
	var reserved := cost(SPELL_KEYS.find(hero.cast)) if hero.cast != "" else 0
	if not Core.can_pay(hero, cost(i), reserved): return _reject("法力不足")
	return true


func cast_at(i: int, point: Vector2, id := -1) -> bool:
	if not can_aim(i) or dying: return false
	var reason := aim_error(i,point,id)
	if not reason.is_empty(): return _reject(reason)
	if hero.cast!="" or hero.cd[i]>EPS:
		queued_cast = {"slot":i,"point":point,"id":id,"until":clock+SKILL_BUFFER+2*DT}
		return true
	var entry := _entry(i)
	var resume := chasing and not _mobility_spell(i)
	stop()
	halted = false
	chasing = resume
	if entry.target == "enemy": point = enemy(id).pos
	if entry.target in ["self","facing"]: point = hero.pos
	approach = {"slot":i,"action":skill_id(i),"point":point,
		"id":id if entry.target=="enemy" else -1}
	# A no-target order commits the facing that was visible at key-down.
	if entry.target in ["self","facing"]: _begin_cast()
	else: _position_for_spell(0.0)
	return true


func _begin_cast() -> void:
	var slot: int = approach.slot
	Combat.begin(self,hero,slot,approach.action,approach.point,approach.id)
	approach.clear()


func _position_for_spell(dt: float) -> void:
	var i: int = approach.slot
	if approach.id>0:
		var victim := enemy(approach.id)
		if victim.is_empty() or not visible_at(victim.pos) or victim.get("item_invulnerable",false):
			approach.clear()
			return
		approach.point = victim.pos
	var p: Vector2 = approach.point
	var row := _entry(i)
	# A directional sweep aimed at distant ground still uses its specified range.
	# Cones and arrows take just a direction. A leap must have a legal landing.
	var walk_to_range: bool = row.target in ["ground","enemy"] or row.get("behavior","")=="line_sweep"
	if walk_to_range and hero.pos.distance_to(p)>reach(i)+EPS:
		if dt>0: _walk(hero,p,loadout.stats.speed*SCALE,dt)
		return
	if _mobility_spell(i) and not aim_error(i,p,-1).is_empty():
		approach.clear()
		return
	if Combat.face(hero,hero.pos.direction_to(p),dt): _begin_cast()


func _hero_step(dt: float) -> void:
	hero.moving = false
	if hero.stun>0 or dying:
		queued_cast.clear()
		return
	if not queued_cast.is_empty():
		if clock > queued_cast.until: queued_cast.clear()
		elif hero.cast=="" and hero.cd[queued_cast.slot]<=EPS:
			var next := queued_cast
			queued_cast = {}
			cast_at(next.slot,next.point,next.id)
	if not approach.is_empty():
		_position_for_spell(dt)
		if hero.cast=="": return
	if hero.cast!="":
		Combat.cast_step(self,hero,dt)
		return
	if halted or supplies.channel>0: return
	if _attack_move and moving:
		var next := _nearest(true)
		if not next.is_empty(): pursue(next.id)
	if moving:
		_walk(hero,destination,loadout.stats.speed*SCALE,dt)
		if hero.pos.distance_to(destination)<0.05: moving = false
		return
	var prey := enemy(target_id) if chasing else _nearest(true)
	if prey.is_empty():
		hero.windup = -1.0
		chasing = false
		return
	if hero.pos.distance_to(prey.pos)>hero.range or is_blocked(hero.pos,prey.pos):
		hero.windup = -1.0
		if chasing: _walk(hero,prey.pos,loadout.stats.speed*SCALE,dt)
		return
	if hero.get("item_disarm",false) or (not chasing and hero.recovery>0): return
	Combat.attack(self,hero,prey,dt)


func use_potion(i: int) -> bool:
	if phase in ["fight","ready"] and i in [0,1] and loadout.potions[i] <= 0:
		return _reject("药剂已用完，可清剿小队或分解背包装备补充")
	return super(i)


func use_item(slot: int, point := Vector2.INF, id := -1) -> bool:
	if phase != "fight" or hero.hp<=0 or slot<0 or slot>=loadout.gear.size(): return false
	var item: int = loadout.gear[slot]
	if item < 0: return false
	if hero.stun>0 and item!=115: return _reject("眩晕中，无法使用道具")
	if id < 0 and point == Vector2.INF and ItemEffects.target(item)=="enemy":
		id = _nearest().get("id",-1)
	var used := supplies.use(self,slot,point,id) if item >= 187 else item_effects.use(self,slot,point,id)
	# Blink and wards take effect immediately, before another input can open a shop.
	if used: exploration.update(self)
	return used


func _advance_spells(dt: float) -> void:
	magic.advance(self,dt)


func sees(owner: Dictionary, target: Dictionary) -> bool:
	if owner.id==hero.id: return visible_at(target.pos)
	return target.hp>0 and not target.get("item_hidden",false) and not supplies.smoked(self) \
		and owner.pos.distance_to(target.pos)<=Exploration.SIGHT and not is_blocked(owner.pos,target.pos)


func hostile_hit(h: Dictionary, amount: float, skill: String, pure: bool) -> void:
	var prior := _attacker
	_attacker = h
	if pure: _take_wound(amount,skill,false,false)
	else: _hurt(amount,skill,true)
	_attacker = prior


func death_hit(u: Dictionary, amount: float) -> void:
	if u.has("hero_id"): amount = Core.mitigate(amount, Core.Mitigation.RESISTANCE, u.build.stats.resistance)
	_apply_damage(u,amount,"magic")


func _outside(point: Vector2, previous: Vector2) -> Vector2:
	var pos := point.clamp(FIELD_MARGIN,WORLD_SIZE-FIELD_MARGIN)
	for o in obstacles:
		var r: float = o.radius + FOOT_CLEARANCE
		if pos.distance_squared_to(o.pos) >= r*r: continue
		var d: Vector2 = pos - o.pos
		if d.is_zero_approx(): d = previous - o.pos
		if d.is_zero_approx(): d = Vector2.RIGHT
		return o.pos + d.normalized()*r
	return pos


func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
	if u.get("item_root",0.0)>0:
		u.moving = false
		return
	if u.id!=0: speed *= u.get("item_speed",1.0)
	# Steer around the first nearby disk. Keep the chosen side while the
	# target moves behind it, so a chase cannot flip sides on every step.
	var p: Vector2 = u.pos
	var near := p.move_toward(goal,125.0)
	var waypoint := goal
	var blocked := false
	for o in obstacles:
		var center: Vector2 = o.pos
		var r: float = o.radius+FOOT_CLEARANCE
		if p.distance_squared_to(center) > (125+r)*(125+r): continue
		var closest := Geometry2D.get_closest_point_to_segment(center,p,near)
		if closest.distance_to(center) >= r-0.01: continue
		var radial := center.direction_to(p)
		var angle := radial.angle_to(goal-center)
		if u.get("bypass",Vector2.ZERO) != center:
			u.side = -1.0 if angle < 0.0 else 1.0
			u.bypass = center
		waypoint = center + radial.rotated(u.side*0.42)*(r+5.0)
		blocked = true
		break
	if not blocked: u.bypass = Vector2.ZERO
	if not Combat.face(u,p.direction_to(waypoint),dt):
		u.moving = false
		return
	if u.id!=0 and u.get("weak_until",0.0)>clock: speed *= Skills.NOVA_MOVE_FACTOR
	var next := _outside(p.move_toward(waypoint,speed*dt),p)
	u.moving = p.distance_squared_to(next)>0.000001
	if u.moving:
		u.dir = p.direction_to(next)
		u.pos = next


func _engage(group: Dictionary) -> void:
	if group.state == "chase": return
	if group.has("event"): exploration.begin(self,group.event)
	group.active = true
	group.state = "chase"
	group.spell_at = clock + 1.1


func _sense() -> void:
	var hidden: bool = hero.get("item_hidden",false)
	var smoked := supplies.smoked(self)
	for group in squads:
		if group.get("separate_aggro",false) or (group.boss and not group.get("fixed_camp",false)): continue
		var d: float = group.home.distance_to(hero.pos)
		if group.active:
			if d > LEASH or hidden:
				group.active = false
				group.state = "return"
				for u in group.members: _cancel(u)
			continue
		if hidden or smoked: continue
		if d > ALERT_RANGE + 105.0 and group.state == "idle": continue
		for u in group.members:
			if hero.pos.distance_to(u.pos) < ALERT_RANGE and d < LEASH and not is_blocked(hero.pos,u.pos):
				_engage(group)
				break


func _patient(healer: Dictionary) -> Dictionary:
	return EnemyAI.patient(_by_squad[healer.squad_id],healer)


func _begin_threat(u: Dictionary) -> bool:
	if u.special == "" or u.next_cast > clock or u.get("item_silence",0.0)>0: return false
	var group: Dictionary = _by_squad[u.squad_id]
	if clock < group.spell_at: return false
	var skill := EnemyAI.choose(self,u,group)
	if skill.is_empty(): return false
	var victim := _patient(u) if skill=="heal" else hero
	return EnemyAI.begin(self,u,group,victim,skill)


func _threat_step(u: Dictionary, dt: float) -> void:
	EnemyAI.advance(self,u,dt)


func stun_enemy(u: Dictionary, seconds: float) -> void:
	if u.cast != "rush":
		super(u,seconds)
		return
	interrupts += 1
	last_event = "打断了%s的冲锋" % u.name
	notice.emit(last_event)
	cue.emit("interrupt",u.pos,u.pos,0.0)
	_cancel(u)
	Core.extend_status(u, "stun", seconds)


func _shoot(u: Dictionary, target: Dictionary, amount: float, speed: float) -> void:
	super(u,target,amount,speed)
	# Consume a break-invisibility bonus at launch, even if this projectile
	# later loses its target. It cannot transfer to the following attack.
	if u.id==hero.id:
		spells.on_swing(self,bolts.back())
		return
	# Keep the shooter even after a kill so that a returning bolt can land
	# without attributing reflected damage to another member of its squad.
	bolts.back().attacker = u


func _advance_bolts(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if bolt.get("launched",-1.0)==clock: continue
		var victim := enemy(bolt.id) if bolt.friendly else hero
		if not victim.is_empty():
			bolt.dir = bolt.pos.direction_to(victim.pos)
			bolt.pos = bolt.pos.move_toward(victim.pos,bolt.speed*dt)
			if bolt.pos.distance_to(victim.pos)>0.1: continue
			if bolt.friendly:
				_resolve_hit(victim,bolt.amount,false,bolt)
			else:
				_attacker = bolt.attacker
				_hurt(bolt.amount,bolt.source+"普攻",false)
				_attacker = {}
		bolts.remove_at(i)


func _mob_step(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.recovery>0 or (not u.boss and hero.get("item_hidden",false)): return
	if u.cast!="":
		var previous_stun: float = hero.stun
		_threat_step(u,dt)
		if hero.get("item_cyclone",false): hero.stun = previous_stun
		return
	if _begin_threat(u): return
	if EnemyAI.reposition(self,u,dt):
		u.windup = -1.0
		return
	if hero.pos.distance_to(u.pos)>u.range or is_blocked(hero.pos,u.pos):
		u.windup = -1.0
		_walk(u,hero.pos,u.speed,dt)
		return
	if u.get("item_disarm",0.0)>0:
		u.windup = -1.0
		return
	Combat.attack(self,u,hero,dt)


func _update_groups(dt: float) -> void:
	_active.clear()
	for group in squads:
		if group.state == "idle": continue
		var returned := true
		for u in group.members:
			if u.hp <= 0: continue
			_tick_actor(u, dt, u.get("item_attack_speed",1.0))
			if group.active:
				_active.append(u)
				_attacker = u
				_mob_step(u,dt)
				_attacker = {}
			else:
				Core.restore(u, u.max_hp*dt*0.16)
				_walk(u,u.home,u.speed*1.25,dt)
				if u.moving or u.hp<u.max_hp: returned = false
		if not group.active and returned: group.state = "idle"
		if not group.members.is_empty(): group.pos = group.members[0].pos
	# Arena separation is quadratic. Only engaged hunters need it. Avoid
	# swapping the master list in the middle of spells or signal dispatch.
	if not _active.is_empty():
		var all := enemies
		enemies = _active
		_separate()
		enemies = all


func _hit(u: Dictionary, amount: float, spell: bool) -> void:
	var shot := {}
	if not spell: spells.on_swing(self,shot)
	_resolve_hit(u,amount,spell,shot)


func _resolve_hit(u: Dictionary, amount: float, spell: bool, shot: Dictionary) -> void:
	if u.hp<=0 or hero.hp<=0 or u.get("item_invulnerable",false): return
	var critical := false
	if not spell:
		var factor := supplies.attack_factor(self,u)
		if factor<=0: return
		amount *= factor
		if u.hp > u.max_hp*0.75: amount *= 1.0+shot.ambush/100.0
		critical = _rng.randf()<loadout.stats.crit_chance
		if critical: amount *= loadout.stats.crit
		amount = item_effects.before_attack(self,u,amount+shot.bonus)
	else:
		amount *= 1.0+loadout.stats.get("spell",0.0)
	var actual := deal(u,amount,"magic" if spell else "physical")
	if actual <= 0.0: return
	if critical: cue.emit("critical",u.pos,hero.pos,actual)
	var drain: float = loadout.stats.get("spell_leech" if spell else "leech",0.0)
	if drain>0.0: Core.restore(hero, actual*drain)
	if not spell:
		spells.on_hit(self,u,actual,shot)
		item_effects.on_attack(self,u,actual)


## Item and summon effects use this entry point; recursively triggering
## another attack (cleave, chain lightning, reflection) is never intended.
func deal(u: Dictionary, amount: float, damage_type := "magic") -> float:
	if hero.hp <= 0: return 0.0
	if u.has("hero_id") and damage_type=="magic":
		if u.get("immune",0.0)>0: return 0.0
		amount = Core.mitigate(amount, Core.Mitigation.RESISTANCE, u.build.stats.resistance)
	var dealt := _apply_damage(u,amount,damage_type)
	if dealt>0: hits += 1
	return dealt


func _apply_damage(u: Dictionary, amount: float, damage_type: String) -> float:
	if u.is_empty() or u.hp<=0 or u.get("item_invulnerable",false): return 0.0
	amount = item_effects.modify_hit(self,u,amount,damage_type)
	if amount<=0: return 0.0
	var group: Dictionary = _by_squad[u.squad_id]
	_engage(group)
	_danger_until = clock+6.0
	var prior: float = u.hp
	super._hit(u,amount,damage_type!="physical")
	var actual: float = prior-u.hp
	if u.hp<=0: _defeated(u,group)
	return actual


func _defeated(u: Dictionary, group: Dictionary) -> void:
	_dirty = true
	_by_id.erase(u.id)
	# A dominated escort changes sides. Remove it from the enemy roster
	# without crediting a kill, gold, experience or kill-triggered effects.
	if finishing or u.get("dominated",false): return
	magic.collect(hero,u)
	if u.has("hero_id"): magic.requiem(self,u,true)
	kills += 1
	if u.captain:
		if u.boss: boss_kills += 1
		else: captain_kills += 1
		group.captain_id = -1
		chests.append({"id":group.id, "pos":u.pos, "tier":group.tier, "level":u.level,
			"boss":group.boss, "squad_id":group.id})
		notice.emit("首领宝箱已掉落" if u.boss else "队长宝箱已掉落")
	_award_kill(u)


func _award_kill(u: Dictionary) -> void:
	var xp: int = (105 + u.level*17) if u.captain else (45 + u.level*9)
	if u.kind=="boss": xp *= 4
	# Stronger camps already bring extra escorts and better components.
	var paid_level := mini(10, u.level)
	var gold := 32 + 2*paid_level if u.captain else 10 + paid_level
	if u.kind=="boss": gold = 250 + 10*mini(25, u.level)
	if u.has("camp_xp"):
		xp = u.camp_xp
		gold = u.camp_gold
	if u.get("midas",false):
		gold = 190
		xp = floori(xp*2.5)
	loadout.gold += gold
	cue.emit("gold",u.pos,u.pos,gold)
	spells.on_kill(self,u)
	item_effects.on_kill(self,u)
	var before: int = loadout.level
	loadout.gain_xp(xp)
	if loadout.level>before:
		sync_stats()
		cue.emit("level",hero.pos,hero.pos,loadout.level)
		notice.emit("等级提升  ·  Lv.%d" % loadout.level)


func _hurt(amount: float, source: String, spell: bool) -> void:
	if hero.hp<=0 or hero.get("item_cyclone",false): return
	if source in ["物理狙击","魔法爆发"] and item_effects.blocks_spell(self):
		notice.emit("法术抵挡  ·  "+source)
		cue.emit("block",hero.pos,hero.pos,0.0)
		return
	var normal := source.ends_with("普攻")
	if normal:
		if _rng.randf()<loadout.stats.evasion:
			cue.emit("block",hero.pos,hero.pos,0.0)
			return
		var shield := item_effects.block_profile(loadout,_attacker)
		if shield.y>0 and _rng.randf()<shield.y:
			amount = maxf(0,amount-shield.x)
			cue.emit("block",hero.pos,hero.pos,0.0)
	if spell:
		if hero.immune>0:
			cue.emit("block",hero.pos,hero.pos,0.0)
			return
		amount = Core.mitigate(amount, Core.Mitigation.RESISTANCE, loadout.stats.resistance)
	else:
		amount *= item_effects.physical_multiplier(self)
	_take_wound(amount,source,spell,normal)


func _take_wound(amount: float, source: String, spell: bool, normal: bool) -> void:
	amount = item_effects.on_hurt(self,_attacker,amount,spell,normal)
	if amount<=0: return
	amount = minf(hero.hp,supplies.incoming(self,amount,source,spell))
	if amount<=0: return
	_danger_until = clock+6.0
	combat_core.damage(hero, amount)
	hero.flash = 0.16
	damage_taken[source] = damage_taken.get(source,0.0)+amount
	last_event = "%s造成 %d 点伤害" % [source,roundi(amount)]
	cue.emit("hurt",hero.pos,hero.pos,amount)
	if hero.hp<=0: supplies.revive(self)


func _sweep() -> void:
	# Finish iterating all hits (including area spells) before removing any
	# actors. A captain can drop a chest while its surviving squad stays live.
	_dirty = false
	for i in range(enemies.size()-1,-1,-1):
		var u := enemies[i]
		if u.hp > 0: continue
		enemies.remove_at(i)
		var group: Dictionary = _by_squad[u.squad_id]
		group.members.erase(u)
		if not group.members.is_empty():
			group.pos = group.members[0].pos
			continue
		_by_squad.erase(group.id)
		squads.erase(group)
		cleared_squads += 1
		if group.has("event"): exploration.cleared(self,group)
		if group.boss:
			boss_count -= 1
		elif not group.get("fixed_camp",false):
			_queue_respawn(group)
		if cleared_squads % 3 == 0:
			for j in 2: loadout.potions[j] += 1
		Core.restore(hero, hero.max_hp*0.055)
		Core.restore(hero, hero.max_mp*0.12, true)


func _queue_respawn(group: Dictionary) -> void:
	_pending.append({"at":clock+_rng.randf_range(24,30), "from":group.home})


func _finish(win: bool) -> void:
	if not win and not finishing:
		finishing = true
		stop()
		magic.effects.clear()
		magic.requiem(self,hero,true)
		if not magic.effects.is_empty():
			dying = true
			return
	super(win)


func _tick(dt: float) -> void:
	if dying:
		clock += dt
		magic.advance(self,dt)
		if magic.effects.is_empty():
			dying = false
			_finish(false)
		return
	magic.statuses(self,dt)
	clock += dt
	if hero.hp <= 0:
		_finish(false)
		return
	if _dirty: _sweep()
	_schedule()
	if clock >= _presence_check:
		_sense()
		_presence_check = clock + 0.12
	potion_cd = maxf(0.0,potion_cd-dt)
	loadout.tick(dt)
	supplies.tick(self,dt)
	item_effects.tick(self,dt)
	sync_stats()
	_tick_actor(hero,dt)
	Combat.tick_skills(hero,dt)
	var resting := clock >= _danger_until
	Core.restore(hero, (loadout.stats.hp_regen+(hero.max_hp*0.006 if resting else 0.0))*dt)
	Core.restore(hero, (loadout.stats.regen+(hero.max_mp*0.019 if resting else 0.0))*dt, true)
	_update_groups(dt)
	_advance_spells(dt)
	_advance_bolts(dt)
	if hero.hp <= 0:
		_finish(false)
		return
	var locked := enemy(target_id)
	if not locked.is_empty() and not visible_at(locked.pos):
		target_id = -1
		chasing = false
		hero.windup = -1.0
	_hero_step(dt)
	exploration.update(self)
	if _dirty: _sweep()
