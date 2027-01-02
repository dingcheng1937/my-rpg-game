extends RefCounted
## One clock and one effect list per run. No stored battle or Member references.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const Allies = preload("res://scenes/rpg/survival/rogue_allies.gd")
const SCALE := R.SCALE
var bonds: Array[Dictionary] = []
var events: Array[Dictionary] = []


static func immune(u: Dictionary) -> bool:
	return u.get("magic_immune",false) or u.get("immune",0.0)>0


static func _around(a, point: Vector2, radius: float, pierce := false) -> Array:
	var units := []
	for u in a.enemies:
		if u.hp<=0 or u.get("item_invulnerable",false) or (not pierce and immune(u)): continue
		if u.pos.distance_squared_to(point)<=radius*radius: units.append(u)
	return units


static func _closest(a, point: Vector2, radius: float, skip: Array) -> Dictionary:
	var best := {}
	for u in _around(a,point,radius):
		if u.id in skip: continue
		var d: float = point.distance_to(u.pos)
		if d>radius: continue
		radius = d
		best = u
	return best


static func _interrupt(a, u: Dictionary) -> void:
	if u.cast=="": return
	a._cancel(u)
	if u.has("stomp_left"): u.stomp_left = -1.0
	u.erase("channel_until")


static func _hit(a, u: Dictionary, amount: float, stun := 0.0) -> void:
	if u.is_empty() or u.hp<=0 or immune(u) or u.get("item_invulnerable",false): return
	if stun>0: a.stun_enemy(u,stun)
	a._hit(u,amount,true)


func _event(a, id: int, n: int, pos: Vector2, target: int, delay: float) -> Dictionary:
	var e := {"id":id,"n":n,"pos":pos,"target":target,"owner":a.hero.party_index,
		"start":a.clock,"at":a.clock+delay,"from":a.hero.pos,"left":1}
	events.append(e)
	return e


