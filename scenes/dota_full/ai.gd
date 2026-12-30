extends RefCounted
## Team AI for the complete Dota 1 (6.83d) 5v5 simulation.
## Both teams share the same decision policy; AI never controls the player hero.

const Catalog = preload("res://scenes/dota_full/catalog.gd")
const SkillEngine = preload("res://scenes/dota_full/skill_engine.gd")
const Shop = preload("res://scenes/frontline/shop.gd")

var sim = null
var _acc = 0.0
var _buy_cd = {}


func bind(s) -> void:
	sim = s
	_acc = 0.0
	_buy_cd.clear()


func step(dt: float) -> void:
	_acc += dt
	if _acc < 0.25: return
	_acc = 0.0
	for h in sim.heroes:
		if bool(h.player): continue
		_decide(h)
	# Player hero auto-buyback only when explicitly requested; AI handles its own.
	for h in sim.heroes:
		if bool(h.player): continue
		if not bool(h.alive) and float(h.respawn) > 0.0 and sim.clock > 180.0:
			if int(h.gold) >= sim.buyback_price(h) and sim.buyback_cd[int(h.team)] <= 0.0:
				h.gold -= sim.buyback_price(h)
				h.alive = true
				h.hp = h.max_hp * 0.75
				h.mp = h.max_mp * 0.75
				h.respawn = 0.0
				h.pos = sim.FOUNTAIN[int(h.team)]
				sim.buyback_cd[int(h.team)] = 300.0
				SkillEngine.clear_debuffs(h)
				sim.record("%s 买活" % h.name)


func _learn(h: Dictionary) -> void:
	while int(h.skill_points) > 0:
		var slot = -1
		for i in range(4):
			var max_lv = 4 if i < 3 else 3
			if int(h.ranks[i]) < max_lv and (i < 3 or int(h.level) >= 6):
				slot = i
				break
		if slot < 0: break
		if not sim.learn_skill(h, slot): break


func _shop(h: Dictionary) -> void:
	var cd = float(_buy_cd.get(h.uid, 0.0))
	if cd > 0.0:
		_buy_cd[h.uid] = cd - 0.25
		return
	var route: Array = Shop.MAGE_ROUTE if h.int > h.agi and h.int > h.str else Shop.HUNTER_ROUTE
	for idx in route:
		if h.bag.has(idx): continue
		var q = Shop.quote(h.bag, idx)
		if q.is_empty() or not bool(q.available) or not bool(q.fits): continue
		if int(h.gold) >= int(q.price):
			sim.buy_item_for(h, idx)
			_buy_cd[h.uid] = 2.0
			return
	# Fallback: buy any affordable basic component
	for idx in range(6):
		var q2 = Shop.quote(h.bag, idx)
		if not q2.is_empty() and bool(q2.fits) and int(h.gold) >= int(q2.price):
			sim.buy_item_for(h, idx)
			_buy_cd[h.uid] = 2.0
			return


