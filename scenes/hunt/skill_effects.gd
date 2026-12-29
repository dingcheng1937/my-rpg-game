extends RefCounted
## Per-battle state. Nothing here changes a shared definition in the book.
const Book = preload("res://scenes/hunt/skill_book.gd")
const Mage = Book.Mage
const Ranger = Book.Ranger
const Guard = Book.Guard

var _equipped: Array = []
var _cooldown_until := {}
var _shield := 0.0
var _shield_until := 0.0
var _echo_until := 0.0


func refresh(b) -> void:
	b.hero.cd.fill(0.0)
	_cooldown_until.clear()


func changed(b) -> void:
	var h: Dictionary = b.hero
	var slots: Array = b.loadout.slots
	if _equipped == slots: return
	# Store all old timers before filling any new socket, including swaps.
	for i in 4:
		if _equipped.is_empty(): break
		var old: int = _equipped[i]
		if old < 0: continue
		_cooldown_until[old] = b.clock + h.cd[i]
		if old == slots[i]: continue
		if h.cast == b.SPELL_KEYS[i]: b._cancel(h)
		if b.queued_cast.get("slot",-1) == i: b.queued_cast.clear()
	for i in 4:
		h.cd[i] = maxf(0.0, _cooldown_until.get(slots[i],0.0) - b.clock)
	_equipped = slots.duplicate()
	if Book.EMBERS not in slots:
		h.stacks = 0
		h.stack_left = 0.0
		b.loadout.set_embers(0)
	if Book.VOLLEY not in slots: h.plumes = 0
	if Book.ECHO not in slots: _echo_until = 0.0


func status(b) -> String:
	var labels := PackedStringArray()
	if _shield > 0 and _shield_until > b.clock:
		labels.append("岩甲 %d · %.1fs" % [ceili(_shield), _shield_until-b.clock])
	if _echo_until > b.clock: labels.append("回响 %.1fs" % (_echo_until-b.clock))
	return "  ".join(labels)


static func _passive(b, id: int) -> int:
	var rank: int = b.loadout.skill_rank(id)
	return Book.ALL[id].power[rank-1] if rank > 0 else 0


static func _heal(b, amount: float) -> void:
	var h: Dictionary = b.hero
	var gained := minf(h.max_hp-h.hp, amount)
	if gained <= 0 or h.hp <= 0: return
	h.hp += gained
	b.cue.emit("heal", h.pos, h.pos, gained)


static func _mana(b, amount: float) -> void:
	var h: Dictionary = b.hero
	var gained := minf(h.max_mp-h.mp, amount)
	if gained <= 0: return
	h.mp += gained
	b.cue.emit("mana", h.pos, h.pos, gained)


## Attach the original passives to each projectile. Equipping another passive
## while the bolt is travelling never changes the attack that launched it.
func on_swing(b, shot: Dictionary) -> void:
	shot.bonus = b.item_effects.on_swing(b)
	shot.siphon = _passive(b,Book.SIPHON)
	shot.focus = _passive(b,Book.FOCUS)
	shot.splash = _passive(b,Book.SPLASH)
	shot.ambush = _passive(b,Book.AMBUSH)
	if _echo_until > b.clock:
		shot.bonus += _passive(b,Book.ECHO)
		_echo_until = 0.0
	var volley := _passive(b,Book.VOLLEY)
	if volley > 0:
		b.hero.plumes = (b.hero.plumes + 1) % 3
		if b.hero.plumes == 0:
			shot.bonus += volley
			shot.charged = true


func on_hit(b, u: Dictionary, actual: float, shot: Dictionary) -> void:
	if shot.siphon > 0: _heal(b, actual * shot.siphon / 100.0)
	if shot.focus > 0: _mana(b, shot.focus)
	if shot.splash > 0:
		for other in _near(b,u.pos,110.0):
			if other.id != u.id: b.deal(other, actual*shot.splash/100.0, "physical")


func on_kill(b, u: Dictionary) -> void:
	var reward := _passive(b,Book.REAP)
	if reward == 0: return
	if u.captain: reward *= 2
	_heal(b,reward)
	_mana(b,reward*0.5)


