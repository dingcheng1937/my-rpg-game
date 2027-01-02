extends "res://scenes/hunt/battle.gd"
## One simulation and one clock. hero/loadout describe only the UI selection.
## The actors themselves own the orders, costs, buffs and attack timers.
const Build = preload("res://scenes/hunt/loadout.gd")
const View = preload("res://scenes/rpg/member_view.gd")
const PartyMagic = preload("res://scenes/rpg/party_magic.gd")
const PartyVision = preload("res://scenes/rpg/party_vision.gd")
const ROLES := [1, 2, 0] # Vanguard, ranger, mage
const MAX_MEMBERS := 6

var mode: String
var party: Array[Dictionary] = []
var members := {}
var cue_actor := {}
var objective := {}
var in_combat := false
var order_log: Array[Dictionary] = []
var command_queue # Optional, used by the tactics scene at fixed-step boundaries.
var solo := false
var world_extent := WORLD_SIZE

func _init(kind := "practice", count := 3, seed_value := 18) -> void:
	mode = kind
	solo = count == 1
	super(_build(0,seed_value),seed_value)
	magic = PartyMagic.new()
	magic.effects = effects
	for i in clampi(count,1,MAX_MEMBERS):
		var run = loadout if i == 0 else _build(i,seed_value)
		var h := _actor(0 if i == 0 else -i-1,"hero",spawn_point+_offset(i))
		h.merge({"party_index":i, "name":run.hero_title(), "hero_id":run.hero_id,
			"build":run, "hp":run.stats.max_hp, "max_hp":run.stats.max_hp,
			"mp":run.stats.max_mp, "max_mp":run.stats.max_mp, "range":run.stats.range*SCALE,
			"cd":[0.0,0.0,0.0,0.0], "immune":0.0, "drum":0.0, "stacks":0, "stack_left":0.0,
			"plumes":0,"fired":0,"order":"idle","goal":h.pos,"target_id":-1,
			"hold":false,"stopped":false,"potions":2,"potion_left":0.0,
			"dealt":0.0,"taken":0.0,"dead":false,"orders":0,"attacks":0,
			"mana_spent":0,"potions_used":0})
		h.dir = Vector2.DOWN if solo and mode=="hunt" else Vector2.RIGHT
		party.append(h)
		members[h.id] = h
	select_member(0)
	exploration = _new_vision()
	exploration.init_fog()
	exploration.update(self)
	start()
	in_combat = mode == "pressure"

func _new_vision() -> PartyVision:
	return PartyVision.new()

func _offset(i: int) -> Vector2:
	if i == 0: return Vector2.ZERO
	return Vector2(-72 - 62 * ((i-1) >> 1), -55 if i % 2 else 55)

func _build(index: int, seed_value: int):
	var run := Build.new()
	run.start_build(2 if solo else ROLES[index % ROLES.size()],seed_value)
	run.claim(36,2)
	run.claim(18,3)
	run.claim(48)
	return run

func _setup_world() -> void:
	if mode != "practice":
		super()
		objective = squads[0]
		return
	# The practice range has two passive targets and a live sparring guard.
	for offset in [Vector2(430,102),Vector2(430,-102),Vector2(-225,-183),
			Vector2(20,227),Vector2(-400,142),Vector2(570,-214)]:
		obstacles.append({"pos":SPAWN+offset,"radius":50.0,
			"kind":"rock" if offset.x==430 else "tree"})
	for offset in [Vector2(230,0),Vector2(290,-105),Vector2(-326,0)]:
		var group := _create_squad(SPAWN+offset,1,false,"G",true)
		var foe: Dictionary = group.members[0]
		foe.dummy = offset.x > 0
		foe.name = "练习靶" if foe.dummy else "陪练盾卫"
		foe.max_hp = 420.0 if foe.dummy else 520.0
		foe.hp = foe.max_hp

func remaining() -> int:
	var roster: Array = enemies if objective.is_empty() else objective.members
	var n := 0
	for u in roster:
		if u.hp>0: n += 1
	return n

## The roster owns progression and defeat. A mode can add commandable units
## without giving them party slots, builds or a vote in the defeat check.
func command_units() -> Array[Dictionary]:
	return party

func unit_at(index: int) -> Dictionary:
	return party[index] if index>=0 and index<party.size() else {}

func visible_at(p: Vector2) -> bool:
	if mode == "practice": return true
	for h in command_units():
		if h.hp > 0 and h.pos.distance_squared_to(p) <= Exploration.SIGHT*Exploration.SIGHT:
			return true
	return false

func select_member(index: int) -> bool:
	if index < 0 or index >= party.size() or party[index].hp <= 0: return false
	hero = party[index]
	loadout = hero.build
	_project_selection()
	return true