func release(a, id: int, victim: Dictionary) -> void:
	var b = a.team()
	var h: Dictionary = a.hero
	var n: int = h.build.skill_rank(id)
	var row: Dictionary = h.build.skill_rows[id]
	var power: float = row.power[n-1]
	var pos: Vector2 = h.aim
	var staff: bool = h.build.stats.scepter
	if row.target in ["ally","unit"]:
		var locked: int = h.get("recipient",-1)
		victim = b.members.get(locked,{}) if locked<=0 else b.enemy(locked)
		if victim.is_empty(): return
	match id:
		R.CALL:
			Allies.buff(b,h,id,n,power)
			for u in _around(a,h.pos,row.radius,true):
				a._engage(a._by_squad[u.squad_id])
				_interrupt(a,u)
				u.taunt = h.id
				u.taunt_until = b.clock+power
				u.victim = h.id
			a.cue.emit("call",h.pos,h.pos,row.radius)
		R.BLINK:
			var start: Vector2 = h.pos
			h.pos = b._outside(pos,h.pos)
			a.destination = h.pos
			a.cue.emit("blink",h.pos,start,0.0)
		R.SHRAPNEL:
			if h.get("ammo",3)==3: h.reload_at = a.clock+40.0
			h.ammo = h.get("ammo",3)-1
			var e := _event(a,id,n,pos,-1,1.2)
			e.left = 10
			e.until = e.at+10
		R.BONDS:
			var ids: Array = [victim.id]
			while ids.size()<int(power):
				var next := _closest(a,victim.pos,row.radius,ids)
				if next.is_empty(): break
				ids.append(next.id)
			bonds.append({"ids":ids,"until":a.clock+25.0,"owner":h.party_index})
			for uid in ids:
				var u: Dictionary = b.enemy(uid)
				a._engage(a._by_squad[u.squad_id])
				a.cue.emit("chain",victim.pos,u.pos,0.0)
		R.ARC,R.CASK,R.STORM,R.ASSASSINATE:
			var delay: float = h.pos.distance_to(pos)/(1000*SCALE)
			if id==R.ARC: delay = 0.0
			if id==R.ASSASSINATE: delay /= 2.5
			var e := _event(a,id,n,pos,victim.id,delay)
			if id==R.ARC:
				e.left = [5,7,9,15][n-1]
				e.visited = []
			if id==R.CASK: e.left += 2*n
		R.SEAL:
			_interrupt(a,victim)
			victim.sealed_until = b.clock+2+n
			victim.seal_amp = power*0.01
			a.cue.emit("seal",victim.pos,h.pos,0.0)
		R.VACUUM,R.POLARITY:
			var center: Vector2 = pos if id==R.VACUUM else h.pos+h.dir*40
			for u in _around(a,pos,row.radius,id==R.POLARITY):
				# Keep a little of the incoming angle. Exact coincidence sends
				# the separator along +X, ejecting a victim from the next AoE.
				var end := center.move_toward(u.pos,14.0)
				if id==R.POLARITY:
					u.pos = b._outside(end,u.pos)
					a.stun_enemy(u,power)
					_hit(a,u,75*n-25)
				else:
					a.stun_enemy(u,0.5)
					var e := _event(a,id,n,end,u.id,0.5)
					e.from = u.pos
			a.cue.emit("vacuum" if id==R.VACUUM else "polarity",center,h.pos,row.radius)
		R.GUSH:
			victim.gush_until = b.clock+4.0
			victim.gush_armor = 1+n
			_hit(a,victim,power)
			a.cue.emit("gush",victim.pos,h.pos,0.0)
		R.WORD,R.SHELL:
			# Reapplying the same effect refreshes its duration.
			for old in events:
				if old.id==id and old.target==victim.id: old.left = 0
			var e := _event(a,id,n,pos,victim.id,1.0 if id==R.WORD else 0.1)
			e.left = 11 if id==R.WORD else 200
			if victim.id>0: a._engage(a._by_squad[victim.squad_id])
		R.GRAVE,R.BLOODLUST:
			Allies.buff(b,victim,id,n,5.0 if id==R.GRAVE else 30.0)
			a.cue.emit("bloodlust" if id==R.BLOODLUST else "block",victim.pos,h.pos,0.0)
		R.WARD,R.WOLVES:
			Allies.summon(a,id,n,pos,staff)
			if id==R.WOLVES: a.cue.emit("wolves",h.pos,h.pos,0.0)
		R.CULL:
			var threshold: float = [300,425,550][n-1] if staff else power
			if victim.hp<=threshold:
				a.deal(victim,victim.hp,"pure")
				a.cue.emit("cull_kill",victim.pos,h.pos,0.0)
				if victim.hp<=0:
					h.cd[h.cast_slot] = 0
					for ally in b.command_units():
						if ally.hp>0 and ally.pos.distance_to(h.pos)<=row.radius:
							Allies.buff(b,ally,id,n,10.0 if staff else 6.0)
			else:
				_hit(a,victim,[150,250,300][n-1])
				a.cue.emit("cull_hit",victim.pos,h.pos,0.0)
		R.OFFERING:
			var e := _event(a,id,n,pos,-1,0.5)
			e.staff = staff
		R.ANGEL,R.TRANCE:
			for ally in b.command_units():
				if ally.hp<=0 or (id==R.ANGEL and not staff and ally.pos.distance_to(h.pos)>row.radius): continue
				Allies.buff(b,ally,id,n,7.0 if id==R.TRANCE else power+2*int(staff))
				a.cue.emit("trance" if id==R.TRANCE else "angel",ally.pos,h.pos,0.0)
	Allies.refresh(b)
	var field: int = h.build.skill_rank(R.STATIC_FIELD)
	if field>0:
		var sparked := false
		var field_radius: float = R.rows()[R.STATIC_FIELD].radius
		for u in _around(a,h.pos,field_radius):
			if b._by_squad[u.squad_id].active:
				_hit(a,u,u.hp*(3+2*field)*0.01)
				a.cue.emit("static_spark",u.pos,h.pos,0.0)
				sparked = true
		if sparked: a.cue.emit("static_field",h.pos,h.pos,field_radius)


func transfer(a, u: Dictionary, amount: float) -> void:
	if amount<=10.0 or amount>=6000.0: return
	for link in bonds:
		if a.clock>=link.until or u.id not in link.ids: continue
		var caster = a.team().actors[link.owner]
		for id in link.ids:
			if id==u.id: continue
			var other: Dictionary = a.enemy(id)
			if other.is_empty() or other.hp<=0: continue
			caster._apply_damage(other,amount*0.25,"bond")
			a.cue.emit("bond_pulse",other.pos,u.pos,amount*0.25)


func counter(a) -> void:
	var h: Dictionary = a.hero
	var n: int = h.build.skill_rank(R.HELIX)
	if n==0 or a.clock<h.get("helix_at",0.0): return
	h.helix_attempt = h.get("helix_attempt",0)+1
	if a._rng.randf()>=0.0557*h.helix_attempt: return
	h.helix_attempt = 0
	h.helix_at = a.clock+0.5-0.05*n
	var radius: float = R.rows()[R.HELIX].radius
	for u in _around(a,h.pos,radius,true):
		a.deal(u,65+35*n,"physical")
	a.cue.emit("helix",h.pos,h.pos,radius)