func absorb(b, amount: float) -> float:
	if b.hero.hp < 0.4*b.hero.max_hp:
		amount *= 1.0 - _passive(b,Book.GRIT)/100.0
	if _shield > 0 and b.clock < _shield_until:
		var blocked := minf(_shield,amount)
		_shield -= blocked
		amount -= blocked
		b.cue.emit("block",b.hero.pos,b.hero.pos,blocked)
	return amount


static func _near(b, point: Vector2, radius: float) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for u: Dictionary in b.enemies:
		if u.hp <= 0 or u.get("item_invulnerable",false): continue
		if u.pos.distance_squared_to(point) <= radius*radius: units.append(u)
	return units


static func _hit(b, u: Dictionary, damage: float, kind := "magic") -> float:
	var dealt: float = b.deal(u,damage,kind)
	var leech: float = b.loadout.stats.spell_leech
	if leech > 0: _heal(b,dealt*leech)
	return dealt


func release(b, slot: int) -> void:
	var h: Dictionary = b.hero
	var id: int = b.skill_id(slot)
	var origin: Vector2 = h.pos
	var point: Vector2 = h.aim
	var target: Dictionary = b.enemy(h.cast_id)
	var radius: float = b.radius(slot)
	var rank: int = b.loadout.ranks[slot]
	var amount: float = b.power(slot)
	var damage: float = amount * (1.0 + b.loadout.stats.spell)
	var scepter: bool = b.loadout.stats.scepter
	match id:
		Book.WAVE, Book.SEAL, Book.THUNDER, Book.HAIL, Book.METEOR:
			_schedule(b,id,damage,radius,rank,scepter)
		Book.SLASH:
			b.cue.emit("arc",origin,origin+h.dir,b.reach(slot))
			for u in _near(b,origin,b.reach(slot)):
				if absf(h.dir.angle_to(u.pos-origin)) <= Guard.HALF_ARC:
					_hit(b,u,damage,"physical")
		Book.LEAP:
			h.pos = point
			b.cue.emit("land",point,point,radius)
			for u in _near(b,point,radius):
				b.stun_enemy(u,1.4)
				_hit(b,u,damage,"physical")
		Book.HAMMER:
			b.cue.emit("crush",origin,point,radius)
			for u in _near(b,point,radius):
				_hit(b,u,damage if u.id == h.cast_id or scepter else damage*0.5,"physical")
		Book.ARROW, Book.VAULT, Book.STAR:
			Ranger.release(b,slot)
		Book.BLOOM:
			_heal(b,amount+0.10*(h.max_hp-h.hp))
		Book.FROST:
			b.cue.emit("starshot",origin,point,radius)
			for u in _near(b,point,radius):
				_afflict(b,u,"skadi",3.0)
				_hit(b,u,damage)
		Book.CHAIN:
			_chain(b,target,damage)
		Book.BARRIER:
			_shield = amount
			_shield_until = b.clock + 5.0
			b.cue.emit("buff",origin,origin,amount)
		Book.DRAIN:
			b.cue.emit("curse",point,origin,damage)
			_heal(b,0.55*_hit(b,target,damage))
		Book.GALE:
			b.cue.emit("land",origin,origin,radius)
			for u in _near(b,origin,radius):
				_push(b,u,origin.direction_to(u.pos),90.0)
				b.stun_enemy(u,0.35)
				_hit(b,u,damage)
		Book.HUSH:
			if target.cast != "": damage *= 2.0
			b.stun_enemy(target,0.05)
			target.next_cast = maxf(target.next_cast,b.clock+4.0)
			b.cue.emit("curse",origin,point,damage)
			_hit(b,target,damage)
		Book.BREACH:
			_afflict(b,target,"medallion",5.0)
			b.cue.emit("crush",origin,point,34)
			_hit(b,target,damage,"physical")
		Book.BLINK:
			h.pos = point
			b.cue.emit("land",origin,point,radius)
			var hit := false
			for u in _near(b,point,radius):
				if _hit(b,u,damage) > 0: hit = true
			if hit: _mana(b,30)
		Book.VORTEX:
			b.cue.emit("starshot",origin,point,radius)
			for u in _near(b,point,radius):
				_push(b,u,u.pos.direction_to(point),u.pos.distance_to(point)*0.75)
				b.stun_enemy(u,1.5)
				_hit(b,u,damage)
	if b.loadout.skill_rank(Book.EMBERS) > 0:
		h.stacks = mini(Mage.BURN_MAX,h.stacks+1)
		h.stack_left = Mage.BURN_TIME
		b.loadout.set_embers(h.stacks)
	if b.loadout.skill_rank(Book.ECHO) > 0: _echo_until = b.clock + 6.0