func _project_selection() -> void:
	target_id = hero.target_id
	destination = hero.goal
	moving = hero.order in ["move","attack_move"]
	chasing = hero.order == "attack"
	halted = hero.stopped

func _idle(h: Dictionary) -> void:
	_cancel(h)
	h.order = "idle"
	h.moving = false
	h.stopped = false
	h.target_id = -1
	h.goal = h.pos

func _record(h: Dictionary, action: String, point: Vector2, victim: int) -> void:
	h.orders += 1
	if order_log.size() >= 512: order_log.pop_front()
	order_log.append({"at":clock,"unit":h.id,"order":action,"point":point,"target":victim})

func command(action: String, point := Vector2.ZERO, victim := -1) -> bool:
	return command_for(hero,action,point,victim)

# Paused replacements must pass the same checks as live orders before they
# displace a valid plan. Recheck on execution because queued targets can die.
func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	if phase != "fight" or h.hp <= 0: return false
	if action in ["stop","guard","stance"]: return true
	if h.stun > 0: return false
	if action == "potion":
		return h.potions > 0 and h.potion_left <= EPS and h.hp < h.max_hp
	if action == "cast":
		var price := Combat.price(h.build,h.build.slots[0],maxi(1,h.build.ranks[0]))
		return h.cd[0] <= EPS and Core.can_pay(h, price) and h.order != "cast" and not h.pos.is_equal_approx(point)
	if action == "attack":
		var foe := enemy(victim)
		return not foe.is_empty() and visible_at(foe.pos)
	return action in ["move","attack_move"]

# Target the actor directly. Issuing a group order must never change the
# displayed hero or use that hero's spell cost for the rest of the group.
func command_for(h: Dictionary, action: String, point := Vector2.ZERO, victim := -1) -> bool:
	if not can_command_for(h,action,point,victim): return false
	if action == "guard":
		_idle(h)
		h.hold = false # Idle actors auto-attack in range without pursuing.
	elif action == "stance":
		h.hold = not h.hold
		h.stopped = false
		if h.order == "idle":
			h.windup = -1.0
			h.target_id = -1
	elif action == "potion":
		var heal := minf(h.max_hp-h.hp,h.max_hp*0.35)
		Core.restore(h, heal)
		h.potions -= 1
		h.potions_used += 1
		h.potion_left = POTION_CD
		cue.emit("heal",h.pos,h.pos,heal)
	elif action == "stop":
		_idle(h)
		h.stopped = true
	elif action == "cast":
		_idle(h)
		h.order = "cast"
		h.goal = point
	elif action == "attack":
		var foe := enemy(victim)
		if h.order == "attack" and h.target_id == victim: return true
		_idle(h)
		h.order = action
		h.target_id = victim
		h.goal = foe.pos
	elif action in ["move","attack_move"]:
		_idle(h)
		h.order = action
		h.goal = _outside(point,h.pos)
		cue.emit("move",h.goal,h.goal,0.0)
	else:
		return false
	_record(h,action,point,victim)
	if h.id == hero.id: _project_selection()
	return true

func _nearest_in_range(h: Dictionary) -> Dictionary:
	var best := {}
	var dist: float = h.range*h.range
	for foe in enemies:
		if foe.hp<=0: continue
		var d: float = h.pos.distance_squared_to(foe.pos)
		if d>dist or is_blocked(h.pos,foe.pos): continue
		dist = d
		best = foe
	return best

func _member_step(h: Dictionary, dt: float) -> void:
	h.moving = false
	_tick_actor(h,dt)
	Combat.tick_skills(h,dt)
	h.potion_left = maxf(0,h.potion_left-dt)
	if h.stun > 0:
		_idle(h)
		return
	if h.order == "cast":
		_cast_member(h,dt)
		return
	if h.stopped: return
	if h.order == "idle" and h.hold: return
	var foe := {}
	if h.order == "attack":
		foe = enemy(h.target_id)
		if foe.is_empty() or not visible_at(foe.pos):
			_idle(h)
			return
		h.goal = foe.pos
		if h.pos.distance_to(foe.pos) > h.range or is_blocked(h.pos,foe.pos):
			h.windup = -1.0
			_walk(h,h.goal,h.build.stats.speed*SCALE,dt)
			return
	elif h.order != "move":
		foe = _nearest_in_range(h)
		h.target_id = foe.get("id",-1)
	if not foe.is_empty():
		_attack(h,foe,dt)
	elif h.order in ["move","attack_move"]:
		h.windup = -1.0
		_walk(h,h.goal,h.build.stats.speed*SCALE,dt)
		if h.pos.distance_to(h.goal)<1.0: _idle(h)
	else:
		h.windup = -1.0

