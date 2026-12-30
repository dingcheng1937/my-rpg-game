extends RefCounted
## Deterministic combat clock. Actors sharing a timestamp all see the same formation.
const Roster = preload("res://scenes/auto_battle/roster.gd")
const SECOND := 1_000_000
const LIMIT_US := 180 * SECOND
const SWAP_CD_US := 6 * SECOND
const PREVIEW_US := 3 * SECOND
const SWAP_SKILL := "战术换位"
const FRONT := [1, 2]
const BACK := [0, 3]

var units: Array = []
var winner := -1
var actions := 0
var now_us := 0
var swap_ready_us := 0
var swaps := 0
var _remainder := 0.0
var _columns: Array = []
var _skills_enabled := true


func setup(formation: Array, skills_enabled: bool = true) -> void:
	units = []
	_columns = [[], [], [], []]
	_skills_enabled = skills_enabled
	actions = 0
	swaps = 0
	swap_ready_us = 0
	now_us = 0
	_remainder = 0.0
	winner = -1
	var templates := {}
	var copies := [{}, {}]
	for col in 4:
		for kind in formation[col]:
			if not templates.has(kind):
				templates[kind] = Roster.make(kind)
			var unit: Dictionary = templates[kind].duplicate()
			unit.id = units.size()
			unit.team = col >> 1
			unit.col = col
			unit.row = _columns[col].size()
			unit.old_row = unit.row
			unit.moved_us = -SECOND
			unit.interval_us = maxi(1, roundi(unit.period * SECOND))
			unit.next_us = unit.interval_us
			unit.ready_us = 0
			units.append(unit)
			_columns[col].append(unit)
			var team: Dictionary = copies[unit.team]
			if not team.has(kind): team[kind] = []
			team[kind].append(unit)
	# Names and IDs stay with the original fighters when a column compacts.
	for team in copies:
		for group in team.values():
			if group.size() > 1:
				for i in group.size():
					group[i].name += str(i + 1)
	_check_result()


func row_count() -> int:
	var height := 0
	for column in _columns:
		height = maxi(height, column.size())
	return height


func occupied(col: int, row: int) -> bool:
	return row >= 0 and row < _columns[col].size()


func alive(team: int) -> int:
	return _columns[FRONT[team]].size() + _columns[BACK[team]].size()


func elapsed() -> float:
	return float(now_us) / SECOND


func advance(seconds: float) -> Array:
	if seconds <= 0 or winner != -1: return []
	# Carry fractional microseconds so splitting a frame never changes the next deadline.
	var requested := seconds * SECOND + _remainder
	var ticks := roundi(requested)
	_remainder = requested - ticks
	var deadline := mini(LIMIT_US, now_us + ticks)
	var events: Array = []
	while winner == -1 and now_us < deadline:
		var next := _next_time()
		if next > deadline:
			now_us = deadline
			break
		events.append_array(_resolve_at(next))
	return events


func step() -> Array:
	if winner != -1: return []
	_remainder = 0.0
	return _resolve_at(_next_time())


func _next_time() -> int:
	var earliest := LIMIT_US
	for unit in units:
		if unit.hp > 0: earliest = mini(earliest, unit.next_us)
	return earliest


func _resolve_at(timestamp: int) -> Array:
	now_us = timestamp
	var events: Array = []
	var damage := {}
	for unit in units:
		if unit.hp <= 0 or unit.next_us != now_us: continue
		var ev := next_action(unit)
		unit.next_us += unit.interval_us
		if ev.cast:
			unit.mp -= unit.cost
			unit.ready_us = now_us + roundi(unit.cooldown * SECOND)
		events.append(ev)
		for i in ev.targets.size():
			var id: int = ev.targets[i]
			damage[id] = damage.get(id, 0) + ev.amounts[i]
	actions += events.size()
	_apply(events, damage)
	_check_result()
	return events


