extends "res://scenes/rpg/defense/abilities.gd"
## The road, both camps and the red flag share the party simulation. None of
## the local objectives depends on the whole field being out of combat.
const Economy = preload("res://scenes/rpg/defense/economy.gd")
const FIRE_RADIUS := 160.0
const BASE_HP := 1200.0
const BASE_ID := -100
const BOSS_RADIUS := 385.0
const MARCH := 1230.0
const MARCH_SPEED := 54.0
const BOMBARD := 375.0
const INTERVAL := 69.0
const NORMAL_BOSS_WAVE := 9
const EARLY_BOSS_WAVE := 7
const CAMP_REWARD := 2000
const DEFENSE_REWARD := 400

var near_pos := SPAWN + Vector2(480,-510)
var far_pos := SPAWN + Vector2(1050,600)
var boss_pos := SPAWN + Vector2(1850,0)
var near_camp := {}
var far_camp := {}
var near_cleared := false
var far_cleared := false
var boss := {}
var boss_dead := false
var next_wave_at := 6.0
var loss_reason := ""
var base_hp: float:
	get: return members[BASE_ID].hp
	set(value): members[BASE_ID].hp = value
var events: Array[Dictionary] = []
var _reinforcements_cut := false
var _waves: Array[Dictionary] = []
var _warned := false
var _last_damage_at := -INF
var _last_return := -INF


func _init(_count := 3, seed_value := 18) -> void:
	super("defense",3,seed_value)
	economy = Economy.new()
	# A target for hostile projectiles, never a selectable party member.
	members[BASE_ID] = {"id":BASE_ID,"pos":fire_pos,"hp":BASE_HP}
	for h in party:
		h.build.gold = 0
		h.deaths = 0
		h.at_fire = true
	exploration._reveal(fire_pos,560)
	exploration._reveal(near_pos,210)
	exploration._reveal(far_pos,210)
	exploration._reveal(boss_pos,BOSS_RADIUS)


func _offset(i: int) -> Vector2:
	return [Vector2.ZERO,Vector2(-85,-70),Vector2(-85,70)][i]


func _setup_world() -> void:
	# Leave the middle clear for the marching column and open a fork to
	# either camp. The landmarks are known, the defenders are not.
	for p in [Vector2(-355,-180),Vector2(-278,247),Vector2(60,-270),
			Vector2(350,230),Vector2(528,-215),Vector2(756,-255),
			Vector2(820,260),Vector2(1140,-227),Vector2(1370,249),
			Vector2(270,-696),Vector2(747,-595),Vector2(864,805),
			Vector2(1290,717),Vector2(1530,-370),Vector2(1850,490)]:
		var i := obstacles.size()
		obstacles.append({"pos":SPAWN+p, "kind":"rock" if i%3==0 else "tree",
			"radius":40.0+4*(i%4)})
	near_camp = _create_squad(near_pos,2,false,"SGG",true)
	far_camp = _create_squad(far_pos,3,false,"HGGG",true)
	for camp in [near_camp,far_camp]:
		for u in camp.members:
			u.hp *= 2.2
			u.max_hp = u.hp
			u.dmg *= 0.50
			if u.kind == "healer": u.spell_power = 160.0
	objective = near_camp


func _drops_chest(_group: Dictionary) -> bool:
	return false


func _event(kind: String, detail: int = 0) -> void:
	events.append({"at":clock,"kind":kind,"value":detail})


func next_heavy() -> bool:
	return (wave+1)%3 == 0


func request_wave() -> bool:
	# Players may trade a quiet window (healing, cooldowns, shopping) for
	# an earlier challenge. Never skip a wave, a deadline or a cost.
	if phase!="fight" or not _waves.is_empty() or not boss.is_empty(): return false
	next_wave_at = clock
	_send_wave()
	return true


func threat_eta() -> float:
	var eta := next_wave_at-clock+(MARCH-(BOMBARD if next_heavy() else 60.0))/MARCH_SPEED
	for u in enemies:
		if u.get("siege",false):
			var delay := maxf(0.0,u.march_at-clock)
			eta = minf(eta,delay+(u.pos.distance_to(fire_pos)-u.range)/u.speed)
	return maxf(0.0,eta)