static func _push(b, u: Dictionary, direction: Vector2, distance: float) -> void:
	if direction.is_zero_approx(): return
	var end: Vector2 = b.EnemyAI.lane_end(b,u.pos,direction,distance,b.FOOT_CLEARANCE)
	u.pos = b._outside(end,u.pos)


static func _afflict(b, u: Dictionary, key: String, seconds: float) -> void:
	# Item and spell share the same non-stacking debuff and expiration logic.
	var until: float = u.get("afflictions",{}).get(key,0.0)
	if until < b.clock + seconds: b.item_effects._tag(b,u,key,seconds)


static func _chain(b, target: Dictionary, damage: float) -> void:
	var visited := {}
	var from: Vector2 = b.hero.pos
	for step in 4:
		if target.is_empty(): break
		visited[target.id] = true
		b.cue.emit("snipe",from,target.pos,damage)
		_hit(b,target,damage)
		damage *= 0.8
		from = target.pos
		target = {}
		var distance := INF
		for u in _near(b,from,165.0):
			var d: float = from.distance_to(u.pos)
			if u.id not in visited and d < distance:
				target = u
				distance = d


## A delayed effect owns its original damage, rank, lifetime and geometry.
## Its 'kind' selects an existing drawing routine, never a hotkey.
static func _schedule(b, id: int, damage: float, radius: float, rank: int, scepter: bool) -> void:
	var h: Dictionary = b.hero
	var duration := Mage.SEAL_DELAY
	var kind := "w"
	var count := 1
	match id:
		Book.WAVE:
			kind = "q"
			duration = Mage.WAVE_TRAVEL
		Book.THUNDER:
			kind = "r"
			duration = Mage.STRIKE_DELAY
		Book.HAIL: count = 3
		Book.METEOR:
			duration = 0.6
			count = 5 if scepter else 4
	b.effects.append({"skill":id, "kind":kind, "pos":h.pos if id == Book.WAVE else h.aim,
		"dir":h.dir, "radius":radius, "left":duration, "duration":duration, "count":count,
		"id":h.cast_id, "power":damage, "rank":rank, "scepter":scepter, "hit":[]})


func advance(b, dt: float) -> void:
	for i in range(b.effects.size()-1,-1,-1):
		var e: Dictionary = b.effects[i]
		e.left = maxf(0.0,e.left-dt)
		if e.skill == Book.WAVE:
			var wave: Dictionary = Book.ALL[Book.WAVE]
			var tip: Vector2 = e.pos + e.dir*wave.reach*dt/e.duration
			e.radius = lerpf(wave.radius,Mage.WAVE_END,1.0-e.left/e.duration)
			for u: Dictionary in b.enemies:
				if u.hp<=0 or u.id in e.hit: continue
				var contact := Geometry2D.get_closest_point_to_segment(u.pos,e.pos,tip)
				if contact.distance_to(u.pos)<=e.radius:
					e.hit.append(u.id)
					_hit(b,u,e.power)
			e.pos = tip
		elif e.skill == Book.THUNDER:
			var target: Dictionary = b.enemy(e.id)
			if not target.is_empty():
				e.pos = target.pos
				if e.left <= b.EPS:
					b.cue.emit("r",b.hero.pos,target.pos,0.0)
					_hit(b,target,e.power,"pure" if e.scepter else "magic")
		elif e.left <= b.EPS:
			b.cue.emit("crush" if e.skill==Book.HAIL else "w",e.pos,e.pos,e.radius)
			for u in _near(b,e.pos,e.radius):
				if e.skill == Book.SEAL: b.stun_enemy(u,Mage.SEAL_STUN[e.rank-1])
				_hit(b,u,e.power,"physical" if e.skill == Book.HAIL else "magic")
		if e.left <= b.EPS:
			e.count -= 1
			if e.count > 0: e.left = e.duration
			else: b.effects.remove_at(i)