func attack(a, u: Dictionary, headshot: int) -> void:
	var h: Dictionary = a.hero
	if h.build.skill_rank(R.FERVOR)>0:
		h.fervor = mini(4,h.fervor+1) if h.get("last_hit",-1)==u.id else 1
		h.last_hit = u.id
	if u.hp>0 and headshot>0 and a._rng.randf()<0.4:
		u.dazed_until = a.clock+0.5
		a.deal(u,25*headshot-10,"physical")
		a.cue.emit("headshot",u.pos,h.pos,0.0)


func _resolve(a, e: Dictionary, target: Dictionary) -> void:
	var b = a.team()
	var n: int = e.n
	var row: Dictionary = R.rows()[e.id]
	var power: float = row.power[n-1]
	e.left -= 1
	match e.id:
		R.SHRAPNEL:
			for u in _around(a,e.pos,row.radius):
				if u.get("shrapnel_at",0.0)>a.clock+b.EPS: continue
				var rank := n
				for other in events:
					if other.id!=R.SHRAPNEL or other.start+1.2>a.clock+b.EPS or other.until<=a.clock: continue
					if other.pos.distance_to(u.pos)<=row.radius: rank = maxi(rank,other.n)
				u.shrapnel_at = a.clock+1.0
				u.shrapnel_slow = 0.1+0.05*rank
				_hit(a,u,12*rank)
			e.at += 1.0
		R.OFFERING:
			for u in _around(a,e.pos,row.radius,true): a.stun_enemy(u,1.0)
			if a.hero.hp>0: Allies.summon(a,e.id,n,e.pos,e.staff)
			a.cue.emit("earth",e.pos,e.pos,row.radius)
		R.ARC,R.CASK:
			if e.id==R.ARC:
				e.visited.append(target.id)
				_hit(a,target,power)
				a.cue.emit("arc_bolt",target.pos,e.from,0.0)
			else:
				var hero: bool = target.has("hero_id") or target.get("camp_hero",false)
				_hit(a,target,50 if hero else 50+25*n,1.0 if hero else 5.0)
				a.cue.emit("cask_hit",target.pos,e.from,0.0)
			if e.left<=0: return
			var next := _closest(a,target.pos,row.radius,e.get("visited",[target.id]))
			if next.is_empty():
				e.left = 0
				return
			e.target = next.id
			e.from = target.pos
			e.pos = next.pos
			e.start = a.clock
			e.at = a.clock+(0.25 if e.id==R.ARC else 0.1+e.from.distance_to(e.pos)/(1000*SCALE))
		R.STORM:
			for u in _around(a,target.pos,row.radius): _hit(a,u,power,2)
			a.cue.emit("storm_hit",target.pos,e.from,row.radius)
		R.ASSASSINATE:
			_hit(a,target,power,0.01)
		R.VACUUM:
			_hit(a,target,power)
		R.WORD:
			if target.id<=0: Allies.heal(b,target,power)
			else: _hit(a,target,power)
			e.at += 1.0
		R.SHELL:
			for u in _around(a,target.pos,row.radius): _hit(a,u,power*0.1)
			e.at += 0.1


func incoming(b, group: Dictionary) -> bool:
	# Camps retire before this tick's impacts. Track released projectiles
	# by victim, and delayed ground hits by the same footprint as _resolve.
	for e in events:
		if e.left<=0: continue
		if e.target>0 and b.enemy(e.target).get("squad_id",-1)==group.id: return true
		if e.id not in [R.SHRAPNEL,R.OFFERING]: continue
		var radius: float = R.rows()[e.id].radius
		for u in group.members:
			if u.hp>0 and u.pos.distance_squared_to(e.pos)<=radius*radius: return true
	return false


func pending_damage() -> bool:
	for e in events:
		if e.target>0 or e.id==R.OFFERING: return true
	return false


func tick(b) -> void:
	for h in b.party:
		if h.get("ammo",3)<3 and b.clock+b.EPS>=h.reload_at:
			h.ammo += 1
			h.reload_at += 40.0
	for i in range(bonds.size()-1,-1,-1):
		var link := bonds[i]
		if b.clock>=link.until or link.ids.all(func(id): return b.enemy(id).is_empty()):
			bonds.remove_at(i)
	Allies.pulse(b)
	Allies.refresh(b)
	for i in range(events.size()-1,-1,-1):
		var e := events[i]
		var a = b.actors[e.owner]
		var target: Dictionary = b.members.get(e.target,{}) if e.target<=0 else b.enemy(e.target)
		if e.target!=-1 and target.get("hp",0)<=0: e.left = 0
		if e.left>0:
			if e.id==R.VACUUM:
				var pos: Vector2 = e.from.lerp(e.pos,clampf((b.clock-e.start)*2,0,1))
				target.pos = b._outside(pos,target.pos)
			if e.at<=b.clock+b.EPS: _resolve(a,e,target)
		if e.left<=0 and e.get("until",0.0)<=b.clock+b.EPS: events.remove_at(i)