## Read only. Use the actor's deadline for readiness, even if the UI is inspecting it earlier.
func next_action(actor: Dictionary) -> Dictionary:
	if winner != -1 or actor.hp <= 0 or actor.next_us > LIMIT_US: return {}
	var cast: bool = _skills_enabled and actor.next_us >= actor.ready_us and actor.mp >= actor.cost
	var healing: bool = cast and actor.kind == "healer"
	var targets: Array = []
	if healing:
		var ally := _most_injured(actor.team)
		if ally.is_empty():
			healing = false
			cast = false
		else:
			targets.append(ally)
	if not healing:
		targets = _attack_targets(actor, cast and actor.kind == "ranger")
	var ev := {"time_us":actor.next_us, "actor":actor.id, "team":actor.team,
		"col":actor.col, "row":actor.row, "skill":"等待", "cast":false, "targets":[],
		"target_rows":[], "target_cols":[], "amounts":[], "log":""}
	if targets.is_empty(): return ev

	ev.cast = cast
	ev.skill = actor.skill if cast else "普攻"
	var power: int = actor.power if cast else actor.dmg
	for target in targets:
		ev.targets.append(target.id)
		ev.target_rows.append(target.row)
		ev.target_cols.append(target.col)
		# Positive amounts are damage. Negative amounts are healing.
		ev.amounts.append(-power if healing else maxi(1, roundi(power / (1.0 + 0.06 * target.armor))))
	return ev


## Project the earliest incoming volley from the current positions. A healer at the
## same instant mitigates its threat, just as it does during actual resolution.
func next_threat(unit: Dictionary) -> Dictionary:
	if winner != -1 or unit.hp <= 0: return {}
	var incoming := {}
	var healing := {}
	for actor in units:
		if actor.hp <= 0 or actor.next_us > incoming.get("time_us",LIMIT_US): continue
		var friendly: bool = actor.team == unit.team
		if friendly and actor.kind != "healer": continue
		var ev := next_action(actor)
		if ev.is_empty(): continue
		var i: int = ev.targets.find(unit.id)
		if i < 0: continue
		if friendly:
			healing[ev.time_us] = healing.get(ev.time_us,0) - ev.amounts[i]
		else:
			if incoming.is_empty() or ev.time_us < incoming.time_us:
				incoming = {"time_us":ev.time_us, "actor":ev.actor, "skill":ev.skill, "count":0, "damage":0}
			incoming.count += 1
			incoming.damage += ev.amounts[i]
	if not incoming.is_empty():
		incoming.heal = healing.get(incoming.time_us,0)
		incoming.lethal = incoming.damage - incoming.heal >= unit.hp
	return incoming


func _apply(events: Array, damage: Dictionary) -> void:
	var excess := {}
	var losses := {}
	for id in damage:
		var unit: Dictionary = units[id]
		var hp: int = unit.hp
		unit.hp = clampi(hp - damage[id], 0, unit.max_hp)
		excess[id] = damage[id] - (hp - unit.hp)
		if unit.hp == 0:
			losses[unit.col] = true
	# Attribute only the effective amounts in the log. Clipping never changes who acted.
	for idx in range(events.size() - 1, -1, -1):
		var ev: Dictionary = events[idx]
		for i in ev.targets.size():
			var id: int = ev.targets[i]
			var amount: int = ev.amounts[i]
			var trim := clampi(excess[id], mini(amount, 0), maxi(amount, 0))
			ev.amounts[i] -= trim
			excess[id] -= trim
		ev.log = _describe(ev)
	for col in losses:
		var survivors := []
		for unit in _columns[col]:
			if unit.hp == 0: continue
			if unit.row != survivors.size():
				unit.old_row = unit.row
				unit.row = survivors.size()
				unit.moved_us = now_us
			survivors.append(unit)
		_columns[col] = survivors


func _describe(ev: Dictionary) -> String:
	var actor: Dictionary = units[ev.actor]
	if ev.targets.is_empty(): return "%s 被己方前排挡住" % actor.name
	var summary := "%s %s → %s" % [actor.name, ev.skill, units[ev.targets[0]].name]
	if ev.targets.size() == 2:
		return summary + "、%s  -%d/-%d" % [units[ev.targets[1]].name, ev.amounts[0], ev.amounts[1]]
	return summary + "  %+d" % -ev.amounts[0]


func _most_injured(team: int) -> Dictionary:
	var best := {}
	for unit in units:
		if unit.team != team or unit.hp <= 0 or unit.hp == unit.max_hp: continue
		if best.is_empty() or unit.hp * best.max_hp < best.hp * unit.max_hp:
			best = unit
	return best


func is_blocked(actor: Dictionary) -> bool:
	return actor.melee and actor.col == BACK[actor.team] and actor.row < _columns[FRONT[actor.team]].size()