func _send_wave() -> void:
	var heavy := next_heavy()
	wave += 1
	next_wave_at += INTERVAL
	_warned = false
	var roles := "GGG" if wave%3==1 else "GGGG"
	if heavy:
		roles = "GGGS" if _reinforcements_cut else "GGGSS"
		_reinforcements_cut = false
	# As the siege builds, a spaced rear pair keeps fighting after the
	# vanguard. A close formation can intercept them further up the road.
	if wave>=3: roles += "GG"
	var group := _create_squad(fire_pos+Vector2.RIGHT*MARCH,1,false,roles,true)
	group.siege = true
	group.wave = wave
	group.heavy = heavy
	_waves.append(group)
	for i in group.members.size():
		var u: Dictionary = group.members[i]
		var ranged: bool = u.kind == "sniper"
		var lane: int = (i%2*2-1)*34
		var offset: float = 355.0 if ranged else 235.0*i
		if wave>=3 and i>=roles.length()-2:
			offset = 1180.0 + (i+2-roles.length())*215.0
		# The whole column stages west of the red flag. Longitudinal
		# spacing beyond the road entrance becomes a departure delay.
		var spacing: float = floori(i/2.0)*75.0
		u.pos = group.home + Vector2(spacing,lane)
		u.march_at = clock + (offset-spacing)/MARCH_SPEED
		u.home = u.pos
		u.dir = Vector2.LEFT
		u.siege = true
		u.heavy = heavy
		u.artillery = ranged
		u.special = ""
		u.name = "远程攻城手" if ranged else ("重甲先锋" if heavy and i==0 else "攻城步兵")
		u.speed = MARCH_SPEED
		u.range = BOMBARD if ranged else 60.0
		u.max_hp = (290.0 if ranged else (355.0 if i==0 else 195.0)) + minf(wave,12)*9.0
		u.hp = u.max_hp
		u.dmg = (31.0 if ranged else 17.0) + maxf(0,wave-9)*3.0
		u.period = 2.6 if ranged else 1.95
		u.ward = 0.0
		if heavy and i==0: u.ward_ready = true
	_engage(group)
	_event("wave",wave)
	notice.emit("第 %d 波 · %s" % [wave,"重袭！优先截杀远程攻城手" if heavy else "步兵正沿林道进军"])
	if wave == NORMAL_BOSS_WAVE and boss.is_empty(): _spawn_lord()


func can_summon() -> bool:
	return phase=="fight" and boss.is_empty() and near_cleared and far_cleared and wave>=EARLY_BOSS_WAVE


func summon_boss() -> bool:
	if not can_summon(): return false
	_spawn_lord()
	return true


func _spawn_lord() -> void:
	objective = _create_squad(boss_pos,4,true,"B",true)
	boss = objective.members[0]
	boss.pos = boss_pos
	boss.home = boss_pos
	boss.max_hp = 3650.0
	boss.hp = boss.max_hp
	boss.dmg = 43.0
	boss.spell_power = 125.0
	boss.ward = 0.0
	boss.ward_at = INF
	_event("summon",wave)
	notice.emit("裂地领主已现身 · G 查看赤旗，出击时留意据点")


func is_boss_unit(u: Dictionary) -> bool:
	return not boss.is_empty() and u.get("id",-1)==boss.id


func _inside_flag(h: Dictionary) -> bool:
	return h.hp>0 and h.pos.distance_squared_to(boss_pos)<=BOSS_RADIUS*BOSS_RADIUS


