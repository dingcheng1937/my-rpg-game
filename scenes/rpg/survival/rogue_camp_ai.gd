extends RefCounted
## Neutral and guard abilities use the same locked area for warnings and hits.
## Values follow DOTA 1 (6.83d) neutral and hero spells.
const Core = preload("res://combat/core.gd")
const LABELS := {"heal":"治疗","clap":"雷霆一击","stomp":"战争践踏","shockwave":"冲击波",
	"fireball":"火球","burrow":"掘地穿刺","freezing":"极寒领域","ambush":"幻影突袭","ravage":"毁灭"}
# Radii and line half-widths in field pixels, before the isometric render.
const RADII := {"heal":36,"clap":84,"stomp":76,"shockwave":36,"fireball":88,
	"burrow":38,"freezing":178,"ambush":52,"ravage":156}
const LINES := ["shockwave","burrow"]


static func _aura(u: Dictionary, group: Dictionary, dt := 0.0) -> void:
	var armor := 0.0
	var speed := 1.0
	var regen := float(u.get("camp_hp_regen",0.0))
	var hp_mult := 1.0
	for ally in group.members:
		if ally.hp<=0 or ally.pos.distance_to(u.pos)>265.0: continue
		match ally.get("camp_aura",""):
			"speed": speed = maxf(speed,1.12)
			"armor": armor = maxf(armor,3.0)
			"dragon_armor": armor = maxf(armor,2.0)
			"regen": regen += 4.0
			"granite": hp_mult = maxf(hp_mult,1.15)
	u.armor = u.base_armor+armor
	u.speed = u.base_speed*speed
	var base_max: float = u.get("base_max_hp",u.max_hp)
	var target_max := roundf(base_max*hp_mult)
	if not is_equal_approx(target_max,u.max_hp):
		var ratio: float = clampf(u.hp/maxf(1.0,u.max_hp),0.0,1.0)
		u.max_hp = target_max
		u.hp = clampf(roundf(target_max*ratio),1.0,target_max) if u.hp>0 else 0.0
	if dt>0.0 and regen>0.0 and u.hp>0.0 and u.hp<u.max_hp:
		Core.restore(u,regen*dt)


static func _patient(group: Dictionary, u: Dictionary) -> Dictionary:
	var lowest := 0.88
	var best := {}
	for ally in group.members:
		if ally.hp<=0 or ally.pos.distance_to(u.pos)>175: continue
		var fraction: float = ally.hp/ally.max_hp
		if fraction<lowest:
			best = ally
			lowest = fraction
	return best


static func _prepare(b, u: Dictionary, group: Dictionary, v: Dictionary) -> bool:
	var id: String = u.special
	if id.is_empty() or b.clock<u.next_cast or b.clock<group.spell_at or u.item_silence>0: return false
	var gap: float = u.pos.distance_to(v.pos)
	var center: Vector2 = u.pos
	var radius: float = RADII[id]
	match id:
		"heal":
			v = _patient(group,u)
			if v.is_empty() or b.is_blocked(u.pos,v.pos): return false
			center = v.pos
		"clap","stomp","ravage","freezing":
			if gap>radius: return false
		"shockwave","burrow":
			if gap>226: return false
			center = b._outside(u.pos+u.pos.direction_to(v.pos)*235.0,u.pos)
			if b.is_blocked(u.pos,center): center = v.pos
			if group.boss:
				# Let a Lina telegraph resolve before the next line starts.
				var lead: Dictionary = b.enemy(group.captain_id)
				if not lead.is_empty():
					if lead.cast!="" or b.clock<lead.get("released_at",-3.0)+1.2: return false
					lead.next_cast = maxf(lead.next_cast,b.clock+1.1)
		"fireball":
			if gap>245: return false
			center = v.pos
		"ambush":
			var furthest := 0.0
			for h in b.party:
				var d: float = h.pos.distance_to(u.pos)
				if h.hp<=0 or b._concealed(h) or d>250 or d<=furthest or b.is_blocked(u.pos,h.pos): continue
				v = h
				furthest = d
			if furthest==0: return false
			center = v.pos
		_: return false
	u.cast = LABELS[id]
	u.cast_id = v.id
	u.cast_left = u.camp_windup
	u.cast_time = u.cast_left
	u.windup = -1.0
	u.aim = center
	u.origin = u.pos
	u.area = radius
	u.channeling = false
	u.next_cast = b.clock+u.camp_cd
	group.spell_at = b.clock+u.cast_left+0.68
	b.cue.emit("warn",u.pos,u.aim,u.cast_left)
	for a in b.actors:
		if a.hero.hp>0: a.item_effects.on_threat(a,u)
	return true