func _attack_targets(actor: Dictionary, pierce: bool) -> Array:
	var row: int = actor.row
	if is_blocked(actor): return []
	var front: Array = _columns[FRONT[1 - actor.team]]
	var back: Array = _columns[BACK[1 - actor.team]]
	# These are logical rows, independent of the four rows the viewer is looking at.
	row = mini(row, maxi(front.size(), back.size()) - 1)
	if row >= front.size(): return [back[row]]
	if pierce and row < back.size(): return [front[row], back[row]]
	return [front[row]]


static func critical(u: Dictionary) -> bool:
	return u.hp > 0 and u.hp * 4 <= u.max_hp


func swap_remaining() -> float:
	return maxf(0.0, (swap_ready_us - now_us) / float(SECOND))


func can_grab(id: int) -> bool:
	return winner == -1 and now_us >= swap_ready_us and id >= 0 and id < units.size() \
			and units[id].team == 0 and units[id].hp > 0


func can_swap(first: int, second: int) -> bool:
	return first != second and can_grab(first) and can_grab(second)


static func position_label(u: Dictionary) -> String:
	return "%d行%s" % [u.row+1, "前排" if u.col in FRONT else "后排"]


## An order between volleys only changes two live slots. Preserve identity and all unit clocks.
func swap_allies(first: int, second: int) -> Dictionary:
	if not can_swap(first,second): return {}
	var a: Dictionary = units[first]
	var b: Dictionary = units[second]
	var event := {"time_us":now_us, "team":0, "actor":first, "col":a.col, "row":a.row,
		"skill":SWAP_SKILL, "targets":[second], "target_rows":[b.row], "target_cols":[b.col],
		"log":"%s %s  ↔  %s %s" % [a.name,position_label(a),b.name,position_label(b)]}
	_columns[a.col][a.row] = b
	_columns[b.col][b.row] = a
	a.col = b.col
	a.row = b.row
	b.col = event.col
	b.row = event.row
	for u in [a,b]:
		u.old_row = u.row
		u.moved_us = -SECOND
	swaps += 1
	swap_ready_us = now_us + SWAP_CD_US
	return event


## Resolve the two forecasts on separate snapshots. Scalar unit fields are copied;
## texture resources are immutable. Rebuild the live columns so they point at the copies.
func _snapshot():
	var copy = get_script().new()
	copy.now_us = now_us
	copy._skills_enabled = _skills_enabled
	copy._columns = [[], [], [], []]
	for u in units:
		copy.units.append(u.duplicate())
	for col in 4:
		for u in _columns[col]: copy._columns[col].append(copy.units[u.id])
	return copy


func _impacts(events: Array, first: int, second: int) -> Array:
	var hits := []
	for id in [first, second]:
		var amount := 0
		for ev in events:
			if ev.team == 0: continue
			var i: int = ev.targets.find(id)
			if i >= 0: amount += ev.amounts[i]
		if amount > 0:
			hits.append({"id":id, "damage":amount, "hp":units[id].hp})
	return hits


## Report the same instant on both sides, including simultaneous heals and formation changes.
## Only called when the drag target changes, never once per animation frame.
func preview_swap(first: int, second: int) -> Dictionary:
	if not can_swap(first,second): return {}
	var original = _snapshot()
	var swapped = _snapshot()
	swapped.swap_allies(first,second)
	var end := mini(LIMIT_US, now_us + PREVIEW_US)
	while original.winner == -1 or swapped.winner == -1:
		var old_time: int = original._next_time() if original.winner == -1 else end+1
		var new_time: int = swapped._next_time() if swapped.winner == -1 else end+1
		var time := mini(old_time,new_time)
		if time > end: break
		var before: Array = original._impacts(original.step(),first,second) if old_time == time else []
		var after: Array = swapped._impacts(swapped.step(),first,second) if new_time == time else []
		if not before.is_empty() or not after.is_empty():
			return {"time_us":time, "before":before, "after":after}
	return {"time_us":end, "before":[], "after":[]}


func _check_result() -> void:
	var allies := alive(0)
	var enemies := alive(1)
	if allies == 0 and enemies == 0:
		winner = 2
	elif allies == 0:
		winner = 1
	elif enemies == 0:
		winner = 0
	elif now_us >= LIMIT_US:
		winner = 2