func _guard_flag() -> void:
	if boss.is_empty() or boss_dead: return
	var group: Dictionary = _by_squad[boss.squad_id]
	if group.state == "return":
		boss.item_invulnerable = true
		return
	if group.state == "idle": boss.item_invulnerable = false
	if party.any(_inside_flag):
		if not group.active:
			_engage(group)
			boss.ward_at = clock + 3.0
			_event("challenge")
		return
	if not group.active: return
	_cancel(boss)
	boss.erase("victim")
	boss.erase("trail")
	boss.rushing = false
	boss.ring = false
	boss.ward = 0.0
	boss.ward_at = INF
	boss.cyclone_left = 0.0
	boss.item_invulnerable = true
	boss.stun = 0.0
	boss.recovery = 0.0
	boss.next_cast = clock+1.0
	group.active = false
	group.state = "return"
	_event("retreat")
	notice.emit("全员离开赤旗 · 领主归位恢复，攻势仍在继续")


func _sense() -> void:
	# Only camp patrols use the ordinary chase distance. Invasion troops
	# march without a hero in sight, and the lord is bound to the flag.
	for group in [near_camp,far_camp]:
		if group.members.is_empty(): continue
		var closest := INF
		for h in party:
			if h.hp<=0: continue
			closest = minf(closest,group.home.distance_to(h.pos))
			if group.active or closest>ALERT_RANGE+110.0: continue
			for u in group.members:
				if u.pos.distance_to(h.pos)<ALERT_RANGE and not is_blocked(u.pos,h.pos):
					_engage(group)
					break
		if group.active and closest>LEASH:
			group.active = false
			group.state = "return"
			for u in group.members:
				_cancel(u)
				u.erase("victim")
				u.erase("trail")


func _victim(u: Dictionary) -> Dictionary:
	if not is_boss_unit(u): return super(u)
	var best := {}
	var gap := INF
	for h in party:
		if not _inside_flag(h): continue
		if u.get("victim",-1)==h.id: return h
		var distance: float = u.pos.distance_squared_to(h.pos)
		if distance<gap:
			gap = distance
			best = h
	return best


func _mob_step(u: Dictionary, dt: float) -> void:
	if boss_dead: return
	u.ward = maxf(0.0,u.get("ward",0.0)-dt)
	if u.get("siege",false):
		_march(u,dt)
		return
	if is_boss_unit(u) and clock>=u.ward_at:
		u.ward = 8.0
		u.ward_at = clock+22.0
		notice.emit("领主护甲 · 散失可驱散，或改用法术")
	super(u,dt)
	if is_boss_unit(u) and u.cast=="rush":
		u.aim = boss_pos + (u.aim-boss_pos).limit_length(BOSS_RADIUS)


