extends RefCounted

const Core = preload("res://combat/core.gd")
## Shared by both teams. Released spells keep their original ability, power,
## team and origin even after a rebinding, disappearance or death.
const Build = preload("res://scenes/hunt/loadout.gd")
const S = Build.Skills
const B = Build.Book
const OPEN := Build.Lane.OPENING
const EPS := 0.00001
var flights: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var outgoing := 0
var death_waves := 0


func collect(source: Dictionary, victim: Dictionary) -> void:
	var build: Build = source.build
	var rank := build.skill_rank(B.SOUL)
	if source.hp <= 0 or rank == 0 or build.souls >= S.CHARGE_LIMIT[rank-1]: return
	flights.append({"owner":source,"pos":victim.pos,"time":0.0,
		"count":S.CHARGE_ON_KILL if victim.has("hero_id") else S.CHARGE_ON_CREEP})


func discard(owner: Dictionary) -> void:
	for i in range(flights.size()-1,-1,-1):
		if flights[i].owner.id == owner.id: flights.remove_at(i)


func _souls(b, dt: float) -> void:
	var step: float = OPEN.soul_speed * OPEN.soul_tick * S.SCALE
	for i in range(flights.size()-1,-1,-1):
		var f := flights[i]
		var h: Dictionary = f.owner
		var build: Build = h.build
		var rank := build.skill_rank(B.SOUL)
		if h.hp<=0 or rank==0:
			flights.remove_at(i)
			continue
		f.time += dt
		while f.time + EPS >= OPEN.soul_tick:
			f.time -= OPEN.soul_tick
			f.pos = f.pos.move_toward(h.pos,step)
			if f.pos.distance_to(h.pos)>step+EPS: continue
			build.souls = mini(S.CHARGE_LIMIT[rank-1],build.souls+f.count)
			build._rebuild()
			b.cue.emit("soul",h.pos,h.pos,build.souls)
			flights.remove_at(i)
			break


func _reduce_armor(unit: Dictionary, amount: int, now: float) -> void:
	if amount > 0:
		unit.aura_until = now + (OPEN.aura_hero if unit.has("hero_id") else OPEN.aura_unit)
	elif now < unit.get("aura_until",0.0): return
	if unit.id == 0 or unit.has("party_index"):
		var build: Build = unit.build
		if build.armor_loss != amount:
			build.armor_loss = amount
			build._rebuild()
	else: unit.aura_loss = amount


func statuses(b, dt: float) -> void:
	if b.loadout.group_count <= B.RAZE and flights.is_empty(): return
	_souls(b,dt)
	var h: Dictionary = b.hero
	var rank: int = b.loadout.skill_rank(B.AURA) if h.hp>0 else 0
	var other := 0
	for u: Dictionary in b.enemies:
		if u.hp <= 0: continue
		var within: bool = h.pos.distance_squared_to(u.pos) <= S.AURA_RANGE*S.AURA_RANGE
		if rank > 0 and within: _reduce_armor(u,S.AURA_REDUCTION[rank-1],b.clock)
		elif u.get("aura_loss",0)>0: _reduce_armor(u,0,b.clock)
		if not u.has("hero_id"): continue
		var n: int = u.build.skill_rank(B.AURA)
		if n > 0 and within: other = maxi(other,S.AURA_REDUCTION[n-1])
	_reduce_armor(h,other,b.clock)
	var slowed: bool = h.get("weak_until",0.0)>b.clock
	if slowed != b.loadout.weakened:
		b.loadout.weakened = slowed
		b.loadout._rebuild()


func _targets(b, caster: Dictionary) -> Array:
	if caster.id == b.hero.id: return b.enemies
	return [b.hero]


func _impact(b, h: Dictionary, v: Dictionary, damage: float, label: String, pure := false, stun := 0.0, dying := false) -> void:
	if v.hp<=0 or v.get("item_cyclone",false) or v.get("item_invulnerable",false): return
	if not pure and v.get("immune",0.0)>0.0: return
	if stun > 0:
		if v.id == b.hero.id:
			b.stop()
			Core.extend_status(v, "stun", stun)
		else: b.stun_enemy(v,stun)
	if h.id != b.hero.id:
		b.hostile_hit(h,damage,label,pure)
	elif dying:
		b.death_hit(v,damage)
	else:
		var amount: float = b.deal(v,damage,"pure" if pure else "magic")
		if amount > 0 and h.hp > 0 and b.loadout.stats.spell_leech>0:
			b.spells._heal(b,amount*b.loadout.stats.spell_leech)