func _cast_member(h: Dictionary, dt: float) -> void:
	var run = h.build
	var action: int = run.slots[0]
	var row: Dictionary = run.skill_rows[action]
	if h.cast == "":
		# Hunt's fire wave approaches a distant point before winding up.
		# The arc and arrow only use that point to choose a direction.
		if row.get("behavior","")=="line_sweep" and h.pos.distance_to(h.goal)>row.reach+EPS:
			_walk(h,h.goal,run.stats.speed*SCALE,dt)
			return
		if not Combat.face(h,h.pos.direction_to(h.goal),dt): return
		Combat.begin(self,h,0,action,h.goal,-1)
		h.cast = "q"
	if not Core.advance_cast(h, dt, EPS): return
	var price := Combat.price(run,action,run.ranks[0])
	if Core.can_pay(h, price) and h.cd[0] <= EPS:
		combat_core.release(h, h.cd, 0, price, row.cd[run.ranks[0]-1])
		h.mana_spent += price
		cue_actor = h
		cue.emit("cast_q",h.pos,h.aim,0.0)
		magic.release(View.new(self,h),h,action,{})
		cue_actor = {}
		h.recovery = run.base.backswing
	_idle(h)

func _attack(source: Dictionary, victim: Dictionary, dt: float) -> void:
	if source.get("attack_id",-1) != victim.id:
		source.attack_id = victim.id
		source.windup = -1.0
	if not Combat.face(source,source.pos.direction_to(victim.pos),dt) or source.timer>EPS: return
	var ally := source.has("party_index")
	var stats: Dictionary = source.build.stats if ally else source
	var point: float = maxf(dt,stats.attack_point)
	# Party attacks historically round with EPS (1e-5), not the solo 1e-6.
	if not Core.attack(source, dt, point, stats.period, 1.0-EPS, true, 1.0, EPS): return
	source.released_at = clock
	var profile: Dictionary = source.build.profile.roll if ally else source.roll
	var amount := Combat.damage(roll,profile,stats.dmg)
	var speed: float = source.build.base.projectile_speed*SCALE if ally else source.projectile_speed
	if ally:
		shots += 1
		source.attacks += 1
		cue_actor = source
		cue.emit(source.build.profile.get("sound","bolt") if speed>0 else "swing",source.pos,victim.pos,0.0)
		cue_actor = {}
	if speed > 0:
		_shoot(source,victim,amount,speed)
	elif ally:
		strike(source,victim,amount,"physical")
	else:
		wound(victim,amount,source.name+"普攻",false)
		source.recovery = source.hit_recovery

func _shoot(u: Dictionary, target: Dictionary, amount: float, speed: float) -> void:
	bolts.append({"pos":u.pos,"dir":u.dir,"id":target.id,"target_id":target.id,
		"source_id":u.id,"attacker":u,"friendly":u.has("party_index"),
		"amount":amount,"speed":speed,"source":u.name,"launched":clock})

