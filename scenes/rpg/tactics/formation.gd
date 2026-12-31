extends RefCounted
## Plan once, at order time. The normal per-member walker still owns movement.
const PITCH := 44.0
const CLEARANCE := 38.0 # Stay outside the party's 34 px separation radius.


static func destinations(battle, actors: Array, point: Vector2) -> Dictionary:
	if actors.is_empty(): return {}
	if actors.size() == 1: return {actors[0].id: point}
	var group := actors.duplicate()
	group.sort_custom(func(a, b): return a.id > b.id)
	var origin := Vector2.ZERO
	var occupied: Array[Vector2] = []
	for h in group: origin += h.pos
	origin /= group.size()
	for h in battle.command_units():
		if h.hp <= 0 or group.has(h): continue
		occupied.append(h.pos)
		if h.order in ["move", "attack_move"]: occupied.append(h.goal)

	# Two abreast fits the practice passage.
	var center: Vector2 = battle._outside(point, origin)
	var forward := origin.direction_to(center)
	if forward == Vector2.ZERO: forward = Vector2.RIGHT
	# Put the odd seat at the longer end of the group. A retreat then keeps
	# the point unit behind its teammates instead of sending it through them.
	var extent := 0.0
	for h in group:
		var offset := forward.dot(h.pos - origin)
		if absf(offset) > absf(extent): extent = offset
	if extent < 0: forward = -forward
	var side := Vector2(-forward.y, forward.x)
	var slots: Array[Vector2] = []
	var odd := group.size() % 2
	var rows := (group.size() + 1) >> 1
	for i in group.size():
		var row := (i + odd) >> 1
		var lane := 0.0 if odd == 1 and i == 0 else float((i + odd) % 2) - 0.5
		var pos := center + (forward * ((rows - 1) * 0.5 - row) + side * lane) * PITCH
		if _free(battle, pos, occupied):
			slots.append(pos)
			occupied.append(pos)

	# Replace blocked slots near the click. Clamping each independently would
	# collapse several goals onto the same tree or map edge.
	for ring in 7:
		if slots.size() == group.size(): break
		var samples := maxi(1, ring * 6)
		for i in samples:
			var pos := center - forward.rotated(TAU * i / samples) * (ring * PITCH)
			if _free(battle, pos, occupied):
				slots.append(pos)
				occupied.append(pos)
				if slots.size() == group.size(): break
	if slots.size() < group.size():
		# A fully obstructed order must not stall the input loop.
		var stay := {}
		for h in group: stay[h.id] = h.pos
		return stay
	return _assign(group, slots) if group.size()<=6 else _nearby(group,slots)


static func _nearby(group: Array, slots: Array[Vector2]) -> Dictionary:
	# Mixed groups can exceed six. Match nearest slots in stable unit order,
	# then remove crossing paths without enumerating subsets of the army.
	var result := {}
	for h in group:
		var best := 0
		for i in range(1,slots.size()):
			if h.pos.distance_squared_to(slots[i]) < h.pos.distance_squared_to(slots[best]): best = i
		result[h.id] = slots.pop_at(best)
	for i in group.size():
		var a: Dictionary = group[i]
		for j in i:
			var c: Dictionary = group[j]
			var p: Vector2 = result[a.id]
			var q: Vector2 = result[c.id]
			if (a.pos-c.pos).dot(p-q)<0:
				result[a.id] = q
				result[c.id] = p
	return result


static func _free(battle, pos: Vector2, occupied: Array[Vector2]) -> bool:
	for other in occupied:
		if pos.distance_squared_to(other) < CLEARANCE * CLEARANCE: return false
	# The fallback direction must be nonzero at the exact center of a rock.
	return pos == battle._outside(pos, pos + Vector2.RIGHT)


static func _assign(group: Array, slots: Array[Vector2]) -> Dictionary:
	# At most six members, hence 64 subsets. Minimize total squared travel
	# instead of sending the first selected unit across an occupied lane.
	var costs := {0: 0.0}
	var chosen := {}
	for h in group:
		var next := {}
		for used in costs:
			for i in slots.size():
				if used & (1 << i): continue
				var key: int = used | (1 << i)
				var cost: float = costs[used] + h.pos.distance_squared_to(slots[i])
				if cost < next.get(key, INF):
					next[key] = cost
					chosen[key] = i
		costs = next
	var result := {}
	var mask := (1 << slots.size()) - 1
	for j in range(group.size() - 1, -1, -1):
		var index: int = chosen[mask]
		result[group[j].id] = slots[index]
		mask ^= 1 << index
	return result
