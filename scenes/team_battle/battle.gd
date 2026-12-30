extends "res://scenes/auto_battle/battle.gd"
## The base clock, same-row targeting, compaction coordinates and swap rules also
## drive the old sandbox. This variant uses unscaled Hunt actors and team casts.
const Data = preload("res://scenes/team_battle/roster.gd")
const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const GROUP_US := int(Encounters.CAST_GAP * SECOND)
const EPS := 0.00000001
var group_ready := [0,0]
var deaths := []
var heals := [0.0,0.0]
var casts := [0,0]
var _regen_at := 0
var _cache := {}
var _catalogue := {}

func setup(formation: Array, skills_enabled: bool = true, level := 1, order := [], catalogue := {}) -> void:
	_columns = [[],[],[],[]]
	_skills_enabled = skills_enabled
	units = []
	deaths = []
	heals = [0.0,0.0]
	casts = [0,0]
	group_ready = [0,0]
	now_us = 0
	_regen_at = 0
	_remainder = 0.0
	actions = 0
	swaps = 0
	swap_ready_us = 0
	winner = -1
	_cache = {}
	_catalogue = catalogue if not catalogue.is_empty() else Data.catalogue(level)
	for team in 2:
		var team_units := []
		var copies := {}
		for col in [FRONT[team],BACK[team]]:
			for row in formation[col].size():
				var kind: String = formation[col][row]
				var u: Dictionary = _catalogue[kind].duplicate()
				u.team = team
				u.serial = order[col][row] if not order.is_empty() else team_units.size()
				u.col = col
				u.row = row
				u.old_row = row
				u.moved_us = -SECOND
				u.interval_us = maxi(1,roundi(u.period * SECOND))
				u.next_us = u.interval_us
				u.ready_us = 0
				u.base_hp = u.hp
				u.base_mp = u.mp
				_columns[col].append(u)
				team_units.append(u)
		# A change of position must not change which recruit wins a same-tick tie.
		team_units.sort_custom(func(a,b): return a.serial < b.serial)
		for u in team_units:
			u.id = units.size()
			units.append(u)
			if not copies.has(u.kind): copies[u.kind] = []
			copies[u.kind].append(u)
		for group in copies.values():
			if group.size() > 1:
				for i in group.size(): group[i].name += str(i+1)
	_check_result()

func at_cell(col: int,row: int) -> Dictionary:
	if col < 0 or col >= 4 or not occupied(col,row): return {}
	return _columns[col][row]

## Re-evaluate recovery from the last event, avoiding frame-rate dependent accumulation.
func _recover(timestamp: int) -> void:
	if timestamp <= _regen_at: return
	var dt := (timestamp - _regen_at) / float(SECOND)
	for u in units:
		if u.hp <= 0 or not u.hero: continue
		u.hp = minf(u.max_hp, u.base_hp + u.hp_regen * dt)
		u.mp = minf(u.max_mp, u.base_mp + u.regen * dt)

func advance(seconds: float) -> Array:
	var events := super.advance(seconds)
	_recover(now_us)
	return events

func _resolve_at(timestamp: int) -> Array:
	_recover(timestamp)
	now_us = timestamp
	_cache = {}
	var events := []
	var net := {}
	for actor in units:
		if actor.hp <= 0 or actor.next_us != now_us: continue
		var ev := _action(actor)
		actor.next_us += actor.interval_us
		if ev.cast:
			actor.mp -= actor.cost
			actor.ready_us = now_us + roundi(actor.cooldown * SECOND)
			casts[actor.team] += 1
			if not actor.hero: group_ready[actor.team] = now_us + GROUP_US
		events.append(ev)
		for i in ev.targets.size():
			var id: int = ev.targets[i]
			net[id] = net.get(id,0.0) + ev.amounts[i]
	actions += events.size()
	_apply(events,net)
	for u in units:
		if u.hero:
			u.base_hp = u.hp
			u.base_mp = u.mp
	_regen_at = now_us
	_check_result()
	return events

