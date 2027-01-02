extends RefCounted
## Continuous hunt rules for the two 6.83d encounters. One world instance
## owns the camp and the pursuit; changing the selected hero has no effect.
const Source = preload("res://scenes/hunt/classic/encounters.gd")
const Open := Source.OPEN
const STOMP := Open.stomp
const SCALE := Source.SCALE
const Core = Source.Core
var camp := {}
var stomps := 0


func populate(group: Dictionary, roll: RandomNumberGenerator) -> void:
	camp = group
	Source.centaurs(camp,roll)


func near_home(b, home: Vector2) -> bool:
	for h in b.command_units():
		if h.hp>0 and home.distance_to(h.pos)<=Open.khan.acquire*SCALE: return true
	return false


func _can_spot(b, u: Dictionary, h: Dictionary) -> bool:
	return h.hp>0 and not b._concealed(h) and not b.is_blocked(u.pos,h.pos)


func patrol(b, dt: float) -> void:
	if camp.is_empty(): return
	var beyond := false
	for u: Dictionary in camp.members:
		u.stomp_cd = maxf(0.0,u.stomp_cd-dt)
		if u.hp<=0: continue
		if u.pos.distance_to(u.home)>Open.guard_distance*SCALE: beyond = true
		if camp.state!="idle": continue
		for h in b.command_units():
			if u.pos.distance_to(h.pos)<=Open[u.kind].acquire*SCALE and _can_spot(b,u,h):
				b._engage(camp)
				break
	if not camp.active: return
	camp.outside = camp.outside+dt if beyond else 0.0
	if camp.outside+b.EPS<Open.return_time and not b._victim(camp.members[0]).is_empty(): return
	camp.active = false
	camp.state = "return"
	camp.outside = 0.0
	for u: Dictionary in camp.members:
		b._cancel(u)
		u.stomp_left = -1.0
		u.erase("victim")


func neutral_step(b, u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.get("item_invulnerable",false): return
	var can_cast: bool = u.get("item_silence",0.0)<=0 and b.clock+b.EPS>=u.next_cast and u.mp>=STOMP.cost
	if u.stomp_left>=0:
		if not can_cast:
			b._cancel(u)
			u.stomp_left = -1.0
			return
		u.stomp_left -= dt
		u.cast_left = u.stomp_left
		if u.stomp_left>b.EPS: return
		b._cancel(u)
		u.stomp_left = -1.0
		u.stomp_cd = STOMP.cooldown
		Core.spend(u,STOMP.cost)
		stomps += 1
		b.cue.emit("earth",u.pos,u.pos,STOMP.radius*SCALE)
		for h in b.command_units():
			if h.hp<=0 or h.immune>0 or h.get("item_cyclone",false) or h.pos.distance_to(u.pos)>STOMP.radius*SCALE: continue
			if h.get("temporary",false):
				Core.extend_status(h,"stun",STOMP.unit_stun)
			else:
				b.actors[h.party_index].stop()
				Core.extend_status(h,"stun",STOMP.hero_stun)
			b.wound(h,STOMP.damage,"战争践踏",true)
		return
	if u.kind=="khan" and can_cast and u.stomp_cd<=0:
		for h in b.command_units():
			if h.immune>0 or u.pos.distance_to(h.pos)>STOMP.radius*SCALE or not _can_spot(b,u,h): continue
			u.windup = -1.0
			u.cast = "战争践踏"
			u.cast_time = STOMP.windup
			u.cast_left = STOMP.windup
			u.stomp_left = STOMP.windup
			b.cue.emit("warn",u.pos,u.pos,STOMP.windup)
			for a in b.actors:
				if a.hero.hp>0: a.item_effects.on_threat(a,u)
			return
	var target: Dictionary = b._victim(u)
	if target.is_empty(): return
	u.victim = target.id
	if u.pos.distance_to(target.pos)>u.range+26.0 or b.is_blocked(u.pos,target.pos):
		u.windup = -1.0
		b._walk(u,target.pos,u.speed,dt)
	elif not u.get("item_disarm",false):
		b._attack(u,target,dt)


func pursue(b, u: Dictionary, dt: float) -> void:
	# Lock an ongoing spell to the original member, including its own magic
	# immunity, Linken's and threat responses. A dead target cannot redirect it.
	var victim: Dictionary = b.members.get(u.get("victim",-1),{})
	if u.cast=="" or victim.is_empty():
		var distance := INF
		var nearest := {}
		for h in b.party:
			if h.hp<=0: continue
			var d: float = h.pos.distance_to(u.pos)
			if d>b.Exploration.SIGHT or not _can_spot(b,u,h): d += b.world_extent.length()
			if d<distance:
				nearest = h
				distance = d
		victim = nearest
	if victim.is_empty(): return
	u.victim = victim.id
	var actor = b.actors[victim.party_index]
	var fired: int = u.fired
	Source.pursue(actor,u,victim.pos,dt)
	if u.fired!=fired:
		for other in b.actors:
			if other!=actor and other.hero.hp>0: other.item_effects.on_threat(other,u)