func _decide(h: Dictionary) -> void:
	if not bool(h.alive): return
	_learn(h)
	var fountain: Vector2 = sim.FOUNTAIN[int(h.team)]
	var dist_home: float = h.pos.distance_to(fountain)
	if dist_home < 250.0 * sim.SCALE:
		_shop(h)
		if float(h.hp) < float(h.max_hp) * 0.92 or float(h.mp) < float(h.max_mp) * 0.85:
			h.order = "hold"
			return
	# Low health retreat
	var danger: Dictionary = sim.nearest_enemy(h.pos, int(h.team), 520.0 * sim.SCALE)
	var hp_ratio = float(h.hp) / maxf(1.0, float(h.max_hp))
	if hp_ratio < 0.24 and not danger.is_empty():
		h.order = "move"
		h.move_goal = fountain
		_try_cast(h, danger)
		return
	# Pick a combat target near the lane
	var foe: Dictionary = sim.nearest_enemy(h.pos, int(h.team), 900.0 * sim.SCALE)
	var _cast_done = _try_cast(h, foe)
	# Rune pickup
	if sim.clock > 100.0:
		for r in sim.runes:
			if r.kind != "" and h.pos.distance_to(r.pos) < 600.0 * sim.SCALE:
				h.order = "move"
				h.move_goal = r.pos
				return
	# Deny own low-HP creeps
	if foe.is_empty() and h.lane != "jungle":
		var own = sim.units_in_radius(h.pos, 500.0 * sim.SCALE, int(h.team), true)
		for c in own:
			if c.kind == "creep" and float(c.hp) < 0.2 * float(c.max_hp) and c.pos.distance_to(h.pos) < float(h.attack_range) + 20.0:
				h.attack_target = c
				h.order = "attack"
				return
	# Last-hit enemy creeps
	var best_creep: Dictionary = {}
	var best_score = 99999.0
	for c in sim.units_in_radius(h.pos, 620.0 * sim.SCALE, int(h.team), false):
		if c.kind != "creep": continue
		var score = c.pos.distance_to(h.pos) + float(c.hp) * 0.2
		if score < best_score:
			best_score = score
			best_creep = c
	if not best_creep.is_empty() and (foe.is_empty() or best_creep.pos.distance_to(h.pos) < 280.0 * sim.SCALE):
		h.attack_target = best_creep
		h.order = "move"
		h.move_goal = best_creep.pos
		return
	# Attack enemy hero or tower
	if not foe.is_empty():
		h.attack_target = foe
		h.order = "move"
		h.move_goal = foe.pos
		return
	# Follow our own creep wave instead of running past it into the enemy tower
	var own_creeps: Array = []
	for u in sim.units:
		if u.kind == "creep" and int(u.team) == int(h.team) and u.lane == h.lane and bool(u.alive):
			own_creeps.append(u)
	if not own_creeps.is_empty():
		var front: Vector2 = own_creeps[0].pos
		for c in own_creeps:
			if int(h.team) == 0 and c.pos.y < front.y: front = c.pos
			if int(h.team) == 1 and c.pos.y > front.y: front = c.pos
		h.order = "move"
		h.move_goal = front + (Vector2.UP if int(h.team) == 0 else Vector2.DOWN) * 90.0
		return
	# Push along lane waypoints
	var path: Array = sim.LANES.get(h.lane if h.lane != "jungle" else "mid", sim.LANES.mid)
	var wp = int(h.waypoint)
	if wp < 0 or wp >= path.size(): wp = 1 if int(h.team) == 0 else path.size() - 2
	var dest: Vector2 = path[wp] * sim.SCALE
	if h.pos.distance_to(dest) < 130.0 * sim.SCALE:
		wp += 1 if int(h.team) == 0 else -1
		wp = clampi(wp, 0, path.size() - 1)
		h.waypoint = wp
		dest = path[wp] * sim.SCALE
	# Junglers rotate between camps
	if h.lane == "jungle" and sim.clock > 30.0:
		var camp = _nearest_camp(h)
		if not camp.is_empty():
			dest = camp.pos
	# Late game: group toward Roshan / enemy high ground
	if sim.clock > 480.0 and sim.wave_number % 4 == 0:
		dest = sim.ROSHAN_SPOT * sim.SCALE
	h.order = "move"
	h.move_goal = dest


func _nearest_camp(h: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd = 99999.0
	for c in sim.camps:
		var d = h.pos.distance_to(c.pos)
		if d < bd:
			bd = d
			best = c
	return best


func _try_cast(h: Dictionary, foe: Dictionary) -> bool:
	if h.skills.is_empty(): return false
	for slot in h.skills.size():
		if int(h.ranks[slot]) <= 0: continue
		var rule: Dictionary = h.skills[slot]
		var ops: Dictionary = rule.get("ops", {})
		var t = String(rule.get("target", "unit"))
		if t == "passive" or t == "aura": continue
		if sim.engine.can_cast(sim, h, slot) != "": continue
		var rank = int(h.ranks[slot])
		var rng_px = float(rule.get("range", 0.0)) * sim.SCALE + float(h.get("bonus_range", 0.0))
		if rng_px <= 0.0: rng_px = 450.0 * sim.SCALE
		var aim = h.pos
		var target: Dictionary = {}
		if t == "unit":
			if SkillEngine.is_friendly_rule(rule):
				target = sim.nearest_ally(h.pos, int(h.team), rng_px, [])
				if ops.has("heal") or ops.has("shield"):
					var best: Dictionary = {}
					var lowest = 1.01
					for a in sim.units_in_radius(h.pos, rng_px, int(h.team), true):
						if a.kind == "hero":
							var r = float(a.hp) / maxf(1.0, float(a.max_hp))
							if r < lowest: lowest = r; best = a
					if not best.is_empty(): target = best
			else:
				target = foe
				if target.is_empty() or target.pos.distance_to(h.pos) > rng_px:
					target = sim.nearest_enemy(h.pos, int(h.team), rng_px)
			if target.is_empty(): continue
			aim = target.pos
		elif t in ["point", "line", "cone"]:
			if foe.is_empty() or foe.pos.distance_to(h.pos) > rng_px + 150.0 * sim.SCALE:
				# Lead toward the lane front
				var near = sim.nearest_enemy(h.pos, int(h.team), rng_px + 350.0 * sim.SCALE)
				if near.is_empty(): continue
				aim = near.pos
			else:
				aim = foe.pos
		elif t == "self":
			aim = h.pos
			var area = float(rule.get("area", 0.0)) * sim.SCALE
			if area > 0.0 and (foe.is_empty() or foe.pos.distance_to(h.pos) > area):
				# Wait until enemies are close enough for an AoE
				if ops.has("channel") or ops.has("dmg") or ops.has("stun") or ops.has("root"):
					continue
		if t == "toggle":
			if not bool(h.get("toggle_on", false)):
				h.toggle_on = true
				sim.record("%s 开启「%s」" % [h.name, rule.name])
			continue
		return sim.engine.cast(sim, h, slot, aim, target)
	return false