func _patient(healer: Dictionary) -> Dictionary:
	var ratio := 0.85
	var best := {}
	for ally in units:
		if ally.team != healer.team or ally.hp <= 0 or ally.id == healer.id: continue
		var f: float = ally.hp / ally.max_hp
		if f < ratio:
			best = ally
			ratio = f
	return best

static func mitigate(raw: float, target: Dictionary, magic := false) -> float:
	if magic: return raw * (1.0 - target.resistance)
	var armor: float = target.armor
	return raw / (1.0+0.06*armor) if armor >= 0 else raw * (2.0-pow(0.94,-armor))

func _action(actor: Dictionary) -> Dictionary:
	var ev := {"time_us":now_us, "actor":actor.id, "team":actor.team, "col":actor.col,
		"row":actor.row, "skill":"等待", "cast":false, "targets":[], "target_rows":[],
		"target_cols":[], "amounts":[], "kills":[], "type":"", "log":""}
	var cast: bool = _skills_enabled and actor.ready_us <= now_us and actor.mp >= actor.cost \
			and (actor.hero or group_ready[actor.team] <= now_us)
	var targets := []
	if cast and actor.kind == "healer":
		var ally := _patient(actor)
		if ally.is_empty(): cast = false
		else: targets.append(ally)
	var healing := not targets.is_empty()
	if not healing:
		targets = _attack_targets(actor,cast and actor.kind in ["mage","ranger"])
	if targets.is_empty(): return ev
	ev.cast = cast
	ev.skill = actor.skill if cast else "普攻"
	var magic: bool = cast and actor.kind == "mage"
	ev.type = "治疗" if healing else ("魔法" if magic else "物理")
	var power: float = actor.power if cast else actor.dmg
	for target in targets:
		ev.targets.append(target.id)
		ev.target_rows.append(target.row)
		ev.target_cols.append(target.col)
		ev.amounts.append(-power if healing else mitigate(power,target,magic))
	return ev

func _apply(events: Array, net: Dictionary) -> void:
	var excess := {}
	var compact := {}
	var fatal := {}
	for id in net:
		var u: Dictionary = units[id]
		var before: float = u.hp
		u.hp = clampf(before-net[id],0.0,u.max_hp)
		if u.hp < EPS: u.hp = 0.0
		excess[id] = net[id] - (before - u.hp)
		if u.hp <= 0:
			compact[u.col] = true
			fatal[id] = {}
	# Only attribute effective damage / healing. Do not round until display.
	for e in range(events.size()-1,-1,-1):
		var ev: Dictionary = events[e]
		for i in ev.targets.size():
			var id: int = ev.targets[i]
			var amount: float = ev.amounts[i]
			var trim := clampf(excess[id],minf(amount,0),maxf(amount,0))
			ev.amounts[i] -= trim
			excess[id] -= trim
			if ev.amounts[i] < 0: heals[ev.team] -= ev.amounts[i]
			if fatal.has(id) and ev.amounts[i] > 0 and ev.amounts[i] >= fatal[id].get("amount",0):
				fatal[id] = {"time_us":now_us,"id":id,"actor":ev.actor,"index":e,"skill":ev.skill,
					"type":ev.type,"amount":ev.amounts[i],"col":units[id].col,"row":units[id].row}
		ev.log = _describe(ev)
	for id in fatal:
		var loss: Dictionary = fatal[id]
		if loss.is_empty(): continue
		deaths.append(loss)
		events[loss.index].kills.append(id)
	for col in compact:
		var kept := []
		for u in _columns[col]:
			if u.hp <= 0: continue
			if u.row != kept.size():
				u.old_row = u.row
				u.row = kept.size()
				u.moved_us = now_us
			kept.append(u)
		_columns[col] = kept