func _march(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.recovery>0: return
	var distance: float = u.pos.distance_to(fire_pos)
	var target: Dictionary = members[BASE_ID]
	# Only interceptors in the road can pull a marching soldier away.
	# Siege archers shoot over a blocking vanguard unless engaged up close.
	var reach := 135.0 if u.artillery else 112.0
	for h in party:
		if h.hp<=0 or absf(h.pos.y-fire_pos.y)>175.0: continue
		if _inside_flag(h): continue
		var gap: float = h.pos.distance_to(u.pos)
		if gap>reach or h.pos.x>u.pos.x+80.0: continue
		reach = gap
		target = h
	if clock<u.march_at and target.id==BASE_ID: return
	if u.get("ward_ready",false) and (distance<300 or target.id!=BASE_ID):
		u.ward_ready = false
		u.ward = 9.0
	if target.id!=BASE_ID and target.pos.distance_to(u.pos)<=u.range:
		_attack(u,target,dt)
	elif target.id==BASE_ID and distance<=u.range:
		_attack(u,target,dt)
	else:
		u.windup = -1.0
		_walk(u,target.pos,u.speed,dt)


func _apply_damage(u: Dictionary, amount: float, damage_type: String) -> float:
	if is_boss_unit(u) and (boss_dead or not party.any(_inside_flag)
			or _by_squad[u.squad_id].state=="return"):
		return 0.0
	if u.get("ward",0.0)>0 and damage_type=="physical": amount *= 0.32
	return super(u,amount,damage_type)


func stun_enemy(u: Dictionary, seconds: float) -> void:
	if u.get("item_invulnerable",false): return
	if is_boss_unit(u) and not party.any(_inside_flag): return
	super(u,seconds)


func _defeated(u: Dictionary, group: Dictionary) -> void:
	super(u,group)
	if is_boss_unit(u):
		boss_dead = true
		boss_kills += 1
		for h in party:
			if command_queue!=null: command_queue.clear(h.party_index)
			h.guarding = false
			_idle(h)
		_event("lord")


func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	return not boss_dead and super(h,action,point,victim)


func _member_step(h: Dictionary, dt: float) -> void:
	if not boss_dead: super(h,dt)


func wound(victim: Dictionary, amount: float, label: String, spell: bool) -> void:
	if victim.id!=BASE_ID:
		super(victim,amount,label,spell)
		return
	combat_core.damage(members[BASE_ID], amount)
	if clock-_last_damage_at>5.0:
		notice.emit("据点遭到攻击！按 B 回看据点")
		_event("breach",roundi(base_hp))
	_last_damage_at = clock
	cue.emit("hurt",fire_pos,fire_pos,amount)


func fire_safe() -> bool:
	for u in enemies:
		if u.hp>0 and u.pos.distance_to(fire_pos)<=maxf(FIRE_RADIUS+80,u.range+40): return false
	for bolt in bolts:
		if bolt.friendly: continue
		var target: Dictionary = members.get(bolt.target_id,{})
		if not target.is_empty() and target.pos.distance_to(fire_pos)<=FIRE_RADIUS: return false
	return true


func revive_member(h: Dictionary) -> void:
	if command_queue!=null: command_queue.clear(h.party_index)
	h.merge(_actor(h.id,"hero",SPAWN+_offset(h.party_index)),true)
	_idle(h)
	h.dir = Vector2.RIGHT
	h.hp = h.max_hp
	h.mp = h.max_mp
	h.dead = false
	h.guarding = false
	h.hold = false
	h.potions = 2
	h.potion_left = 0.0
	h.cd.fill(0.0)
	h.erase("attack_id")
	h.erase("bypass")
	exploration.update(self)


func _check_party() -> void:
	for h in party:
		if h.hp<=0 and not h.dead:
			h.deaths += 1
			h.guarding = false
			_event("death",h.party_index)
		var home: bool = h.hp>0 and h.pos.distance_to(fire_pos)<=FIRE_RADIUS
		if home and not h.at_fire and clock-_last_return>1.0:
			_last_return = clock
			_event("return",h.party_index)
		h.at_fire = home
	super()
	if phase=="lost": loss_reason = "小队全员阵亡"
	if base_hp<=0:
		phase = "lost"
		loss_reason = "据点陷落"


func _tick(dt: float) -> void:
	if not boss_dead:
		if clock+dt+EPS>=next_wave_at: _send_wave()
		elif not _warned and next_heavy() and next_wave_at-clock<=12.0:
			_warned = true
			notice.emit("重袭将至 · 东侧远程兵会在守备圈外开火")
		_guard_flag()
		economy.tick(self,dt)
	super(dt)
	if not boss.is_empty() and not boss_dead:
		boss.pos = boss_pos + (boss.pos-boss_pos).limit_length(BOSS_RADIUS)


func _resolve_encounter() -> void:
	if phase!="fight": return
	in_combat = not _active.is_empty() or not bolts.is_empty() or not effects.is_empty()
	if not near_cleared and near_camp.members.is_empty():
		near_cleared = true
		economy.gold += CAMP_REWARD
		_event("near")
		notice.emit("近营已清 · +2000 金，按 E 分配锁子甲")
	if not far_cleared and far_camp.members.is_empty():
		far_cleared = true
		_reinforcements_cut = true
		economy.gold += CAMP_REWARD
		_event("far")
		notice.emit("远营已清 · +2000 金，下次重袭减少一名攻城手")
	for i in range(_waves.size()-1,-1,-1):
		var group := _waves[i]
		if not group.members.is_empty(): continue
		if group.heavy and group.wave<=6:
			economy.gold += DEFENSE_REWARD
			notice.emit("重袭已平息 · +400 金")
		_event("defended",group.wave)
		_waves.remove_at(i)
	if boss_dead and bolts.is_empty() and effects.is_empty():
		phase = "won"
