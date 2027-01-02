extends "res://scenes/rpg/survival/rogue_camps.gd"
## Only placement changes. Inherit the full encounter, reward, retirement,
## replacement-level and post-hunt tier rules from the existing rogue mode.
const Valley = preload("res://scenes/trilane/valley.gd")
const TRAIL_CELLS := [Vector2i(283,270),Vector2i(311,229),Vector2i(346,200),
	Vector2i(369,158),Vector2i(370,119)]
const CENTAURS := Vector2i(214,294)
const BYPASS := Vector2i(167,183)
const ANCIENT := Vector2i(211,159)
const PROBES := 120
const HUNT_WALK := 1200.0
static var _hunt_indices := PackedInt32Array()
var valley: Valley
var _walks := {}
var _revision := -1


func setup(b) -> void:
	valley = b.valley
	if _hunt_indices.is_empty():
		for i in Valley.sites.size():
			if valley.space(Valley.cell(Valley.sites[i])) >= 11: _hunt_indices.append(i)
	for i in TRAIL_CELLS.size():
		b._create_squad(Valley.center(TRAIL_CELLS[i]),i+1,false,"trail")
	# Line the first escorts up on the road side of the clearing, facing
	# the party. Keep the 72 px radius and the original formation draw.
	var first: Dictionary = b.squads[0]
	var count: int = first.members.size()
	for i in range(1,count):
		var u: Dictionary = first.members[i]
		var angle := 0.18 - PI*(i-1)/maxi(1,count-2)
		u.pos = first.home + Vector2.from_angle(angle)*72.0
		u.home = u.pos
		u.dir = u.pos.direction_to(b.spawn_point)
	b._create_squad(Valley.center(CENTAURS),5,false,"centaurs")
	next_common = b._rng.randi_range(0,2)
	next_advanced = b._rng.randi_range(0,2)
	next_high = b._rng.randi_range(0,2)
	b._create_squad(Valley.center(BYPASS),13,false,"high")
	b._create_squad(Valley.center(ANCIENT),13,false,"ancients")
	for i in range(8,Groups.CAMPS):
		var p: Vector2 = b._location(false,Vector2.ZERO)
		assert(p != Vector2.ZERO)
		b._create_squad(p,6+i%9,false)
	b.objective = first


func _travel(a: Vector2, b: Vector2) -> float:
	# A tier refill checks the same ancient/bypass pairs once per new camp.
	# Only felling trees can change a walk between fixed points in this run.
	if _revision != valley.felled.size() or _walks.size() >= 128:
		_walks.clear()
		_revision = valley.felled.size()
	var key := Vector4(a.x,a.y,b.x,b.y)
	if _walks.has(key): return _walks[key]
	var steps := valley.path(a,b)
	if steps.is_empty(): return INF
	var length := 0.0
	for point in steps:
		length += a.distance_to(point)
		a = point
	_walks[key] = length
	return length


func _alternate_near(b, p: Vector2, level: int) -> bool:
	for g in b.squads:
		if g.boss or g.captain_id < 0 or g.get("ancient",false) or g.get("stale",false): continue
		if g.level == level and g.home.distance_to(p) <= 800 and _travel(g.home,p) <= 1050:
			return true
	return false


func _pair_near(b, anchor: Vector2) -> Vector2:
	return pick(b,false,Vector2.ZERO,anchor)


func replacement(b, old: Vector2) -> Vector2:
	for g in b.squads:
		if not g.get("ancient",false) or g.get("stale",false) or _alternate_near(b,g.home,g.level): continue
		var near: Vector2 = pick(b,false,old,g.home)
		if near != Vector2.ZERO: return near
	return b._location(false,old)


func _available(b, p: Vector2, old: Vector2, boss: bool, gap: float) -> bool:
	if old != Vector2.ZERO and p.distance_to(old)<520: return false
	return b._outside_sight(p,boss) and Groups.spaced(p,b.squads,gap,"home") and Groups.spaced(p,b.squads,185.0)


func pick(b, boss: bool, old: Vector2, anchor := Vector2.ZERO) -> Vector2:
	# A normal escort ring is 72 px and a hunt ring 88 px. Clearance is
	# measured from cell centres, leaving 8.5 or 10.5 cells respectively.
	var sites := Valley.sites
	var first: int = b._rng.randi_range(0,sites.size()-1)
	var focus: Vector2 = b._squad_focus()
	var fallback := Vector2.ZERO
	var shortest := INF
	for i in range(PROBES if boss else PROBES+sites.size()):
		# After random probes, visit every remaining clearing for ordinary camps.
		var index: int = b._rng.randi_range(0,sites.size()-1) if i < PROBES else (first+i-PROBES)%sites.size()
		var p := sites[index]
		var gap := 390.0 if i < PROBES else 317.0
		if boss:
			if p.distance_to(focus)>1020 or valley.space(Valley.cell(p))<11: continue
			gap = 285.0
		elif anchor != Vector2.ZERO:
			if anchor.distance_to(p)>800 or anchor.distance_to(p)<317: continue
		elif b.clock == 0 and p.distance_to(focus)<580: continue
		if not _available(b,p,old,boss,gap): continue
		if anchor != Vector2.ZERO and _travel(p,anchor)>1050: continue
		if not boss: return p
		# A short straight-line distance may conceal a long trip around a
		# cliff. Prefer a genuinely short walk while retaining a safe fallback.
		var walking := _travel(p,focus)
		if walking <= HUNT_WALK: return p
		if walking < shortest:
			fallback = p
			shortest = walking
	if not boss: return Vector2.ZERO
	return _nearby_hunt(b,focus,old,first,fallback,shortest)


func _nearby_hunt(b, focus: Vector2, old: Vector2, first: int, fallback: Vector2, shortest: float) -> Vector2:
	# Keep the seeded circular scan within walking distance. Sorting the
	# entire ring by proximity would always send the closest possible hunt.
	# Only compare more distant positions if the local ring is exhausted.
	var nearby: Array[Vector3] = []
	var n := Valley.sites.size()
	for i in _hunt_indices:
		var p := Valley.sites[i]
		var d := p.distance_to(focus)
		if d<=620 or d>=shortest: continue
		var rank := float((i-first+n)%n) if d<=HUNT_WALK else n+d
		nearby.append(Vector3(rank,p.x,p.y))
	nearby.sort()
	# All sites are connected. Limit comparisons to five different areas
	# the width of an escort ring, never skipping a visibility check.
	var checked := {}
	for candidate in nearby:
		if candidate.x >= n+shortest: break
		var p := Vector2(candidate.y,candidate.z)
		var area := Vector2i(p/176.0)
		if checked.has(area) or not _available(b,p,old,true,200.0): continue
		checked[area] = true
		var walking := _travel(p,focus)
		if walking <= HUNT_WALK: return p
		if walking < shortest:
			shortest = walking
			fallback = p
		if checked.size()>=5 and fallback!=Vector2.ZERO: break
	return fallback