func _describe(ev: Dictionary) -> String:
	var u: Dictionary = units[ev.actor]
	if ev.targets.is_empty(): return u.name + "  ·  被己方前排挡住"
	var tag: String = ev.skill if ev.type == "治疗" else ev.skill + "·" + ev.type
	var details := PackedStringArray()
	for i in ev.targets.size():
		var value: float = ev.amounts[i]
		var sign_ := "+" if value < 0 else "−"
		var amount := "已溢出" if absf(value)<EPS else sign_+Data.number(absf(value))
		details.append(units[ev.targets[i]].name+" "+amount)
	return u.name+"  "+tag+" → "+"  ".join(details)

func _snapshot():
	var copy = super._snapshot()
	copy.group_ready = group_ready.duplicate()
	copy._regen_at = _regen_at
	copy.swap_ready_us = swap_ready_us
	copy.winner = winner
	return copy

func swap_allies(first: int, second: int) -> Dictionary:
	var ev := super.swap_allies(first,second)
	if not ev.is_empty(): _cache = {}
	return ev

func _impacts(events: Array, first: int, second: int) -> Array:
	var hits := []
	for id in [first,second]:
		var damage := 0.0
		var heal := 0.0
		for ev in events:
			var i: int = ev.targets.find(id)
			if i < 0: continue
			if ev.amounts[i] > 0: damage += ev.amounts[i]
			else: heal -= ev.amounts[i]
		if damage > EPS: hits.append({"id":id,"damage":damage,"heal":heal,"hp":units[id].hp})
	return hits

func preview_swap(first: int, second: int) -> Dictionary:
	var preview := super.preview_swap(first,second)
	if preview.is_empty(): return preview
	var sim = _snapshot()
	sim.swap_allies(first,second)
	preview.blocked = []
	for id in [first,second]:
		if sim.is_blocked(sim.units[id]): preview.blocked.append(units[id].name)
	return preview

## Simulate complete volleys rather than inspecting actors independently. Includes
## heals, casts that share a timer, kills before an attack, and automatic promotion.
func outlook() -> Dictionary:
	var until := mini(LIMIT_US, now_us+PREVIEW_US)
	if not _cache.is_empty() and _cache.through >= until: return _cache
	_cache = {"through":until, "acts":{}, "incoming":{}, "fatal":{}}
	if winner != -1: return _cache
	var sim = _snapshot()
	# Cache through the next deadline outside the window. Its result isn't visible yet.
	while sim.winner == -1:
		var at: int = sim._next_time()
		if at > until:
			_cache.through = at - 1
			break
		var events: Array = sim.step()
		var hits := {}
		for ev in events:
			if not _cache.acts.has(ev.actor): _cache.acts[ev.actor] = ev
			for i in ev.targets.size():
				var id: int = ev.targets[i]
				if not hits.has(id):
					hits[id] = {"time_us":at,"actor":-1,"skill":"","count":0,"damage":0.0,
						"heal":0.0,"lethal":false,"hp":sim.units[id].hp,"path":[],"type":""}
				var hit: Dictionary = hits[id]
				if ev.type == "治疗": hit.heal -= ev.amounts[i]
				elif ev.amounts[i] > 0:
					hit.count += 1
					if hit.actor < 0 or ev.targets.size() > hit.path.size():
						hit.actor = ev.actor
						hit.skill = ev.skill
						hit.path = ev.targets
						hit.type = ev.type
					hit.damage += ev.amounts[i]
		for id in hits:
			var hit: Dictionary = hits[id]
			if hit.count == 0: continue
			hit.lethal = hit.hp <= 0
			if not _cache.incoming.has(id): _cache.incoming[id] = hit
			if hit.lethal: _cache.fatal[id] = hit
	return _cache

func next_action(actor: Dictionary) -> Dictionary:
	return outlook().acts.get(actor.id,{})

func next_threat(unit: Dictionary) -> Dictionary:
	return outlook().incoming.get(unit.id,{})

func danger(unit: Dictionary) -> Dictionary:
	return outlook().fatal.get(unit.id,{})
