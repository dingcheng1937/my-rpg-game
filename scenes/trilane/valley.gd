extends RefCounted
## All positions outside this adapter use the original Hunt combat units.
## The atlas is immutable and the 512² search grid is shared between runs.
const Atlas = preload("res://scenes/trilane/valley.tres")
const Skills = preload("res://scenes/frontline/hero_data.gd")
const SIDE := 512
const CELL := 32.0 * Skills.SCALE
const SIZE := Vector2.ONE * (SIDE * CELL)
const HOME := SIZE * 0.5
const LIMIT := Vector2i(SIDE - 1, SIDE - 1)
static var clearance: PackedByteArray
static var sites := PackedVector2Array()
static var grid: AStarGrid2D


static func prepare() -> void:
	if grid: return
	clearance = Marshalls.base64_to_raw(Atlas.get_meta("clearance")).decompress(
		SIDE * SIDE, FileAccess.COMPRESSION_DEFLATE)
	assert(clearance.size() == SIDE * SIDE)
	grid = AStarGrid2D.new()
	grid.region = Rect2i(0,0,SIDE,SIDE)
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = grid.cell_size * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in SIDE:
		for x in SIDE:
			var free := clearance[y * SIDE + x]
			if free == 0:
				grid.set_point_solid(Vector2i(x,y))
			elif free <= 2:
				# Prefer the middle of a pass without closing narrow paths.
				grid.set_point_weight_scale(Vector2i(x,y),1.5 if free == 1 else 1.15)
			elif free >= 9 and x % 2 == 0 and y % 2 == 0:
				sites.append(center(Vector2i(x,y)))


static func center(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5,0.5)) * CELL


static func cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL).floor())


static func space(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= SIDE or tile.y >= SIDE: return 0
	return clearance[tile.y * SIDE + tile.x]


static func landing(point: Vector2) -> Vector2:
	point = point.clamp(Vector2.ZERO,SIZE)
	var tile := cell(point).clamp(Vector2i.ZERO,LIMIT)
	if space(tile) > 0: return point
	# A click on a tree, tower or the map border lands on the nearest
	# reachable cell. Check just the contour of each expanding square.
	var best := INF
	var result := HOME
	for radius in range(1,SIDE):
		for i in range(-radius,radius+1):
			for offset in [Vector2i(i,-radius),Vector2i(i,radius),Vector2i(-radius,i),Vector2i(radius,i)]:
				var candidate: Vector2i = tile + offset
				if space(candidate) == 0: continue
				var p := center(candidate)
				var d := p.distance_squared_to(point)
				if d < best:
					best = d
					result = p
		if best <= radius * radius * CELL * CELL: break
	return result


static func clear(a: Vector2, b: Vector2) -> bool:
	# Walk the grid boundaries in segment order. At an exact corner, both
	# adjacent cells must be passable, just as in AStarGrid2D.
	var here := cell(a)
	var end := cell(b)
	if space(here) == 0 or space(end) == 0: return false
	if here == end: return true
	var delta := b - a
	var step := (end - here).sign()
	# World positions use float32. A line through a corner can round to
	# either neighbour on interpolation, even with cell-centred endpoints.
	var epsilon := 0.002 / maxf(0.002,minf(absf(delta.x),absf(delta.y)))
	var tx := INF
	var ty := INF
	var dx := INF
	var dy := INF
	if step.x:
		dx = CELL / absf(delta.x)
		tx = ((here.x + int(step.x > 0)) * CELL - a.x) / delta.x
	if step.y:
		dy = CELL / absf(delta.y)
		ty = ((here.y + int(step.y > 0)) * CELL - a.y) / delta.y
	while here != end:
		if here.x == end.x or (here.y != end.y and ty < tx - epsilon):
			here.y += step.y
			ty += dy
		elif here.y == end.y or tx < ty - epsilon:
			here.x += step.x
			tx += dx
		else:
			if not space(here + Vector2i(step.x,0)) or not space(here + Vector2i(0,step.y)): return false
			here += step
			tx += dx
			ty += dy
		if not space(here): return false
	return true


static func path(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	if clear(start,goal):
		result.append(goal)
		return result
	var raw := grid.get_point_path(cell(start),cell(goal))
	if raw.is_empty(): return result
	# Keep each segment independently walkable, including the *actual*
	# sub-cell start and end. A long order shouldn't turn at every tile.
	raw.append(goal)
	var anchor := start
	for i in range(1,raw.size()):
		if clear(anchor,raw[i]): continue
		anchor = raw[i-1]
		result.append(anchor)
	result.append(goal)
	return result


static func waypoint(u: Dictionary, target: Vector2) -> Vector2:
	var p: Vector2 = u.pos
	var goal := landing(target)
	# Per-unit cursors survive repeated attack orders and expire with the unit.
	# A blink, push or a moving target can invalidate a previously clear leg.
	var route: Dictionary = u.get("valley_route",{})
	if not route.is_empty() and p.distance_squared_to(route.last) < CELL*CELL:
		var points: PackedVector2Array = route.points
		var i: int = route.index
		if p == points[i]: i += 1
		if i < points.size() and goal.distance_squared_to(points[-1]) < 4*CELL*CELL:
			if i < points.size()-1 or goal == points[-1]:
				route.index = i
				route.last = p
				return points[i]
	if clear(p,goal):
		u.erase("valley_route")
		return goal
	var next := path(p,goal)
	if next.is_empty(): return p
	u.valley_route = {"points":next,"index":0,"last":p}
	return next[0]