func _advance_bolts(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if bolt.launched == clock: continue
		var v: Dictionary = enemy(bolt.target_id) if bolt.friendly else members.get(bolt.target_id,{})
		if not v.is_empty() and v.hp>0:
			bolt.dir = bolt.pos.direction_to(v.pos)
			bolt.pos = bolt.pos.move_toward(v.pos,bolt.speed*dt)
			if bolt.pos.distance_to(v.pos)>0.1: continue
			if bolt.friendly: strike(bolt.attacker,v,bolt.amount,"physical")
			else: wound(v,bolt.amount,bolt.source+"普攻",false)
		bolts.remove_at(i)

func strike(source: Dictionary, victim: Dictionary, amount: float, kind: String) -> float:
	if victim.is_empty() or victim.hp<=0: return 0.0
	var previous := cue_actor
	cue_actor = source
	var actual := _apply_damage(victim,amount,kind)
	cue_actor = previous
	source.dealt += actual
	if actual > 0: hits += 1
	return actual

func wound(victim: Dictionary, amount: float, label: String, spell: bool) -> void:
	if victim.hp<=0: return
	var stats: Dictionary = victim.build.stats
	var taken := combat_core.damage(victim, amount,
		Core.Mitigation.RESISTANCE if spell else Core.Mitigation.ARMOR,
		stats.resistance if spell else stats.armor)
	victim.taken += taken
	victim.flash = 0.16
	damage_taken[label] = damage_taken.get(label,0.0)+taken
	last_event = "%s受到%s伤害 %d" % [victim.name,label,roundi(taken)]
	cue.emit("hurt",victim.pos,victim.pos,taken)

func _defeated(u: Dictionary, group: Dictionary) -> void:
	_dirty = true
	_by_id.erase(u.id)
	kills += 1
	if u.captain:
		group.captain_id = -1
		captain_kills += 1
		if _drops_chest(group):
			chests.append({"id":group.id,"pos":u.pos,"tier":group.tier,"level":u.level,
				"squad_id":group.id,"boss":group.boss})
			cue.emit("pickup",u.pos,u.pos,0.0)

func _drops_chest(_group: Dictionary) -> bool:
	return mode != "practice"

func _sweep() -> void:
	_dirty = false
	for i in range(enemies.size()-1,-1,-1):
		var foe := enemies[i]
		if foe.hp > 0: continue
		var group: Dictionary = _by_squad[foe.squad_id]
		group.members.erase(foe)
		enemies.remove_at(i)
		if group.members.is_empty():
			group.active = false
			squads.erase(group)
			_by_squad.erase(group.id)
			cleared_squads += 1
			if group.boss: boss_count -= 1

func _check_party() -> void:
	for h in party:
		if h.hp<=0 and not h.dead:
			h.dead = true
			_idle(h)
			notice.emit(h.name+" 阵亡")
	if hero.hp>0: return
	for i in range(1,party.size()):
		if select_member((hero.party_index+i)%party.size()): return
	phase = "lost"

func _sense() -> void:
	var scouts := command_units()
	for group in squads:
		if group.get("separate_aggro",false) or group.members[0].get("dummy",false): continue
		var closest := INF
		for h in scouts:
			if h.hp<=0: continue
			var d: float = group.home.distance_to(h.pos)
			closest = minf(closest,d)
			if group.active or d>ALERT_RANGE+105.0: continue
			for u in group.members:
				if u.hp>0 and u.pos.distance_to(h.pos)<ALERT_RANGE and not is_blocked(u.pos,h.pos):
					_engage(group)
					break
		if group.active and not group.boss and closest>LEASH:
			group.active = false
			group.state = "return"
			for u in group.members:
				_cancel(u)
				u.erase("victim")
				u.erase("trail")

func _victim(u: Dictionary) -> Dictionary:
	var best := {}
	var dist := INF
	for h in party:
		if h.hp<=0 or is_blocked(u.pos,h.pos): continue
		var d: float = u.pos.distance_to(h.pos)
		if d > Exploration.SIGHT: continue
		if u.get("victim",-1)==h.id: return h
		if d < dist:
			best = h
			dist = d
	return best

func _mob_step(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.get("dummy",false) or u.stun>0 or u.recovery>0: return
	var v := _victim(u)
	if v.is_empty():
		u.windup = -1.0
		if u.has("trail"): _walk(u,u.trail,u.speed,dt)
		return
	u.victim = v.id
	u.trail = v.pos
	if u.pos.distance_to(v.pos)>u.range:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
	else: _attack(u,v,dt)

func _separate() -> void:
	var all := command_units() + (enemies if mode=="practice" else _active)
	for i in all.size():
		var a: Dictionary = all[i]
		if a.hp<=0: continue
		for j in range(i+1,all.size()):
			var b: Dictionary = all[j]
			if b.hp<=0: continue
			var dist: float = a.pos.distance_to(b.pos)
			var spacing := 34.0
			if a.id>0:
				spacing = 80.0 if a.kind=="boss" or b.kind=="boss" else 56.0
			elif b.id>0:
				var melee: bool = a.build.melee if a.has("build") else not a.ranged
				spacing = 64.0 if b.kind=="boss" else (54.0 if melee else 46.0)
			if dist>=spacing: continue
			var axis: Vector2 = a.pos.direction_to(b.pos) if dist>EPS else Vector2.RIGHT
			var push := axis*(spacing-dist)*(0.45 if a.id<=0 and b.id>0 else 0.4)
			if mode=="survival" and b.id<=0 and (a.hold or b.hold):
				if not a.hold and a.cast=="": a.pos = _outside(a.pos-push*2,a.pos)
				if not b.hold and b.cast=="": b.pos = _outside(b.pos+push*2,b.pos)
				continue
			if a.cast=="" and (a.id>0 or b.id<=0) and not a.get("dummy",false):
				a.pos = _outside(a.pos-push,a.pos)
			if b.cast=="" and not b.get("dummy",false):
				b.pos = _outside(b.pos+push,b.pos)

func _tick(dt: float) -> void:
	clock += dt
	_check_party()
	if phase != "fight":
		in_combat = false
		exploration.update(self)
		return
	if command_queue != null: command_queue.advance(self)
	if _dirty: _sweep()
	if clock>=_presence_check:
		_sense()
		_presence_check = clock+0.12
	_update_groups(dt)
	if _active.is_empty(): _separate()
	magic.advance(self,dt)
	_advance_bolts(dt)
	for h in party:
		if h.hp > 0: _member_step(h,dt)
	if _dirty: _sweep()
	_check_party()
	_project_selection()
	exploration.update(self)
	_resolve_encounter()

func _resolve_encounter() -> void:
	in_combat = false
	for group in squads:
		if group.active:
			in_combat = true
			break
	if phase=="fight" and remaining()==0: phase = "won"
