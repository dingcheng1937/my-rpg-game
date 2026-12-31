extends RefCounted

const Core = preload("res://combat/core.gd")
## Active skills use the same release/tick interface regardless of their Q/W/E/R slot.
## Instant effects need no tick. Passives run from the attack hook before the damage roll.
static var registry := {
	"line_sweep": [_release_sweep, _tick_sweep],
	"area_delayed": [_release_area, _tick_area],
	"target_strike": [_release_strike, _tick_strike],
	"projectile": [_release_projectile, _tick_projectile],
	"self_buff": [_release_buff, _tick_buff],
	"heal": [_release_heal, null],
	"passive_crit": [null, null],
}


static func attack_multiplier(b) -> float:
	var result := 1.0
	for slot in b.skill_ids.size():
		var s: Dictionary = b.skill(slot)
		if s.behavior == "passive_crit" and b.rng.randf() * 100 < b.power(slot):
			result *= s.params.mult[b.skills[slot] - 1]
	return result


static func release(b, slot: int, origin: Vector2, dir: Vector2) -> void:
	var s: Dictionary = b.skill(slot)
	var effect := {
		"type": s.behavior, "slot": slot, "fx": s.fx, "pos": origin, "origin": origin, "dir": dir,
		"dmg": b.power(slot) * b.hero.spell, "t": 0.0,
	}
	registry[s.behavior][0].call(b, effect, b.params(slot))


static func tick(b, e: Dictionary, dt: float) -> void:
	e.t -= dt
	registry[e.type][1].call(b, e, dt)


static func _release_sweep(b, e: Dictionary, p: Dictionary) -> void:
	e.hit = []
	e.length = p.length
	e.width = p.width
	e.t = p.duration
	e.duration = p.duration
	b.effects.append(e)
	b.cue.emit(e.fx, e.pos, e.origin + e.dir * e.length, e.width)


static func _tick_sweep(b, e: Dictionary, _dt: float) -> void:
	var a: Vector2 = e.pos
	e.pos = e.origin + e.dir * e.length * (1.0 - maxf(0, e.t) / e.duration)
	for u in b.units:
		if u.id == 0 or e.hit.has(u.id) or u.hp <= 0: continue
		var center: Vector2 = b.center(u)
		var hit := Geometry2D.get_closest_point_to_segment(center, a, e.pos)
		if hit.distance_to(center) <= e.width:
			e.hit.append(u.id)
			b._damage(u, e.dmg, e.slot)


static func _release_area(b, e: Dictionary, p: Dictionary) -> void:
	e.pos = b.cast_pos
	e.radius = p.radius
	e.stun = p.stun
	e.t = p.delay
	b.effects.append(e)


static func _tick_area(b, e: Dictionary, _dt: float) -> void:
	if e.t > 0: return
	b.cue.emit(e.fx, e.pos, Vector2.ZERO, e.radius)
	for u in b.units:
		if u.id > 0 and u.hp > 0 and b.center(u).distance_to(e.pos) <= e.radius:
			if e.stun > 0:
				u.stun = e.stun
				u.windup = -1.0
			b._damage(u, e.dmg, e.slot)


static func _release_strike(b, e: Dictionary, p: Dictionary) -> void:
	e.pos = b.cast_pos
	e.target = b.cast_id
	e.t = p.delay
	b.effects.append(e)


static func _tick_strike(b, e: Dictionary, _dt: float) -> void:
	if e.t > 0: return
	var v: Dictionary = b.enemy(e.target)
	if not v.is_empty():
		b.cue.emit(e.fx, b.center(v), Vector2.ZERO, 0.0)
		b._damage(v, e.dmg, e.slot)


static func _release_projectile(b, e: Dictionary, p: Dictionary) -> void:
	e.speed = p.speed
	e.radius = p.radius
	e.hits_left = p.pierce + 1
	e.hit = []
	e.length = b.skill(e.slot).cast_range
	e.t = e.length / e.speed
	e.duration = e.t
	b.effects.append(e)
	b.cue.emit(e.fx, e.pos, e.origin + e.dir * e.length, e.radius)


static func _tick_projectile(b, e: Dictionary, _dt: float) -> void:
	# Sweep the segment so fast shots cannot tunnel. Resolve near hits first, even
	# when units were spawned in a different order or several are hit in one frame.
	var a: Vector2 = e.pos
	e.pos = e.origin + e.dir * e.length * (1.0 - maxf(0, e.t) / e.duration)
	var hits := []
	for u in b.units:
		if u.id == 0 or e.hit.has(u.id) or u.hp <= 0: continue
		var center: Vector2 = b.center(u)
		var hit := Geometry2D.get_closest_point_to_segment(center, a, e.pos)
		if hit.distance_to(center) <= e.radius:
			hits.append({"unit": u, "distance": a.distance_squared_to(hit)})
	hits.sort_custom(func(x, y): return x.distance < y.distance)
	for hit in hits:
		e.hit.append(hit.unit.id)
		b._damage(hit.unit, e.dmg, e.slot)
		e.hits_left -= 1
		if e.hits_left == 0:
			e.t = 0.0
			break


static func _release_buff(b, e: Dictionary, p: Dictionary) -> void:
	# Recasting refreshes the same slot. Buffs from distinct slots can stack.
	for i in range(b.effects.size() - 1, -1, -1):
		var old: Dictionary = b.effects[i]
		if old.type == e.type and old.slot == e.slot: b.effects.remove_at(i)
	e.stat = p.stat
	e.amount = p.amount
	e.t = p.duration
	b.effects.append(e)
	b._recalc()
	b.cue.emit(e.fx, e.pos, Vector2.ZERO, 0.0)


static func _tick_buff(b, e: Dictionary, _dt: float) -> void:
	e.pos = b.center(b.hero)


static func _release_heal(b, e: Dictionary, _p: Dictionary) -> void:
	var before: float = b.hero.hp
	Core.restore(b.hero, e.dmg)
	b.cue.emit(e.fx, e.pos, Vector2.ZERO, b.hero.hp - before)
