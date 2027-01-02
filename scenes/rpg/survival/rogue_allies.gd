extends RefCounted
## Buffs belong to a body, independent of the selected unit and its key slots.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const Core = preload("res://combat/core.gd")
const SCALE := R.SCALE


static func buff(b, u: Dictionary, id: int, n: int, time: float) -> void:
	if not u.has("boons"): u.boons = {}
	u.boons[id] = {"until":b.clock+time,"n":n,"next":b.clock+1.0}


static func active(u: Dictionary, id: int, now: float) -> bool:
	return u.has("boons") and u.boons.has(id) and u.boons[id].until>now


static func heal(b, u: Dictionary, amount: float) -> void:
	if u.hp<=0: return
	var actual := minf(u.max_hp-u.hp,amount)
	if actual<=0: return
	Core.restore(u,actual)
	b.cue.emit("heal",u.pos,u.pos,actual)


static func summon(a, id: int, n: int, point: Vector2, scepter: bool) -> void:
	var b = a.team()
	var kind: String = {R.WOLVES:"wolf",R.WARD:"ward",R.OFFERING:"infernal"}[id]
	for s in b.item_effects.summons:
		if s.owner_index==a.hero.party_index and s.kind==kind: s.hp = 0
	b._expire_companions()
	if id==R.WARD:
		var s: Dictionary = b.add_companion(a,kind,0,25)
		s.pos = b._outside(point,a.hero.pos)
		s.hp = 1.0
		s.max_hp = 1.0
		s.range = 0.0
		s.rank = n
		s.pulse = b.clock+1.0
		return
	for i in (1 if id==R.OFFERING and not scepter else 2):
		var wolf := id==R.WOLVES
		var power: float = [19.5,28.5,37,46][n-1] if wolf else 50+25*n
		var life: float = 160+40*n if wolf else 600+300*n
		if not wolf and scepter:
			life = roundf(life*0.75)
			power = [56,75,94][n-1]
		var s: Dictionary = b.add_companion(a,kind,power,55 if wolf else 60)
		s.rank = n
		s.hp = life
		s.max_hp = life
		s.period = 1.30-0.05*n if wolf else 1.2
		s.speed = (380+20*n if wolf else 300+20*n)*SCALE
		s.pulse = b.clock+1.0
		s.range = (95.0 if wolf else 225.0)*SCALE
		if not wolf:
			var shift := Vector2((i*2-1)*31,0) if scepter else Vector2.ZERO
			s.pos = b._outside(point+shift,a.hero.pos)
		s.goal = s.pos


static func pulse(b) -> void:
	var wards := {}
	for s in b.item_effects.summons:
		if s.hp<=0 or not s.has("pulse") or b.clock+b.EPS<s.pulse: continue
		s.pulse += 1.0
		if s.kind=="ward":
			var wr: float = R.rows()[R.WARD].radius
			for u in b.command_units():
				if u.hp<=0 or u.pos.distance_to(s.pos)>wr: continue
				wards[u.id] = maxi(wards.get(u.id,0),s.rank)
		elif s.kind=="infernal":
			for u in b.enemies:
				if u.hp>0 and u.pos.distance_to(s.pos)<=325*SCALE:
					s.dealt += b.actors[s.owner_index].deal(u,20+10*s.rank)
		elif s.kind=="wolf" and s.rank==4:
			heal(b,s,15)
	for id in wards:
		var h: Dictionary = b.members[id]
		heal(b,h,h.max_hp*(1+wards[id])*0.01)


static func refresh(b) -> void:
	var sources := []
	var brilliance := 0
	for h in b.party:
		if h.hp<=0: continue
		brilliance = maxi(brilliance,h.build.skill_rank(R.BRILLIANCE))
		if h.build.skill_rank(R.INNER_BEAST)>0: sources.append(h)
	for u in b.command_units():
		if u.hp<=0: continue
		var beast := 0
		var aura: float = R.rows()[R.INNER_BEAST].radius
		for h in sources:
			if h.pos.distance_to(u.pos)<=aura: beast = maxi(beast,h.build.skill_rank(R.INNER_BEAST))
		var ias := 0 if beast==0 else 5+10*beast
		var armor := 0
		var speed := 0.0
		if u.get("cold_until",0.0)>b.clock:
			ias -= 25
			speed -= 0.25
		if u.has("boons"):
			for id in u.boons.keys():
				var effect: Dictionary = u.boons[id]
				if id==R.ANGEL and b.clock+b.EPS>=effect.next:
					effect.next += 1.0
					heal(b,u,25)
				if b.clock+b.EPS>=effect.until:
					u.boons.erase(id)
					continue
				match id:
					R.ANGEL: armor += 1000
					R.CALL: armor += 40
					R.CULL:
						ias += 40
						speed += 0.4
					R.TRANCE: ias += effect.n*60
					R.BLOODLUST:
						ias += 10+10*effect.n
						speed += 0.08+0.02*effect.n
		if u.get("temporary",false):
			u.squad_ias = ias
			u.squad_speed = speed
			u.squad_armor = armor
			continue
		var own: int = u.build.skill_rank(R.BRILLIANCE)
		var regen := 0.0 if brilliance==0 else 0.5+0.5*brilliance
		if own>0: regen = maxf(regen,1.0+own)
		var fervor: int = u.build.skill_rank(R.FERVOR)
		if fervor>0:
			ias += (10+6*fervor)*u.get("fervor",0)
		elif u.has("fervor"):
			u.erase("fervor")
			u.erase("last_hit")
		var bonuses := {"ias":ias,"armor":armor,"regen":regen,"speed_pct":speed}
		if bonuses!=u.build.squad_bonuses:
			u.build.squad_bonuses = bonuses
			u.build._rebuild()
			b.actors[u.party_index].sync_stats()