static func contains(u: Dictionary, point: Vector2) -> bool:
	if u.special in LINES:
		return Geometry2D.get_closest_point_to_segment(point,u.origin,u.aim).distance_to(point)<=u.area
	return point.distance_to(u.aim)<=u.area


static func _impact(b, u: Dictionary) -> void:
	var id: String = u.special
	if id=="heal":
		var ally: Dictionary = b.enemy(u.cast_id)
		if not ally.is_empty() and not b.is_blocked(u.pos,ally.pos):
			var amount := minf(ally.max_hp-ally.hp,u.spell_power)
			Core.restore(ally,amount)
			b.cue.emit("heal",ally.pos,u.pos,amount)
		return
	if id in ["burrow","ambush"]: u.pos = b._outside(u.aim,u.pos)
	b.cue.emit("earth",u.aim,u.origin,u.area)
	for h in b.command_units():
		if h.hp<=0 or h.get("item_invulnerable",false) or not contains(u,h.pos): continue
		if b.is_blocked(u.origin,h.pos): continue
		var spell := id!="ambush"
		if spell and h.immune>0: continue
		var stun := 0.0
		var damage: float = u.spell_power
		match id:
			"stomp": stun = float(u.get("camp_stun",2.0))
			"burrow": stun = float(u.get("camp_stun",2.17))
			"ravage": stun = float(u.get("camp_stun",2.02))
			"ambush": damage = u.dmg*float(u.get("camp_crit",2.3))
			"clap","freezing":
				h.cold_until = b.clock+(3.0 if id=="clap" else 1.0)
		if stun>0:
			if not h.get("temporary",false): b.actors[h.party_index].stop()
			Core.extend_status(h,"stun",stun)
		b.wound(h,damage,LABELS[id],spell)


static func _advance(b, u: Dictionary, dt: float) -> void:
	if u.item_silence>0 or u.stun>0:
		b._cancel(u)
		return
	u.cast_left -= dt
	if u.special=="freezing" and u.channeling:
		if b.clock+b.EPS>=u.pulse:
			u.pulse += 0.6
			_impact(b,u)
		if u.cast_left<=b.EPS: b._cancel(u)
		return
	if u.cast_left>b.EPS: return
	u.released_at = b.clock
	if u.special=="freezing":
		u.cast_time = 2.4
		u.cast_left = 2.4
		u.channeling = true
		u.pulse = b.clock+0.6
		_impact(b,u)
		return
	_impact(b,u)
	b._cancel(u)


static func step(b, u: Dictionary, dt: float) -> void:
	var group: Dictionary = b._by_squad[u.squad_id]
	_aura(u,group,dt)
	u.moving = false
	if u.get("item_invulnerable",false): return
	if u.cast!="":
		_advance(b,u,dt)
		return
	if u.stun>0 or u.recovery>0: return
	var v: Dictionary = b._victim(u)
	if v.is_empty():
		u.windup = -1.0
		if u.has("trail"): b._walk(u,u.trail,u.speed,dt)
		return
	u.victim = v.id
	u.trail = v.pos
	var gap: float = u.pos.distance_to(v.pos)
	var visible: bool = gap<=b.Exploration.SIGHT and not b._concealed(v) and not b.is_blocked(u.pos,v.pos)
	if visible and _prepare(b,u,group,v): return
	if not visible or gap>u.range:
		u.windup = -1.0
		b._walk(u,v.pos,u.speed,dt)
	elif u.get("item_disarm",0.0)<=0:
		b._attack(u,v,dt)