func release(b, h: Dictionary, action: int, target: Dictionary) -> void:
	h.released_at = b.clock
	h.released_action = action
	h.fired += 1
	if action not in B.RAZES and action not in [B.WAVE,B.SEAL,B.THUNDER,B.NOVA,B.HAIL,B.METEOR]:
		b.spells.apply_instant(b,h.cast_slot)
		b.spells.after_cast(b,h)
		return
	b.spells.after_cast(b,h)
	var run: Build = h.build
	var row: Dictionary = run.skill_rows[action]
	var rank := run.learned_rank(action)
	var damage: float = row.power[rank-1]*(1.0+run.stats.spell)
	var origin: Vector2 = h.pos
	var aim: Vector2 = h.aim
	var event := {"owner":h,"action":action,"pos":origin,"origin":origin,"born":b.clock,
		"power":damage,"radius":row.radius,"end_radius":row.radius,"seen":{},"name":row.name}
	if action in B.RAZES:
		var p: Vector2 = origin+h.dir*row.reach
		b.cue.emit("raze" if h.id==b.hero.id else "red_raze",p,origin,row.radius)
		for v: Dictionary in _targets(b,h):
			if v.pos.distance_to(p) <= row.radius:
				_impact(b,h,v,damage,row.name)
	elif action == B.WAVE:
		event.kind = "q"
		event.dir = h.dir
		event.dest = origin+h.dir*row.reach
		event.end_radius = S.WAVE_END
		event.duration = S.WAVE_TRAVEL
		event.left = event.duration
		effects.append(event)
	elif action == B.SEAL:
		event.pos = aim
		event.kind = "w"
		event.duration = S.SEAL_DELAY
		event.left = event.duration
		event.stun = S.SEAL_STUN[rank-1]
		effects.append(event)
	elif action == B.THUNDER:
		if target.is_empty() or target.hp <= 0: return
		if target.id == b.hero.id and b.item_effects.blocks_spell(b):
			b.notice.emit("法术抵挡  ·  神灭斩")
			b.cue.emit("block",target.pos,target.pos,0.0)
			return
		if run.stats.scepter:
			b.cue.emit("lightning",target.pos,origin,1.0)
			_impact(b,h,target,damage,row.name,true)
		else:
			event.target = target
			event.kind = "r"
			event.duration = S.STRIKE_DELAY
			event.left = event.duration
			effects.append(event)
	elif action == B.NOVA:
		requiem(b,h,false)
	elif action in [B.HAIL,B.METEOR]:
		event.kind = "w"
		event.pos = aim
		event.duration = 0.5 if action==B.HAIL else 0.6
		event.left = event.duration
		event.count = 3 if action==B.HAIL else (5 if run.stats.scepter else 4)
		effects.append(event)


func requiem(b, h: Dictionary, on_death: bool) -> void:
	var run: Build = h.build
	var rank := run.skill_rank(B.NOVA)
	var count := S.opening_blades(run.souls,on_death)
	if on_death:
		discard(h)
		run.souls -= floori(run.souls * S.CHARGE_DEATH_LOSS)
		run._rebuild()
	if not rank: return
	if on_death: death_waves += count
	else: outgoing += count
	var origin: Vector2 = h.pos
	if not on_death:
		for v: Dictionary in _targets(b,h):
			if v.hp <= 0 or v.get("immune",0.0)>0.0 or v.get("item_invulnerable",false): continue
			if v.pos.distance_to(origin)>S.NOVA_DEBUFF or not b.sees(h,v): continue
			v.weak_until = b.clock+S.NOVA_SLOW_TIME
	b.cue.emit("requiem",origin,origin,0.0 if on_death else S.NOVA_DEBUFF)
	var damage: float = run.skill_rows[B.NOVA].power[rank-1]*(1.0+run.stats.spell)
	var is_rogue: bool = b.get("rogue") == true or (b.has_method("team") and b.team() != null and b.team().get("rogue") == true)
	var inner_u: float = 64.0 if is_rogue else float(S.NOVA_INNER[rank-1])
	for i in count:
		var angle := deg_to_rad(floorf(360.0/count)*(i+1))
		effects.append({"owner":h,"action":B.NOVA,"pos":origin,"origin":origin,"born":b.clock,
			"dest":origin+Vector2.from_angle(angle)*S.NOVA_REACH,"left":S.NOVA_DURATION,
			"duration":S.NOVA_DURATION,"name":"魂之挽歌","power":damage,"death":on_death,
			"radius":inner_u*S.SCALE,"end_radius":S.NOVA_OUTER[rank-1]*S.SCALE,"seen":{}})


func advance(b, dt: float) -> void:
	for i in range(effects.size()-1,-1,-1):
		var e := effects[i]
		if e.born == b.clock: continue
		var h: Dictionary = e.owner
		e.left = maxf(0,e.left-dt)
		if e.action in [B.HAIL,B.METEOR]:
			if e.left>EPS: continue
			var physical: bool = e.action==B.HAIL
			b.cue.emit("crush" if physical else "w",e.pos,e.pos,e.radius)
			for v in b.spells._near(b,e.pos,e.radius):
				b.spells._hit(b,v,e.power,"physical" if physical else "magic")
			e.count -= 1
			if e.count>0: e.left = e.duration
		elif e.action == B.SEAL:
			if e.left>EPS: continue
			b.cue.emit("seal_hit",e.pos,h.pos,e.radius)
			for v: Dictionary in _targets(b,h):
				if v.pos.distance_to(e.pos)<=e.radius: _impact(b,h,v,e.power,e.name,false,e.stun)
		elif e.action == B.THUNDER:
			e.pos = e.target.pos
			if e.left>EPS: continue
			if e.target.hp>0:
				b.cue.emit("lightning",e.target.pos,e.origin,0.0)
				_impact(b,h,e.target,e.power,e.name)
		else:
			var tip: Vector2 = e.origin.lerp(e.dest,1.0-e.left/e.duration)
			for v: Dictionary in _targets(b,h):
				if v.hp<=0 or e.seen.has(v.id): continue
				var closest := Geometry2D.get_closest_point_to_segment(v.pos,e.pos,tip)
				var ratio: float = e.origin.distance_to(closest)/e.origin.distance_to(e.dest)
				var reach: float = lerpf(e.radius,e.end_radius,ratio)
				if closest.distance_squared_to(v.pos) <= reach*reach:
					e.seen[v.id] = true
					_impact(b,h,v,e.power,e.name,false,0.0,e.get("death",false))
			e.pos = tip
		if e.left<=EPS: effects.remove_at(i)
